#!/usr/bin/env bash
set -euo pipefail

API_URL="$1"   # ex: https://abc123.execute-api.eu-west-1.amazonaws.com/fortune
COUNT=${COUNT:-200}

if [[ -z "${API_URL}" ]]; then
  echo "Usage: $0 <API_URL>"
  exit 1
fi

echo "Hitting ${API_URL} ${COUNT} times..."
for i in $(seq 1 $COUNT); do
  curl -s "$API_URL" | jq -r '.version' || true
  sleep 0.2
done | sort | uniq -c
