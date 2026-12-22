#!/usr/bin/env bash
set -euo pipefail

URL="${IP_URL:-http://localhost:8080}"

if curl -sf --max-time 5 "$URL" > /dev/null; then
  exit 0
else
  exit 1
fi
