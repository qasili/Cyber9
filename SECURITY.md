# Security policy

Cyber9 executes security tooling and handles credentials, evidence and target-scope information. Treat the host, Docker engine, configuration files, database, runner and egress proxy as part of the security boundary. Keep the worker sandbox and deny-by-default egress controls enabled.

## Reporting a vulnerability

This local distribution does not operate a public vulnerability-reporting inbox or promise a response time. If Cyber9 was supplied by an organisation, report the issue through that organisation's established security contact. Otherwise, contact the maintainer or distributor from whom you obtained the package. Do not include live credentials, private target data or unredacted traffic captures in an initial report.

## Operational guidance

- Run Cyber9 on a supported, patched host.
- Keep Docker Desktop/Engine and container images updated.
- Do not expose the management interface directly to the public Internet.
- Define explicit authorised target scope before starting an assessment.
- Review approval requests and preserve audit/evidence records.
- Store `.env`, signing keys, database volumes and model weights with appropriate filesystem protections.
