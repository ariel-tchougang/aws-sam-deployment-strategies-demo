#!/usr/bin/env bash
# Deploys a release of the API. The first run creates the stack. The next ones change the
# release: CodeDeploy then moves the traffic with the chosen strategy, and the script waits
# until the end (about 10 minutes with Linear10PercentEvery1Minute).
#
#   bash deploy.sh --release v1 --strategy AllAtOnce
#   bash deploy.sh --release v2 --strategy Canary10Percent5Minutes --fail-hook
#   bash deploy.sh --release v2 --strategy Linear10PercentEvery1Minute
#   bash deploy.sh --release v3 --strategy Canary10Percent5Minutes   # then bash trigger-alarm.sh
#   Other options: --hook-delay 30, --stack-name, --region (default eu-central-1), --profile
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

RELEASE=''
STRATEGY=''
FAIL_HOOK='false'
HOOK_DELAY='30'
while [ $# -gt 0 ]; do
  case "$1" in
    --release) need "$@"; RELEASE=$2; shift 2 ;;
    --strategy) need "$@"; STRATEGY=$2; shift 2 ;;
    --fail-hook) FAIL_HOOK='true'; shift ;;
    --hook-delay) need "$@"; HOOK_DELAY=$2; shift 2 ;;
    --stack-name) need "$@"; STACK_NAME=$2; shift 2 ;;
    --region) need "$@"; REGION=$2; shift 2 ;;
    --profile) need "$@"; PROFILE_NAME=$2; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown option: $1" >&2; usage 1 ;;
  esac
done
[ -n "$RELEASE" ] || die 'Add --release v1 (letters and digits only).'
[[ "$RELEASE" =~ ^[A-Za-z0-9]+$ ]] || die "Release '$RELEASE': letters and digits only (e.g. v2)."
case "$STRATEGY" in
  AllAtOnce|Canary10Percent5Minutes|Linear10PercentEvery1Minute) ;;
  *) die 'Add --strategy AllAtOnce, Canary10Percent5Minutes or Linear10PercentEvery1Minute.' ;;
esac
start
# Deployments created after this time belong to this run
STARTED=$(date -u +%Y-%m-%dT%H:%M:%SZ)

echo "== Deploying release $RELEASE ($STRATEGY, test hook fails: $FAIL_HOOK) in $REGION"
# No "sam build" needed: the functions use only the AWS SDK, which Lambda provides.
# --template-file: never pick up an old .aws-sam/build folder.
if ! sam_cli deploy --template-file template.yaml --stack-name "$STACK_NAME" \
  --capabilities CAPABILITY_IAM --resolve-s3 --no-confirm-changeset --no-fail-on-empty-changeset \
  --parameter-overrides "DeployStrategy=$STRATEGY" "ReleaseName=$RELEASE" \
  "FailHook=$FAIL_HOOK" "HookDelaySeconds=$HOOK_DELAY" "${AWS_ARGS[@]}"; then
  # A release stopped by CodeDeploy (test hook or alarm) ends with the stack rolled back.
  # Any other failure is a real one.
  status=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" "${AWS_ARGS[@]}" \
    --query 'Stacks[0].StackStatus' --output text 2>/dev/null | tr -d '\r' || true)
  reason=''
  if [ "$status" = 'UPDATE_ROLLBACK_COMPLETE' ]; then reason=$(stop_reason "$STARTED" || true); fi
  echo
  case "$reason" in
    HOOK_EXECUTION_FAILURE*)
      echo 'Expected: the test hook rejected the release. CodeDeploy stopped before the new'
      echo 'version got any traffic, and CloudFormation rolled the stack back.' ;;
    ALARM_ACTIVE*)
      echo 'Expected: the alarm fired. CodeDeploy sent all the traffic back to the previous'
      echo 'version, and CloudFormation rolled the stack back.' ;;
    *) die "The deployment failed. See the CloudFormation events of $STACK_NAME." ;;
  esac
  echo "CodeDeploy says: $(printf '%s' "$reason" | tr '\t' ' ')"
  exit 0
fi

echo
echo 'Outputs:'
aws cloudformation describe-stacks --stack-name "$STACK_NAME" "${AWS_ARGS[@]}" \
  --query 'Stacks[0].Outputs[].[OutputKey, OutputValue]' --output table
