#!/usr/bin/env bash
set -euo pipefail
cd "$(cd "$(dirname "$0")" && pwd)"

ACTION="${1:-start}"
COMPOSE=(docker compose --project-name cyber9 -f docker-compose.yml)
# Docker Desktop's VM-backed host filesystems need named volumes for the
# permission-sensitive /app/data, /app/keys and /app/skills mounts. Native Linux
# keeps the upstream bind mounts so the runner and panel share the same paths.
case "$(uname -s)" in
  Darwin) COMPOSE+=(-f docker-compose.desktop.yml) ;;
  Linux)
    if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
      COMPOSE+=(-f docker-compose.desktop.yml)
    fi
    ;;
esac

info() { printf '\033[36m[Cyber9]\033[0m %s\n' "$*"; }
ok()   { printf '\033[32m[Cyber9]\033[0m %s\n' "$*"; }
fail() { printf '\033[31m[Cyber9]\033[0m %s\n' "$*" >&2; exit 1; }

new_secret() {
  if command -v openssl >/dev/null 2>&1; then openssl rand -hex 32
  else od -An -N32 -tx1 /dev/urandom | tr -d ' \n'
  fi
}
set_env() {
  local key="$1" value="$2" tmp
  tmp="$(mktemp)"
  if grep -q "^${key}=" .env; then
    awk -v key="$key" -v value="$value" 'BEGIN{FS=OFS="="} $1==key {$0=key "=" value; found=1} {print} END{if(!found) print key "=" value}' .env > "$tmp"
  else
    cat .env > "$tmp"
    printf '\n%s=%s\n' "$key" "$value" >> "$tmp"
  fi
  chmod 600 "$tmp" 2>/dev/null || true
  mv "$tmp" .env
}
check_docker() {
  command -v docker >/dev/null 2>&1 || fail 'Docker was not found. Install Docker Engine or Docker Desktop first.'
  docker compose version >/dev/null 2>&1 || fail 'Docker Compose v2 is required.'
  docker buildx version >/dev/null 2>&1 || fail 'Docker Buildx is required.'
  docker info >/dev/null 2>&1 || fail 'Docker Engine is not running or this user cannot access it.'
}
init_env() {
  if [[ ! -f .env ]]; then cp .env.example .env; chmod 600 .env; ok 'Created .env from .env.example.'; fi
  local pg runner
  pg="$(sed -n 's/^POSTGRES_PASSWORD=//p' .env | head -n1)"
  if [[ -z "$pg" || "$pg" == 'change-me-please' ]]; then set_env POSTGRES_PASSWORD "$(new_secret)"; ok 'Generated PostgreSQL password.'; fi
  runner="$(sed -n 's/^CYBER9_RUNNER_TOKEN=//p' .env | head -n1)"
  if [[ -z "$runner" ]]; then set_env CYBER9_RUNNER_TOKEN "$(new_secret)"; ok 'Generated private runner token.'; fi
  set_env CYBER9_BIND_ADDR 127.0.0.1
  set_env CYBER9_VERSION cyber9-local
  set_env CYBER9_EGRESS_NET cyber9-egress-net
  set_env CYBER9_CAPTURE_NET cyber9-capture-net
  set_env CYBER9_TASK_NET_PREFIX cyber9-task-
}
usage() {
  cat <<'EOF'
Cyber9 local launcher
  ./cyber9.sh             Build and start Cyber9
  ./cyber9.sh start       Build and start Cyber9
  ./cyber9.sh status      Show service status
  ./cyber9.sh logs        Follow server logs
  ./cyber9.sh restart     Restart running services
  ./cyber9.sh stop        Stop services; preserve data
  ./cyber9.sh down        Remove containers/networks; preserve data volumes
EOF
}

case "$ACTION" in
  help|-h|--help) usage ;;
  start)
    check_docker
    init_env
    info 'Building Cyber9 application and runner images. The first build downloads dependencies.'
    "${COMPOSE[@]}" build cyber9 cyber9-runner
    "${COMPOSE[@]}" --profile build-only build cyber9-worker cyber9-egress-proxy
    info 'Starting PostgreSQL, Cyber9 and the isolated task runner.'
    "${COMPOSE[@]}" up -d
    sleep 3
    ok 'Cyber9 services started. Open http://localhost:8787'
    "${COMPOSE[@]}" logs --no-color --tail=250 cyber9 2>&1 | grep -F 'Setup token for the /setup page:' || true
    ;;
  status) check_docker; "${COMPOSE[@]}" ps ;;
  logs) check_docker; "${COMPOSE[@]}" logs -f cyber9 ;;
  restart) check_docker; "${COMPOSE[@]}" restart; ok 'Services restarted.' ;;
  stop) check_docker; "${COMPOSE[@]}" stop; ok 'Services stopped. Persistent data retained.' ;;
  down) check_docker; "${COMPOSE[@]}" down; ok 'Containers and networks removed. Persistent data volumes retained.' ;;
  *) usage; fail "Unknown action: $ACTION" ;;
esac
