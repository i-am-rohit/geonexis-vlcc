#!/usr/bin/env bash
# Interactive wrapper: ensures stack, then keeps this terminal attached to Vite logs.
# Prefer ./scripts/ensure-stack.sh for a fire-and-forget start.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"${ROOT}/scripts/ensure-stack.sh"

# shellcheck disable=SC1090
source "${ROOT}/config/api.env"
WEB_PORT="${GEONEXIS_WEB_PORT:-3000}"

echo ""
echo "Stack is running in the background."
echo "  Web: http://localhost:${WEB_PORT}"
echo "  Tail web log:  tail -f /tmp/geonexis-vite.log"
echo "  Tail API log:  tail -f /tmp/geonexis-uvicorn.log"
echo "Press Ctrl+C to exit this helper (API + web keep running)."
echo ""

trap 'exit 0' INT TERM
tail -f /tmp/geonexis-vite.log /tmp/geonexis-uvicorn.log
