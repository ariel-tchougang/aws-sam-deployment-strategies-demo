#!/usr/bin/env bash
# Deletes the demo: the stack (API, functions, CodeDeploy application, alarm, dashboard),
# then the Lambda logs, which Lambda creates itself so the stack doesn't delete them.
#
#   bash cleanup.sh
#   Other options: --stack-name, --region (default eu-central-1), --profile
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

usage() { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --stack-name) need "$@"; STACK_NAME=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown option: $1" >&2; usage 1 ;;
  esac
done
start

echo "== Deleting $STACK_NAME in $REGION"
sam_cli delete --stack-name "$STACK_NAME" --no-prompts "${AWS_ARGS[@]}" ||
  die "Deleting $STACK_NAME failed. A deployment in progress? Wait for its end, then try again."

for prefix in "/aws/lambda/$STACK_NAME-" "/aws/lambda/CodeDeployHook_$STACK_NAME"; do
  groups=$(aws logs describe-log-groups --log-group-name-prefix "$prefix" "${AWS_ARGS[@]}" \
    --query 'logGroups[].logGroupName' --output text | tr -d '\r') || die 'Listing the log groups failed.'
  for group in $groups; do
    [ "$group" = 'None' ] && continue
    aws logs delete-log-group --log-group-name "$group" "${AWS_ARGS[@]}" ||
      die "Deleting the log group $group failed."
    echo "Deleted the log group $group"
  done
done
echo 'Done.'
