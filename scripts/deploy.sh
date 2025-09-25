#!/usr/bin/env bash
set -euo pipefail

# Parse named parameters
while [[ $# -gt 0 ]]; do
  case $1 in
    --region) REGION_PARAM="$2"; shift 2 ;;
    --profile) PROFILE_PARAM="$2"; shift 2 ;;
    --release) RELEASE_PARAM="$2"; shift 2 ;;
    --fail-hook) FAIL_HOOK_PARAM="$2"; shift 2 ;;
    --strategy) STRATEGY_PARAM="$2"; shift 2 ;;
    --stack-name) STACK_NAME_PARAM="$2"; shift 2 ;;
    *) echo "Unknown parameter: $1"; exit 1 ;;
  esac
done

STACK_NAME=${STACK_NAME_PARAM:-${STACK_NAME:-sam-deploy-strategies-demo}}
STRATEGY=${STRATEGY_PARAM:-${STRATEGY:-Canary10Percent5Minutes}}   # AllAtOnce | Canary10Percent5Minutes | Linear10PercentEvery1Minute
RELEASE=${RELEASE_PARAM:-${RELEASE:-v1}}                          # v1 or v2
FAIL_HOOK=${FAIL_HOOK_PARAM:-${FAIL_HOOK:-false}}                 # true to simulate rollback

AWS_ARGS=()
[[ -n "${REGION_PARAM:-}" ]] && AWS_ARGS+=(--region "$REGION_PARAM")
[[ -n "${PROFILE_PARAM:-}" ]] && AWS_ARGS+=(--profile "$PROFILE_PARAM")

sam build
sam deploy --stack-name "$STACK_NAME" --capabilities CAPABILITY_IAM \
  --resolve-s3 \
  --parameter-overrides DeployStrategy="$STRATEGY" ReleaseName="$RELEASE" FailHook="$FAIL_HOOK" \
  --no-fail-on-empty-changeset "${AWS_ARGS[@]}"

echo
echo "➡️  CloudFormation Outputs:"
aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs" --output table "${AWS_ARGS[@]}"
