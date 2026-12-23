$ErrorActionPreference = 'Stop'
$launcherDir = $PSScriptRoot
$repoRoot = (Resolve-Path (Join-Path $launcherDir '..\..')).Path
$archive = Join-Path $repoRoot 'Cyber9-local.zip'
if (-not (Test-Path $archive)) {
    py (Join-Path $repoRoot 'tools\package-source.py')
    if ($LASTEXITCODE -ne 0) { throw 'Cyber9 source packaging failed.' }
}
$embeddedArchive = Join-Path $launcherDir 'Cyber9-local.zip'
$output = Join-Path $repoRoot 'Cyber9.exe'

if (-not (Test-Path $archive)) {
    throw "Build the source package first: $archive was not found."
}
Copy-Item -LiteralPath $archive -Destination $embeddedArchive -Force
Push-Location $launcherDir
try {
    $env:GOOS = 'windows'
    $env:GOARCH = 'amd64'
    $env:CGO_ENABLED = '0'
    go test ./...
    if ($LASTEXITCODE -ne 0) { throw 'Windows launcher self-tests failed.' }
    go build -trimpath -ldflags '-s -w' -o $output .
    if ($LASTEXITCODE -ne 0) { throw 'Go launcher build failed.' }
} finally {
    Pop-Location
    Remove-Item -LiteralPath $embeddedArchive -Force -ErrorAction SilentlyContinue
}
Write-Host "Built Cyber9 Windows launcher: $output"
