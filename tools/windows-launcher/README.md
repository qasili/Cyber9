# Cyber9 Windows launcher build

This small standalone Go program embeds `Cyber9-local.zip`, unpacks the source under `%LOCALAPPDATA%\Cyber9\runtime\Cyber9`, starts the existing PowerShell/Docker Compose launcher, waits for the local health endpoint and opens the web interface in an Edge app window when available.

Build from the repository root; the packaging script creates `Cyber9-local.zip` first:

```powershell
py tools\package-source.py
.\tools\windows-launcher\build.ps1
```

Requirements for building the launcher: Go 1.23 or later and Windows cross-compilation support. The Cyber9 application itself is built in its Docker images using the Go version pinned by `go.mod`.

Docker Desktop with WSL 2 remains required at runtime because PostgreSQL and per-task worker isolation are Docker-managed services. The executable is a local launcher, not a reimplementation of the Docker runtime.
