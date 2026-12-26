# Cyber9 — Locally hosted security assessment platform built around a multi-agent planner, parallel workers, a dual-graph knowledge model, evidence capture, vulnerability verification and operator-controlled execution.

Cyber9 is a research-oriented derivative of **ARTEX**, developed and extended as part of ongoing empirical security research into security-assessment workflows, evidence handling, and network egress inspection. It retains the underlying direction of an agent-assisted security assessment platform while introducing a reworked implementation, updated capabilities, and controls intended to support repeatable investigation and evaluation.

A central research focus is the inspection and control of outbound network activity (*egress*). Cyber9 brings together target-scope enforcement, a deny-by-default egress proxy, traffic recording, operator approval gates, and task-scoped worker environments. These mechanisms are intended to make outbound activity more observable and constrained during an assessment, and to provide evidence that can be examined as part of a research process.

Cyber9 combines a Go backend, a Next.js operator console, PostgreSQL persistence, Docker-isolated workers, a multi-agent planner, parallel execution, and a dual-graph knowledge model. It is designed for controlled, authorised security assessment and experimentation. It should be operated responsibly and only against systems for which the operator has explicit permission.

> **Research and responsible-use notice:** Cyber9 is a security assessment and research platform, not a blanket authorisation to test systems and not a guarantee that every assessment action is safe or appropriate. Use it only within a documented scope and with the required approvals. Preserve the egress restrictions and approval gates, review actions before execution, and comply with applicable law, organisational policy, and the terms governing each target.

## Relationship to ARTEX

Cyber9 is derived from ARTEX and is being developed as part of an ongoing empirical security research programme. The project should therefore be understood as a research-oriented derivative rather than an unrelated product. Its implementation and feature set have been adapted to support investigation of agent-driven assessment, controlled execution, evidence collection, and egress behaviour.

Where ARTEX source code, design, or other material is retained, modified, or redistributed, the applicable original licence and attribution requirements must be respected. Review the repository's `LICENSE` file and preserve any required copyright notices, licence text, and third-party acknowledgements. This README does not replace or modify those legal terms.

## Quick start — Windows 10/11

1. Install **Docker Desktop** and enable its WSL 2 backend.
2. Extract the Cyber9 Windows package.
3. Double-click `Cyber9.exe`, or run `cyber9.bat` from the source directory.
4. The launcher generates local secrets, builds the application and isolated worker images, starts PostgreSQL and the application services, and waits for the health endpoint.
5. Open **http://127.0.0.1:8787**. Use the one-time setup token printed by the launcher to set the administrator password.

The first launch requires Internet access to download pinned container images and build dependencies. Cyber9 is hosted on your computer; outbound connections may be used for configured model providers, optional integrations, and explicitly authorised assessment targets, subject to the configured scope and egress controls.

The Windows launcher accepts `status`, `logs`, `restart`, `stop`, `down`, `rebuild`, and `open`. The `stop` and `down` commands preserve the persistent database and assessment data.

## Linux, macOS and WSL

Install Docker Engine or Docker Desktop, Docker Compose v2, and Buildx. From the extracted source directory, run:

```
./cyber9.sh start
```

Use `./cyber9.sh status`, `logs`, `restart`, `stop`, or `down` to manage the application. Native Linux uses bind-mounted data directories; Docker Desktop and WSL use the named-volume overlay. The Compose project and local images use the `cyber9` namespace.

## First sign-in

The initial administrator account identifier is **Cyber9**. Use the setup token printed by the launcher and choose a strong password. Keep the token and generated `.env` file private.

## Local language models

Cyber9 supports locally hosted inference through Ollama and other OpenAI-compatible local endpoints. To use DeepSeek locally:

1. Install Ollama on the host.
2. Download a model, such as `deepseek-r1:8b`:\
   ollama pull deepseek-r1:8b
3. Configure a model profile under **System → LLM** with base URL `http://host.docker.internal:11434` and model tag `deepseek-r1:8b`.
4. Where private endpoint routing is required, set `CYBER9_LLM_PRIVATE_ENDPOINTS=host.docker.internal:11434` in `.env`.
5. Restart Cyber9.

After the model weights and container images are cached, inference can run without a hosted LLM. A fully disconnected deployment must have all required container images, model weights, and optional tool assets downloaded in advance. Internet-based search, remote MCP services, notifications, and assessment of external targets still require network access.

## Core capabilities

- Natural-language assessment goals, planner decomposition, and concurrent worker execution.
- Shared Asset Graph and per-assessment Exploration Graph, linked through coverage anchors.
- Network reconnaissance, web application analysis, Android attack-surface inspection, and optional binary reverse engineering.
- Traffic recording, finding deduplication, evidence verification, and targeted retesting.
- Task-scoped worker containers, target-scope enforcement, deny-by-default egress, and human approval gates.
- Model-provider routing, local LLM support, MCP integrations, persistent memory, and lessons learned.

## Egress inspection and research use

Egress control is a key part of Cyber9's research focus. The platform is designed to constrain and make observable outbound activity generated during an assessment. Its deny-by-default proxy and related scope controls are intended to reduce unintended network access and provide a basis for examining how agent and worker activity interacts with network boundaries.

For empirical evaluation, researchers should document at least:

- the authorised target scope and any exclusions;
- the egress policy and relevant configuration in effect during each run;
- which actions required operator approval and how approvals were handled;
- the traffic and application evidence collected;
- blocked, permitted, and unexpected outbound requests;
- the test environment, software version, model configuration, and limitations affecting reproducibility.

Do not assume that the presence of an egress proxy or scope control makes every execution path risk-free. Validate the effective network boundary in the deployment environment before conducting an experiment. Use isolated test systems and controlled destinations wherever possible, and do not disable safeguards merely to obtain a result.

## Data and persistence

PostgreSQL and application data use persistent Docker volumes on Docker Desktop. Native Linux deployments use the configured host data directories. Rebuilding containers does not delete stored tasks or evidence. Do not run `docker compose down -v` unless you intentionally want to remove persistent data.

Useful manual Compose commands on Docker Desktop:

```
docker compose -p cyber9 -f docker-compose.yml -f docker-compose.desktop.yml ps
docker compose -p cyber9 -f docker-compose.yml -f docker-compose.desktop.yml logs -f cyber9
```

Assessment records and captured traffic may contain sensitive information. Restrict access to the host, protect backups and exported evidence, and apply an appropriate retention and deletion policy.

## Requirements and operational safety

- Windows 10/11, macOS, or Linux with a local Docker Engine.
- Docker Compose v2 and Docker Buildx.
- Docker Desktop with WSL 2 on Windows.
- Internet access for the first image build and any configured remote integrations.

Before each assessment:

1. Obtain written authorisation from the system owner.
2. Define and record the permitted targets, test window, methods, and exclusions.
3. Confirm the egress policy and verify that out-of-scope destinations are blocked.
4. Review approval requests before permitting sensitive or potentially disruptive actions.
5. Preserve logs and evidence securely, and stop the assessment if activity exceeds the authorised scope.

Local hosting does not grant permission to test a target. The operator remains responsible for validating scope, configuration, and the consequences of each action.

## Build verification

The source package includes local launchers and Docker Compose deployment files. Build and runtime verification must be performed on the target host with Docker available. If deployment fails, inspect `cyber9.bat logs` or `./cyber9.sh logs` and compare the local environment with [`INSTALL.md`](INSTALL.md).

For research reporting, distinguish between features implemented in the source, features enabled in the tested configuration, and behaviours empirically verified during an experiment. Do not present a capability as validated solely because its configuration option or code path exists.

## Source layout

- `agent/`, `db/`, `server/`, `cmd/`, `sandbox/`: orchestration, persistence, API, and execution services.
- `web/`: Cyber9 Next.js operator console.
- `docker-compose*.yml`, `Dockerfile*`: service deployment and isolated execution images.
- `cyber9.exe` (separate Windows package), `cyber9.bat`, `cyber9.ps1`, `cyber9.sh`: local launch and management tools.
- `LICENSE`: source attribution and licence information.

## Research and contribution notes

Cyber9 is intended to support empirical investigation of security-assessment systems, including agent coordination, execution control, evidence quality, and egress inspection. Research claims should be supported by recorded experiments, reproducible configurations, and clearly stated limitations. When publishing results, identify the Cyber9 version, environment, model and tool configuration, test scope, and evaluation procedure.

Contributions and derivative distributions should retain applicable ARTEX notices and comply with the licence terms for all included components and dependencies. Review third-party licences before redistribution.
