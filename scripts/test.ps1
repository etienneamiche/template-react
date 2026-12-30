<#
.SYNOPSIS
  Generates a project from this template with each theme, then runs its checks.

.DESCRIPTION
  For each theme (tech, app, spare): copier copy into a temporary folder (with the uncommitted
  changes of this repository), pnpm install, then lint, typecheck, test and build. With -E2E, also
  the Playwright paths (the Chromium browser must be installed: pnpm exec playwright install
  chromium). Then checks that a new route typechecks without the dev server, and that the container image
  (Docker required), with and without api=openapi, serves the app. The openapi scenario
  generates the backend of template-dotnet next to a front with has_backend=true and api=openapi:
  the same checks, then the client generated again from ../backend/openapi.json must equal the
  shipped one, file by file, for each value of auth, with and without google. The update scenario
  checks that the answers linking the front to the backend are recorded: a change of the template in the api: openapi variant reaches a front updated
  without --data. Last, each value of these questions that is not implemented yet, or that does not
  go with the others, is refused. The react module of the harness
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

# Builds the image of the front from frontend/ (current folder), as the CI of the app does, and runs it with no
# privilege and a read-only file system, first without /config.js, then with the one of an environment.
function Test-Image([string] $Tag, [switch] $Api) {
  $node = (Get-Content -LiteralPath '.node-version' -Raw).Trim()
  if (-not (Select-String -LiteralPath 'Dockerfile' -Pattern "^FROM node:$node-" -Quiet)) { throw "the Dockerfile does not use Node $node (.node-version)" }
  Invoke-Step 'image' { docker build --quiet --tag $Tag . | Out-Null }
  $configFile = Join-Path $root 'config.js'
  Set-Content -LiteralPath $configFile -Value "window.__APP_CONFIG__ = { environment: 'image-check' };"
  try {
    $user = docker image inspect --format '{{.Config.User}}' $Tag
    if ($user -notmatch '^[1-9]\d*$') { throw "the image runs as '$user', expected a non-root uid" }
    foreach ($config in $false, $true) {
      $mount = if ($config) { '--volume', "${configFile}:/usr/share/nginx/html/config.js:ro" } else { @() }
      # Named, to be removed even when it does not start.
      $container = $Tag -replace ':', '-'
      try {
        # A run killed before its cleanup leaves this container behind.
        docker rm --force --volumes $container 2>&1 | Out-Null
        Invoke-Step "start of the image, $(if ($config) { 'with' } else { 'without' }) /config.js" {
          docker run --detach --name $container --read-only --tmpfs /tmp --cap-drop ALL --publish '127.0.0.1::8080' @mount $Tag | Out-Null
        }
        $base = "http://$(docker port $container 8080/tcp | Select-Object -First 1)"
        $get = { param($path) Invoke-WebRequest "$base$path" -Headers @{ Referer = "$base/?code=secret-code" } -TimeoutSec 5 -SkipHttpErrorCheck }
        $deadline = (Get-Date).AddSeconds(30)
        while ($true) {
          try { if ((& $get '/healthz').StatusCode -eq 200) { break } } catch { Write-Verbose "$_" }
          if ((Get-Date) -gt $deadline) { throw "the image did not answer on /healthz: $(docker logs $container 2>&1 | Out-String)" }
          Start-Sleep -Milliseconds 300
        }
        $page = & $get '/'
        $script = [regex]::Match($page.Content, 'src="(/assets/[^"]+\.js)"').Groups[1].Value
        if (-not $script) { throw 'the page does not load a script of /assets/' }
        # The source maps are in the image, but no shipped file points to them, and nginx does not serve them.
        $maps = docker exec $container find /usr/share/nginx/html -name '*.map'
        if ($LASTEXITCODE -ne 0) { throw "the files of the image cannot be listed ($LASTEXITCODE)" }
        if ("/usr/share/nginx/html$script.map" -cnotin $maps) { throw "the image has no source map for $script" }
        # find fails when grep finds nothing: only its output counts.
        $links = docker exec $container find /usr/share/nginx/html -type f ! -name '*.map' -exec grep -l sourceMappingURL '{}' ';'
        if ($links) { throw "files of the image point to a source map: $($links -join ', ')" }
        # Path, expected status, expected Cache-Control (none for an error).
        $cases = @(
          , @('/', 200, 'no-cache')
          , @('/a/route/of/the/app?code=secret-code', 200, 'no-cache')
          , @($script, 200, 'public, max-age=31536000, immutable')
          , @("$script.map", 404, '')
          , @('/assets/missing.js', 404, '')
          , @('/favicon.svg', 200, 'no-cache')
          , @('/config.js', $(if ($config) { 200 } else { 404 }), $(if ($config) { 'no-cache' } else { '' }))
          if ($Api) { , @('/api', 404, ''); , @('/api/me', 404, '') }
        )
        foreach ($case in $cases) {
          $path, $status, $cache = $case
          $response = & $get $path
          if ($response.StatusCode -ne $status) { throw "$path answered $($response.StatusCode), expected $status" }
          if ("$($response.Headers['Cache-Control'])" -cne $cache) { throw "$path has Cache-Control '$($response.Headers['Cache-Control'])', expected '$cache'" }
        }
        # A missing file would answer with the page of the app, and nosniff refuses a wrong type.
        if (-not $page.Content.Contains('href="/favicon.svg"')) { throw 'the page does not declare its icon' }
        $type = "$((& $get '/favicon.svg').Headers['Content-Type'])"
        if ($type -cne 'image/svg+xml') { throw "/favicon.svg has the type '$type'" }
        if ($config -and -not (& $get '/config.js').Content.Contains('image-check')) { throw '/config.js is not the one of the environment' }
        $logs = docker logs $container 2>&1 | Out-String
        if (-not $logs.Contains('"path":"/a/route/of/the/app"')) { throw "the request is not in the logs: $logs" }
        if ($logs.Contains('secret-code')) { throw 'the logs contain the query string or the referer' }
      } finally {
        docker rm --force --volumes $container 2>&1 | Out-Null
      }
    }
    Write-Host "    served as uid $user, read-only, with and without /config.js"
  } finally {
    docker image rm --force $Tag | Out-Null
    Remove-Item -LiteralPath $configFile
  }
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
      Invoke-Step 'pnpm install' { pnpm install --reporter=append-only }
      Invoke-Step 'lint' { pnpm lint }
      Invoke-Step 'typecheck' { pnpm typecheck }
      Invoke-Step 'test' { pnpm test }
      Invoke-Step 'build' { pnpm build }
      # The first feature of an app adds a route: typecheck must take it without pnpm dev.
      $route = 'src/routes/route-check.tsx'
      Set-Content -LiteralPath $route -Value "import { createFileRoute } from '@tanstack/react-router';`n`nexport const Route = createFileRoute('/route-check')({});"
      try { Invoke-Step 'typecheck with a new route' { pnpm typecheck } }
      finally { Remove-Item -LiteralPath $route; pnpm --silent routes }
      # The image does not depend on the theme: once is enough.
      if ($t -eq $Theme[0]) { Test-Image -Tag 'demo-front:check' }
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
# checks, and its client generated again from backend/openapi.json is the one the template ships. For
# each value of auth, which changes the API, the client and the shell of the app.
$variants = @(
  @{ Auth = 'none'; Google = $false }
  @{ Auth = 'forward-auth'; Google = $false }
  @{ Auth = 'oidc'; Google = $false }
  @{ Auth = 'oidc'; Google = $true }
)
foreach ($variant in $variants) {
  $auth = $variant.Auth
  $name = if ($variant.Google) { "$auth-google" } else { $auth }
  Write-Host "== openapi, auth: $name" -ForegroundColor Yellow
  $project = Join-Path $root "demo-openapi-$name"
  $frontend = Join-Path $project 'frontend'
  try {
    if (-not (Test-Path -LiteralPath (Join-Path $Dotnet 'copier.yml'))) { throw "template-dotnet not found: $Dotnet" }
    if (Test-Path $project) { Remove-Item -Recurse -Force $project }
    New-Item -ItemType Directory -Force (Join-Path $project '.harness/modules/react') | Out-Null
    Copy-Item -LiteralPath $module (Join-Path $project '.harness/modules/react/biome.json')
    Invoke-Step 'git init' { git init --quiet $project }
    Invoke-Step 'copier copy of template-dotnet' {
      copier copy --quiet --defaults --data 'project_name=demo-openapi' --data 'port=5291' --data 'has_frontend=true' --data "auth=$auth" `
        $Dotnet (Join-Path $project 'backend')
    }
    Invoke-Step 'copier copy' {
      copier copy --quiet --defaults --vcs-ref HEAD `
        --data 'project_name=demo-openapi' --data 'port=5290' `
        --data 'has_backend=true' --data 'api=openapi' --data 'back_port=5291' --data "auth=$auth" `
        --data "google=$($variant.Google)" `
        $template $frontend
    }
    Push-Location $frontend
    try {
      Invoke-Step 'pnpm install' { pnpm install --reporter=append-only }
      Invoke-Step 'lint' { pnpm lint }
      Invoke-Step 'typecheck' { pnpm typecheck }
      Invoke-Step 'test' { pnpm test }
      Invoke-Step 'build' { pnpm build }
      if ($E2E) { Invoke-Step 'e2e' { pnpm test:e2e } }
      $read = { Get-ChildItem 'src/api' -Recurse -File | Sort-Object FullName | ForEach-Object { "$([IO.Path]::GetRelativePath($frontend, $_.FullName)) $((Get-FileHash -LiteralPath $_.FullName).Hash)" } }
      $shipped = (& $read) -join "`n"
      Invoke-Step 'api:generate' { pnpm --silent api:generate }
      if (((& $read) -join "`n") -cne $shipped) {
        throw 'the client generated from backend/openapi.json differs from the shipped one: copy src/api/generated of a generated project to the template'
      }
      Write-Host '    src/api/generated equals the client generated again'
      # nginx.conf depends on api, not on auth: the variant with the most code is enough.
      if ($variant.Google) { Test-Image -Tag 'demo-front-api:check' -Api }
    } finally {
      Pop-Location
    }
    Write-Host '  ok' -ForegroundColor Green
  } catch {
    Write-Host "  $_" -ForegroundColor Red
    $failed += "openapi, auth: $name"
  }
}

# The answers linking the front to the backend are recorded, not hidden: copier update renders the old
# and the new version of its merge with them, so a change of the template in the api: openapi variant
# reaches a front updated without --data. Copier cannot update from the temporary commit it makes for
# uncommitted changes: the scenario works on a clone of this repository, with real commits.
Write-Host '== update' -ForegroundColor Yellow
$clone = Join-Path $root 'update-template'
$project = Join-Path $root 'demo-update'
$frontend = Join-Path $project 'frontend'
try {
  foreach ($dir in $clone, $project) { if (Test-Path $dir) { Remove-Item -Recurse -Force $dir } }
  $git = { git -C $clone -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false @args }
  Invoke-Step 'clone of this repository, without checkout' { git clone --quiet --no-checkout $template $clone }
  # As Copier does for its own copies: the index of the clone takes the working tree of this repository
  # as it is (changes, additions, deletions, any file name), then version A is checked out in its empty tree.
  Invoke-Step 'index of the working tree' { & $git --work-tree $template add --all }
  Invoke-Step 'version A' { & $git commit --quiet --allow-empty --no-verify -m 'version A' }
  Invoke-Step 'checkout of version A' { & $git reset --quiet --hard }
  $versionA = git -C $clone rev-parse HEAD
  New-Item -ItemType Directory -Force $project | Out-Null
  Invoke-Step 'git init' { git init --quiet $project }
  Invoke-Step 'copier copy of version A' {
    copier copy --quiet --defaults --vcs-ref $versionA `
      --data 'project_name=demo-update' --data 'port=5290' `
      --data 'has_backend=true' --data 'api=openapi' --data 'back_port=5291' `
      --data 'auth=oidc' --data 'google=true' `
      $clone $frontend
  }
  $answers = Get-Content -LiteralPath (Join-Path $frontend '.copier-answers.react.yml') -Raw
  foreach ($answer in 'has_backend: true', 'api: openapi', 'back_port: 5291', 'auth: oidc', 'google: true') {
    if (-not $answers.Contains($answer)) { throw "the answers file does not record $answer" }
  }
  # The app puts its own logo in place of the common one.
  $logo = Join-Path $frontend 'public/favicon.svg'
  $ownLogo = '<svg xmlns="http://www.w3.org/2000/svg"><title>own logo</title></svg>'
  Set-Content -LiteralPath $logo -Value $ownLogo
  Invoke-Step 'commit of the project' {
    git -C $project add --all
    git -C $project -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false commit --quiet --no-verify -m 'create project'
  }
  # Version B changes the common logo, and a line that only the api: openapi variant renders.
  Add-Content -LiteralPath (Join-Path $clone 'template/public/favicon.svg') -Value '<!-- update-check -->'
  $vite = Join-Path $clone 'template' 'vite.config.ts.jinja'
  $old = '// /api goes to the backend: the app calls its own origin, with no CORS and no backend URL.'
  $text = Get-Content -LiteralPath $vite -Raw
  if (-not $text.Contains($old)) { throw "version B: the line to change is no longer in $vite" }
  Set-Content -LiteralPath $vite -Value $text.Replace($old, '// update-check') -NoNewline
  Invoke-Step 'version B' { & $git commit --quiet --all --no-verify -m 'version B' }
  Invoke-Step 'copier update to version B, without --data' {
    Push-Location $frontend
    try { copier update --quiet --defaults --conflict inline --vcs-ref (git -C $clone rev-parse HEAD) --answers-file .copier-answers.react.yml }
    finally { Pop-Location }
  }
  $updated = Get-Content -LiteralPath (Join-Path $frontend 'vite.config.ts') -Raw
  if ($updated.Contains('<<<<<<<')) { throw 'the update marked a conflict in vite.config.ts' }
  if (-not $updated.Contains('// update-check')) { throw 'the change of version B did not reach vite.config.ts: are the answers still hidden?' }
  if (-not $updated.Contains("proxy: { '/api': 'http://localhost:5291' }")) { throw 'the update lost the proxy to the backend' }
  if ((Get-Content -LiteralPath $logo -Raw).Trim() -cne $ownLogo) { throw 'the update replaced the logo of the app' }
  Write-Host '    the change of version B reached vite.config.ts, proxy and logo of the app kept'
  Write-Host '  ok' -ForegroundColor Green
} catch {
  Write-Host "  $_" -ForegroundColor Red
  $failed += 'update'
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
  @{ Data = @('has_backend=true', 'api=openapi', 'auth=saml'); Reason = 'auth vaut none, forward-auth ou oidc' }
  @{ Data = @('auth=forward-auth'); Reason = 'auth va avec api: openapi' }
  @{ Data = @('auth=oidc'); Reason = 'auth va avec api: openapi' }
  @{ Data = @('has_backend=true', 'api=openapi', 'auth=forward-auth', 'google=true'); Reason = 'google va avec auth: oidc' }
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
