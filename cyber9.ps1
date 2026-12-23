param(
    [ValidateSet('start', 'stop', 'restart', 'status', 'logs', 'down', 'help')]
    [string]$Action = 'start'
)

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

$ComposeBase = @(
    'compose', '--project-name', 'cyber9',
    '-f', 'docker-compose.yml',
    '-f', 'docker-compose.desktop.yml'
)

function Write-Info([string]$Message) { Write-Host "[Cyber9] $Message" -ForegroundColor Cyan }
function Write-Ok([string]$Message) { Write-Host "[Cyber9] $Message" -ForegroundColor Green }
function Write-Warn([string]$Message) { Write-Host "[Cyber9] $Message" -ForegroundColor Yellow }

function Invoke-Compose([string[]]$ComposeArguments) {
    $allComposeArgs = $ComposeBase + $ComposeArguments
    & docker @allComposeArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Docker Compose failed (exit code $LASTEXITCODE). Review the message above."
    }
}

function New-Secret {
    $bytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return ([BitConverter]::ToString($bytes)).Replace('-', '').ToLowerInvariant()
}

function Set-EnvValue([string]$Content, [string]$Key, [string]$Value) {
    $lines = @($Content -split "`r?`n")
    $pattern = '^' + [regex]::Escape($Key) + '='
    $found = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $pattern) {
            $lines[$i] = "$Key=$Value"
            $found = $true
        }
    }
    if (-not $found) { $lines += "$Key=$Value" }
    return [string]::Join([Environment]::NewLine, $lines)
}

function Initialize-Env {
    if (-not (Test-Path -LiteralPath '.env')) {
        Copy-Item -LiteralPath '.env.example' -Destination '.env'
        Write-Ok 'Created .env from .env.example.'
    }

    $content = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot '.env'))
    $passwordMatch = [regex]::Match($content, '(?m)^POSTGRES_PASSWORD=(.*)$')
    if (-not $passwordMatch.Success -or [string]::IsNullOrWhiteSpace($passwordMatch.Groups[1].Value) -or $passwordMatch.Groups[1].Value -eq 'change-me-please') {
        $content = Set-EnvValue $content 'POSTGRES_PASSWORD' (New-Secret)
        Write-Ok 'Generated a local PostgreSQL password.'
    }

    $tokenMatch = [regex]::Match($content, '(?m)^CYBER9_RUNNER_TOKEN=(.*)$')
    if (-not $tokenMatch.Success -or [string]::IsNullOrWhiteSpace($tokenMatch.Groups[1].Value)) {
        $content = Set-EnvValue $content 'CYBER9_RUNNER_TOKEN' (New-Secret)
        Write-Ok 'Generated the private runner token.'
    }

    $content = Set-EnvValue $content 'CYBER9_BIND_ADDR' '127.0.0.1'
    $content = Set-EnvValue $content 'CYBER9_VERSION' '1.0.0-local'
    $content = Set-EnvValue $content 'CYBER9_EGRESS_NET' 'cyber9-egress-net'
    $content = Set-EnvValue $content 'CYBER9_CAPTURE_NET' 'cyber9-capture-net'
    $content = Set-EnvValue $content 'CYBER9_TASK_NET_PREFIX' 'cyber9-task-'
    [System.IO.File]::WriteAllText((Join-Path $PSScriptRoot '.env'), $content.TrimEnd() + "`n", ([System.Text.UTF8Encoding]::new($false)))
}

function Test-DockerReady {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw 'Docker CLI was not found. Install Docker Desktop, enable WSL 2 integration, and reopen PowerShell.'
    }
    & docker compose version *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Docker Compose v2 is required. Update Docker Desktop and try again.' }
    & docker buildx version *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Docker Buildx is required. Update Docker Desktop and try again.' }
    & docker info *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Docker Engine is not running. Start Docker Desktop and wait until it reports that the engine is running.' }
}

function Show-Help {
    Write-Host 'Cyber9 local launcher'
    Write-Host ''
    Write-Host '  .\cyber9.bat             Build and start Cyber9'
    Write-Host '  .\cyber9.bat start       Build and start Cyber9'
    Write-Host '  .\cyber9.bat status      Show service status'
    Write-Host '  .\cyber9.bat logs        Follow Cyber9 server logs'
    Write-Host '  .\cyber9.bat restart     Restart running services'
    Write-Host '  .\cyber9.bat stop        Stop services; preserve data'
    Write-Host '  .\cyber9.bat down        Remove containers/networks; preserve data volumes'
}

try {
    switch ($Action) {
        'help' { Show-Help; exit 0 }
        'start' {
            Test-DockerReady
            Initialize-Env
            Write-Info 'Building the Cyber9 application and runner images. The first build downloads dependencies and may take some time.'
            Invoke-Compose @('build', 'cyber9', 'cyber9-runner')
            Invoke-Compose @('--profile', 'build-only', 'build', 'cyber9-worker', 'cyber9-egress-proxy')
            Write-Info 'Starting PostgreSQL, the Cyber9 panel and the isolated task runner.'
            Invoke-Compose @('up', '-d')
            Start-Sleep -Seconds 3
            Write-Ok 'Cyber9 services have been started.'
            Write-Host ''
            Write-Host 'Open: http://127.0.0.1:8787' -ForegroundColor Green
            Start-Process 'http://127.0.0.1:8787'
            Write-Host 'The first-time setup token is printed below when this is a new database.' -ForegroundColor Yellow
            $logArgs = $ComposeBase + @('logs', '--no-color', '--tail=250', 'cyber9')
            $logLines = & docker @logArgs 2>$null
            $setupLines = $logLines | Select-String -Pattern 'Setup token for the /setup page:'
            if ($setupLines) { $setupLines | ForEach-Object { Write-Host $_.Line -ForegroundColor Yellow } }
            else { Write-Host 'No new setup token found. If this is an existing installation, use its previously configured administrator password.' }
            Write-Host ''
            Write-Host 'Commands: .\cyber9.bat status | logs | restart | stop | down'
        }
        'status' { Test-DockerReady; Invoke-Compose @('ps') }
        'logs' { Test-DockerReady; Invoke-Compose @('logs', '-f', 'cyber9') }
        'restart' { Test-DockerReady; Invoke-Compose @('restart'); Write-Ok 'Services restarted.' }
        'stop' { Test-DockerReady; Invoke-Compose @('stop'); Write-Ok 'Services stopped. Persistent data has been retained.' }
        'down' { Test-DockerReady; Invoke-Compose @('down'); Write-Ok 'Containers and networks removed. Persistent data volumes have been retained.' }
    }
} catch {
    Write-Host "[Cyber9] ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
