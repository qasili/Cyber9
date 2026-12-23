# Cyber9 MCP Stdio Server (`cyber9-mcp-server`)

`cmd/cyber9-mcp-server` exposes a running Cyber9 instance over the Model Context Protocol (MCP) JSON-RPC 2.0 stdio transport so external MCP clients and IDEs can inspect tasks, coverage, findings, egress posture, and reports, or start tasks and finding retests via Cyber9's authenticated HTTP API.

## Build

```bash
go build -trimpath -o cyber9-mcp-server ./cmd/cyber9-mcp-server
```

## Configuration

| Environment variable | Required | Description |
| --- | --- | --- |
| `CYBER9_URL` | Yes | Base `http://` or `https://` URL of the Cyber9 server (for example `http://127.0.0.1:8787`). Credentials embedded in the URL are rejected. |
| `CYBER9_TOKEN` | Recommended | Operator Bearer JWT sent in `Authorization: Bearer <token>`. Never logged or echoed in errors. |

## Security Boundaries

- **No approval bypass**: target-gate and command-intercept approvals remain human-only in the Cyber9 Web UI and are intentionally not exposed as MCP tools.
- **No redirect following**: HTTP redirects are refused so Bearer tokens cannot leak to another origin.
- **Strict ID validation**: `task_id` and `finding_id` must be positive integers before constructing API paths.
- **Bounded payloads**: JSON-RPC input lines are capped at 1 MiB and HTTP responses at 512 KiB.

## Available Tools

- Read-only: `cyber9_health`, `cyber9_list_tasks`, `cyber9_get_task`, `cyber9_list_findings`, `cyber9_get_task_coverage`, `cyber9_get_task_frontier`, `cyber9_get_task_egress`, `cyber9_get_task_report`
- Operator actions: `cyber9_create_task`, `cyber9_start_finding_retest`
