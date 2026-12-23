# Cyber9 — local security assessment platform

Cyber9 is a locally hosted security assessment platform built around a multi-agent planner, parallel workers, a dual-graph knowledge model, evidence capture, vulnerability verification and operator-controlled execution. It combines a Go backend, Next.js operator console, PostgreSQL persistence, Docker-isolated workers and a deny-by-default egress proxy.

## Quick start — Windows 10/11

1. Install **Docker Desktop** and enable its WSL 2 backend.
2. Extract the Cyber9 Windows package.
3. Double-click `Cyber9.exe`, or run `cyber9.bat` from the source directory.
4. The launcher generates local secrets, builds the application and isolated worker images, starts PostgreSQL and the application services, and waits for the health endpoint.
5. Open **http://127.0.0.1:8787**. Use the one-time setup token printed by the launcher to set the administrator password.

The first launch requires Internet access to download pinned container images and build dependencies. Cyber9 is hosted on your computer; outbound connections remain available for configured model providers, optional integrations and explicitly authorised assessment targets, subject to scope and egress controls.

The Windows launcher accepts `status`, `logs`, `restart`, `stop`, `down`, `rebuild` and `open`. Stop and down preserve the persistent database and assessment data.

## Linux, macOS and WSL

Install Docker Engine or Docker Desktop, Docker Compose v2 and Buildx. From the extracted source directory run:

```
./cyber9.sh start
```

Use `./cyber9.sh status`, `logs`, `restart`, `stop` or `down` to manage the application. Native Linux uses bind-mounted data directories; Docker Desktop and WSL use the named-volume overlay. The Compose project and local images use the `cyber9` namespace.

## First sign-in

The initial administrator account identifier is **Cyber9**. Use the setup token printed by the launcher and choose a strong password. Keep the token and generated `.env` file private.

## Local language models

Cyber9 supports locally hosted inference through Ollama and other OpenAI-compatible local endpoints. To use DeepSeek locally, install Ollama on the host, download a model (for example, `ollama pull deepseek-r1:8b`), then configure a model profile under **System → LLM** with base URL `http://host.docker.internal:11434` and model tag `deepseek-r1:8b`. Set `CYBER9_LLM_PRIVATE_ENDPOINTS=host.docker.internal:11434` in `.env` where private endpoint routing is required, then restart Cyber9.

After the model weights and container images are cached, inference can run without a hosted LLM. A fully disconnected deployment must pre-download all required container images, model weights and optional tool assets. Internet-based search, remote MCP services, notifications and external target assessment still require network access.

## Core capabilities

- Natural-language assessment goals, planner decomposition and concurrent worker execution.
- Shared Asset Graph and per-assessment Exploration Graph with coverage anchors.
- Network reconnaissance, web application analysis, Android attack-surface inspection and optional binary reverse engineering.
- Traffic recording, finding deduplication, evidence verification and targeted retesting.
- Task-scoped worker containers, target-scope enforcement, deny-by-default egress and human approval gates.
- Model-provider routing, local LLM support, MCP integrations, persistent memory and lessons learned.

## Data and persistence

PostgreSQL and application data use persistent Docker volumes on Docker Desktop. Native Linux deployments use the configured host data directories. Rebuilding containers does not delete stored tasks or evidence. Do not run `docker compose down -v` unless you intentionally want to remove persistent data.

Useful manual Compose commands on Docker Desktop:

```
docker compose -p cyber9 -f docker-compose.yml -f docker-compose.desktop.yml ps
docker compose -p cyber9 -f docker-compose.yml -f docker-compose.desktop.yml logs -f cyber9
```

## Requirements and operational safety

- Windows 10/11, macOS or Linux with a local Docker Engine.
- Docker Compose v2 and Docker Buildx.
- Docker Desktop with WSL 2 on Windows.
- Internet access for the first image build and any configured remote integrations.

Cyber9 is intended for authorised security testing. Define a written target scope, preserve the sandbox and egress controls, and review approval requests before allowing sensitive actions. Local hosting does not grant permission to test a target.

## Build verification

The source package includes local launchers and Docker Compose deployment files. Build and runtime verification must be performed on the target host with Docker available. If deployment fails, inspect `cyber9.bat logs` or `./cyber9.sh logs` and compare the local environment with [`INSTALL.md`](INSTALL.md).

## Source layout

- `agent/`, `db/`, `server/`, `cmd/`, `sandbox/`: orchestration, persistence, API and execution services.
- `web/`: Cyber9 Next.js operator console.
- `docker-compose*.yml`, `Dockerfile*`: service deployment and isolated execution images.
- `cyber9.exe` (separate Windows package), `cyber9.bat`, `cyber9.ps1`, `cyber9.sh`: local launch and management tools.
-  `LICENSE`: source attribution and licence information.
