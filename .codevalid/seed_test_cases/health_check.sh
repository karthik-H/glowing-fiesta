#!/usr/bin/env bash
# CodeValid seed health check: builds and starts the service, then checks GET /health.
set -euo pipefail
cd "$(dirname "$0")/../.."

PORT="${PORT:-3999}"
npm ci --silent >/dev/null
npm run build --silent

PORT="$PORT" node dist/server.js >/dev/null 2>&1 &
SERVER_PID=$!
trap 'kill "$SERVER_PID" 2>/dev/null || true' EXIT

for _ in $(seq 1 50); do
  if body=$(curl -fsS "http://localhost:$PORT/health" 2>/dev/null); then
    if [ "$body" = '{"status":"ok"}' ]; then
      echo "CODEVALID_HEALTH_OK: $body"
      exit 0
    fi
    echo "Unexpected /health response: $body" >&2
    exit 1
  fi
  sleep 0.2
done

echo "Service did not respond on /health within 10s" >&2
exit 1
