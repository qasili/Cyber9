# Install Cyber9

Cyber9 is a locally hosted multi-agent security assessment platform. The supported deployment is the included Docker Compose stack. The Windows desktop launcher is the easiest path; the source launchers are provided for PowerShell, Linux, macOS and WSL.

## Windows 10/11

1. Install Docker Desktop and enable its WSL 2 backend.
2. Extract the Cyber9 distribution package.
3. Open PowerShell in the `Cyber9` folder.
4. Run `./cyber9.bat`.
5. Open `http://127.0.0.1:8787` and use the one-time setup token printed by the launcher.

The launcher generates local secrets, builds the panel, runner, worker and egress-proxy images, starts PostgreSQL and the application services, waits for the API health check, and opens the local interface. The first build needs Internet access to retrieve pinned base images and dependencies. Docker Desktop remains a required runtime component.

## Linux, macOS and WSL

Install Docker Engine or Docker Desktop with Compose v2 and Buildx. From the extracted source folder run:

```bash
./cyber9.sh start
```

For subsequent control use `./cyber9.sh status`, `logs`, `restart`, `stop` or `down`. The launcher keeps persistent database and application data when stopping or removing containers. Native Linux uses the standard host data directories; Docker Desktop and WSL layer the named-volume overlay.

## Configuration

Copy `.env.example` to `.env` only when managing Compose manually. The launcher creates it and generates the required database password and runner token automatically. Configure a model under **System → LLM**. For local inference, install Ollama on the host, pull a supported model and add `host.docker.internal:11434` to `CYBER9_LLM_PRIVATE_ENDPOINTS`.

## Network access

The web console binds to loopback by default. Outbound access remains available to configured LLM providers, model downloads, MCP integrations, notification providers and explicitly authorised assessment targets, subject to the platform's scope and egress controls.

## Troubleshooting

- If Docker is unavailable, start Docker Desktop and wait for the engine to become healthy.
- If `127.0.0.1:8787` does not respond, inspect `./cyber9.bat logs` or `./cyber9.sh logs`.
- Do not publish the console to a public interface without a deliberate network, authentication and reverse-proxy configuration.
- Keep the one-time setup token and the generated `.env` file private.

Only assess systems for which you have explicit permission.
