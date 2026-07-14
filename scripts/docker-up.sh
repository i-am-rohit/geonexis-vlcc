#!/usr/bin/env bash
# Start the full Geonexis stack with Docker Compose.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

if [[ ! -f .env ]]; then
  echo "Creating .env from docker-compose.env.example"
  cp docker-compose.env.example .env
fi

# shellcheck disable=SC1091
set -a
source .env
set +a

API_PORT="${API_PORT:-8000}"
WEB_PORT="${WEB_PORT:-3000}"
OLLAMA_PORT="${OLLAMA_PORT:-11434}"

echo "==> Building and starting containers..."
docker compose up -d --build

echo ""
echo "==> Waiting for API health..."
for _ in $(seq 1 40); do
  if curl -sf "http://127.0.0.1:${API_PORT:-8000}/health" >/dev/null 2>&1; then
    break
  fi
  sleep 3
done

if curl -sf "http://127.0.0.1:${API_PORT:-8000}/health" >/dev/null 2>&1; then
  echo "API healthy: http://127.0.0.1:${API_PORT:-8000}/health"
else
  echo "WARNING: API not healthy yet. Check logs: docker compose logs -f api"
fi

if curl -sf "http://127.0.0.1:${WEB_PORT:-3000}/" >/dev/null 2>&1; then
  echo "Web ready:  http://localhost:${WEB_PORT:-3000}"
else
  echo "WARNING: Web not ready yet. Check logs: docker compose logs -f web"
fi

echo ""
echo "Docker stack started."
echo "  Web portal : http://localhost:${WEB_PORT:-3000}"
echo "  API        : http://127.0.0.1:${API_PORT:-8000}"
echo "  API docs   : http://127.0.0.1:${API_PORT:-8000}/docs"
echo "  Ollama     : http://127.0.0.1:${OLLAMA_PORT:-11434}"
echo ""
echo "Login: admin@geonexis.local / Admin@123"
echo ""
echo "Useful commands:"
echo "  docker compose logs -f"
echo "  docker compose ps"
echo "  docker compose down"
echo "  docker compose down -v   # also remove DB + model volumes"
