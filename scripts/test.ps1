<#
.SYNOPSIS
  Generates a project from this template with each theme, then runs its checks.

.DESCRIPTION
  For each theme (tech, app, spare): copier copy into a temporary folder (with the uncommitted
  changes of this repository), pnpm install, then lint, typecheck, test and build. With -E2E, also
  the Playwright paths (the Chromium browser must be installed: pnpm exec playwright install
  chromium). Then checks that a new route typechecks without the dev server. The openapi scenario
  generates the backend of template-dotnet next to a front with has_backend=true and api=openapi:
  the same checks, then the client generated again from ../backend/openapi.json must equal the
  shipped one, file by file. Last, each value of a hidden question that is not implemented yet, or
  that does not go with the others, is refused. The react module of the harness
  gives the generated project its Biome config. @marblestudio/ui comes from npm, at the version the
  template declares.

.EXAMPLE
  pwsh -NoProfile -File scripts/test.ps1 -Theme app -E2E
#>
param(
  [ValidateSet('tech', 'app', 'spare')]
  [string[]] $Theme = @('tech', 'app', 'spare'),
  [switch] $E2E,
  [string] $Harness = (Join-Path $PSScriptRoot '../../harness'),
  [string] $Dotnet = (Join-Path $PSScriptRoot '../../template-dotnet')
)

$ErrorActionPreference = 'Stop'
$template = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$module = Join-Path $Harness "template/.harness/modules/{% if 'react' in modules %}react{% endif %}/biome.json"
if (-not (Test-Path -LiteralPath $module)) { throw "React module of the harness not found: $module" }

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
        --data "project_name=demo-$t" --data "theme=$t" `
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

# api: openapi, with the backend of template-dotnet (its latest tag) in backend/: the front passes its
# checks, and its client generated again from backend/openapi.json is the one the template ships.
Write-Host '== openapi' -ForegroundColor Yellow
$project = Join-Path $root 'demo-openapi'
$frontend = Join-Path $project 'frontend'
try {
  if (-not (Test-Path -LiteralPath (Join-Path $Dotnet 'copier.yml'))) { throw "template-dotnet not found: $Dotnet" }
  if (Test-Path $project) { Remove-Item -Recurse -Force $project }
  New-Item -ItemType Directory -Force (Join-Path $project '.harness/modules/react') | Out-Null
  Copy-Item -LiteralPath $module (Join-Path $project '.harness/modules/react/biome.json')
  Invoke-Step 'git init' { git init --quiet $project }
  Invoke-Step 'copier copy of template-dotnet' {
    copier copy --quiet --defaults --data 'project_name=demo-openapi' --data 'port=5291' --data 'has_frontend=true' `
      $Dotnet (Join-Path $project 'backend')
  }
  Invoke-Step 'copier copy' {
    copier copy --quiet --defaults --vcs-ref HEAD `
      --data 'project_name=demo-openapi' --data 'port=5290' `
      --data 'has_backend=true' --data 'api=openapi' --data 'back_port=5291' `
      $template $frontend
  }
  Push-Location $frontend
  try {
    Invoke-Step 'pnpm install' { pnpm install --silent }
    Invoke-Step 'lint' { pnpm lint }
    Invoke-Step 'typecheck' { pnpm typecheck }
    Invoke-Step 'test' { pnpm test }
    Invoke-Step 'build' { pnpm build }
    $read = { Get-ChildItem 'src/api' -Recurse -File | Sort-Object FullName | ForEach-Object { "$([IO.Path]::GetRelativePath($frontend, $_.FullName)) $((Get-FileHash -LiteralPath $_.FullName).Hash)" } }
    $shipped = (& $read) -join "`n"
    Invoke-Step 'api:generate' { pnpm --silent api:generate }
    if (((& $read) -join "`n") -cne $shipped) {
      throw 'the client generated from backend/openapi.json differs from the shipped one: copy src/api/generated of a generated project to the template'
    }
    Write-Host '    src/api/generated equals the client generated again'
  } finally {
    Pop-Location
  }
  Write-Host '  ok' -ForegroundColor Green
} catch {
  Write-Host "  $_" -ForegroundColor Red
  $failed += 'openapi'
}

# Each value the template does not implement yet, or that does not go with the others, is refused by
# its validator, instead of a half-generated project.
Write-Host '== refused values' -ForegroundColor Yellow
$refused = @(
  @{ Data = @('has_backend=true'); Reason = 'va avec api: openapi' }
  @{ Data = @('api=openapi'); Reason = 'va avec has_backend' }
  @{ Data = @('has_backend=true', 'api=none'); Reason = 'va avec api: openapi' }
  @{ Data = @('api=graphql'); Reason = 'api vaut none ou openapi' }
  @{ Data = @('has_backend=true', 'api=openapi', 'back_port=80'); Reason = "port d'API entre 1024 et 65535" }
  @{ Data = @('auth=oidc'); Reason = 'Seul auth: none' }
)
foreach ($case in $refused) {
  $target = Join-Path $root 'refused'
  if (Test-Path $target) { Remove-Item -Recurse -Force $target }
  $data = $case.Data | ForEach-Object { '--data'; $_ }
  $output = copier copy --quiet --defaults --vcs-ref HEAD @data $template $target 2>&1 | Out-String
  $name = $case.Data -join ' '
  if ($LASTEXITCODE -ne 0 -and $output.Contains($case.Reason)) {
    Write-Host "  $name refused" -ForegroundColor Cyan
  } else {
    Write-Host "  $name was not refused by its validator: $output" -ForegroundColor Red
    $failed += $name
  }
}

if ($failed.Count -gt 0) {
  Write-Host "Failed: $($failed -join ', ')" -ForegroundColor Red
  exit 1
}
Write-Host "All checks pass, in $root" -ForegroundColor Green
