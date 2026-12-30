#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

COMPOSE_LINK="docker-compose.yml"
ENV_FILE=".env"

if [[ ! -e "$COMPOSE_LINK" && ! -L "$COMPOSE_LINK" ]]; then
    echo "$COMPOSE_LINK : Not found"
    exit 0
fi

CMD=(docker compose -f "$COMPOSE_LINK")
[[ -f "$ENV_FILE" ]] && CMD+=(--env-file "$ENV_FILE")

if [[ -z "$("${CMD[@]}" ps --status running -q)" ]]; then
    echo "$COMPOSE_LINK : No active container"
    exit 0
fi

echo "Stopping stack ..."
"${CMD[@]}" down
echo "Stack stopped"
