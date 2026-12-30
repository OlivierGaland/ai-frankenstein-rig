#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

COMPOSE_LINK="docker-compose.yml"
ENV_FILE=".env"

mapfile -t COMPOSE_FILES < <(ls -1 docker-compose.*.yml 2>/dev/null || true)

if [[ "${#COMPOSE_FILES[@]}" -eq 0 ]]; then
    echo "Did not find any stack : docker-compose.*.yml in $SCRIPT_DIR."
    exit 1
fi

echo "Available configurations :"
for i in "${!COMPOSE_FILES[@]}"; do
    printf "  [%d] %s\n" "$((i + 1))" "${COMPOSE_FILES[$i]}"
done

read -r -p "Select stack to run : " CHOICE

if ! [[ "$CHOICE" =~ ^[0-9]+$ ]] || (( CHOICE < 1 || CHOICE > ${#COMPOSE_FILES[@]} )); then
    echo "Invalid choice"
    exit 1
fi

SELECTED_FILE="${COMPOSE_FILES[$((CHOICE - 1))]}"

"$SCRIPT_DIR/stop-stack.sh" > /dev/null

echo "Updating : $COMPOSE_LINK -> $SELECTED_FILE"
ln -sfn "$SELECTED_FILE" "$COMPOSE_LINK"

CMD=(docker compose -f "$COMPOSE_LINK")
[[ -f "$ENV_FILE" ]] && CMD+=(--env-file "$ENV_FILE")

echo "Starting stack ..."
"${CMD[@]}" up -d

echo "Container state :"
"${CMD[@]}" ps
