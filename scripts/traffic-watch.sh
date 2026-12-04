#!/usr/bin/env bash
# Calls the API without stopping and prints, every 20 calls, which release answered.
# Leave it running in a second terminal during a deployment. Stop it with Ctrl+C.
#
#   bash traffic-watch.sh
#   12:03:04   v1  90%   v2  10%   (20 calls)
#   Other options: --url (default: read from the stack), --batch 20, --rounds 0 (0 = no end),
#   --stack-name, --region (default eu-central-1), --profile
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

URL=''
BATCH=20
ROUNDS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --url) need "$@"; URL=$2; shift 2 ;;
    --batch) need "$@"; BATCH=$2; shift 2 ;;
    --rounds) need "$@"; ROUNDS=$2; shift 2 ;;
    --stack-name) need "$@"; STACK_NAME=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown option: $1" >&2; usage 1 ;;
  esac
done
start
[ -n "$URL" ] || URL=$(stack_output ApiEndpoint)

echo "Calling $URL ($BATCH calls per line, Ctrl+C to stop)"
round=0
while [ "$ROUNDS" -eq 0 ] || [ "$round" -lt "$ROUNDS" ]; do
  round=$((round + 1))
  answers=()
  for _ in $(seq 1 "$BATCH"); do
    # The release that answered, or "error"
    version=$(curl -s --max-time 5 "$URL" | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' || true)
    answers+=("${version:-error}")
    sleep 0.2
  done
  printf '%s ' "$(date +%H:%M:%S)"
  printf '%s\n' "${answers[@]}" | sort | uniq -c |
    awk -v n="$BATCH" '{ printf "  %5s %3d%%", $2, $1 * 100 / n }'
  printf '   (%s calls)\n' "$BATCH"
done
