<#
.SYNOPSIS
  Generates a project from this template with each theme, then runs its checks.

.DESCRIPTION
  For each theme (tech, app, spare): copier copy into a temporary folder (with the uncommitted
  changes of this repository), pnpm install, then lint, typecheck, test and build. With -E2E, also
  the Playwright paths (the Chromium browser must be installed: pnpm exec playwright install
  chromium). Then checks that a new route typechecks without the dev server, and that each value
  of a hidden question that is not implemented yet is refused. The react module of the harness
  gives the generated project its Biome config.

  The @marblestudio/ui package is installed from libs as a local copy, so libs must be built first:
  pnpm --dir ../libs/node build:ui

.EXAMPLE
  pwsh -NoProfile -File scripts/test.ps1 -Theme app -E2E
#>
param(
  [ValidateSet('tech', 'app', 'spare')]
  [string[]] $Theme = @('tech', 'app', 'spare'),
  [switch] $E2E,
  [string] $Libs = (Join-Path $PSScriptRoot '../../libs'),
  [string] $Harness = (Join-Path $PSScriptRoot '../../harness')
)

$ErrorActionPreference = 'Stop'
$template = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ui = (Resolve-Path (Join-Path $Libs 'node/ui')).Path.Replace('\', '/')
$module = Join-Path $Harness "template/.harness/modules/{% if 'react' in modules %}react{% endif %}/biome.json"
if (-not (Test-Path -LiteralPath $module)) { throw "React module of the harness not found: $module" }
if (-not (Test-Path (Join-Path $ui 'dist/index.js'))) {
  throw "@marblestudio/ui is not built: pnpm --dir $Libs/node build:ui"
}

$root = Join-Path ([IO.Path]::GetTempPath()) 'template-react-check'
$failed = @()

function Invoke-Step([string] $Name, [scriptblock] $Command) {
  Write-Host "  $Name" -ForegroundColor Cyan
  & $Command
  if ($LASTEXITCODE -ne 0) { throw "$Name failed ($LASTEXITCODE)" }
}

foreach ($t in $Theme) {
  Write-Host "== $t" -ForegroundColor Yellow
  $project = Join-Path $root "demo-$t"
  $frontend = Join-Path $project 'frontend'
  try {
    if (Test-Path $project) { Remove-Item -Recurse -Force $project }
    New-Item -ItemType Directory -Force (Join-Path $project '.harness/modules/react') | Out-Null
    Copy-Item -LiteralPath $module (Join-Path $project '.harness/modules/react/biome.json')
    # Biome reads .gitignore through Git: the project is a repository, as a generated one is.
    Invoke-Step 'git init' { git init --quiet $project }

    Invoke-Step 'copier copy' {
      copier copy --quiet --defaults --vcs-ref HEAD `
        --data "project_name=demo-$t" --data "theme=$t" --data "ui_path=$ui" `
        $template $frontend
    }
    Push-Location $frontend
    try {
      Invoke-Step 'pnpm install' { pnpm install --silent }
      Invoke-Step 'lint' { pnpm lint }
      Invoke-Step 'typecheck' { pnpm typecheck }
      Invoke-Step 'test' { pnpm test }
      Invoke-Step 'build' { pnpm build }
      # The first feature of an app adds a route: typecheck must take it without pnpm dev.
      $route = 'src/routes/route-check.tsx'
      Set-Content -LiteralPath $route -Value "import { createFileRoute } from '@tanstack/react-router';`n`nexport const Route = createFileRoute('/route-check')({});"
      try { Invoke-Step 'typecheck with a new route' { pnpm typecheck } }
      finally { Remove-Item -LiteralPath $route; pnpm --silent routes }
      if ($E2E) { Invoke-Step 'e2e' { pnpm test:e2e } }
    } finally {
      Pop-Location
    }
    Write-Host "  ok" -ForegroundColor Green
  } catch {
    Write-Host "  $_" -ForegroundColor Red
    $failed += $t
  }
}

# Each value the template does not implement yet is refused, instead of a half-generated project.
Write-Host '== refused values' -ForegroundColor Yellow
foreach ($value in 'has_backend=true', 'api=openapi', 'auth=oidc') {
  $target = Join-Path $root 'refused'
  if (Test-Path $target) { Remove-Item -Recurse -Force $target }
  $output = copier copy --quiet --defaults --vcs-ref HEAD --data "ui_path=$ui" --data $value $template $target 2>&1 | Out-String
  # Refused by its validator, not by another failure: the messages say what is not implemented.
  if ($LASTEXITCODE -ne 0 -and $output -match 'Seul (api|auth): none|phase 6') {
    Write-Host "  $value refused" -ForegroundColor Cyan
  } else {
    Write-Host "  $value was not refused by its validator: $output" -ForegroundColor Red
    $failed += $value
  }
}

if ($failed.Count -gt 0) {
  Write-Host "Failed: $($failed -join ', ')" -ForegroundColor Red
  exit 1
}
Write-Host "All checks pass, in $root" -ForegroundColor Green
