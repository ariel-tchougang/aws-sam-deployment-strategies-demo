#!/usr/bin/env bash
# Forces the error alarm to ALARM during a deployment, as if the new release returned errors.
# CodeDeploy then stops the deployment and sends all the traffic back to the previous version.
# Run it while a deployment is in progress, for example during the 10% of a canary:
#
#   bash deploy.sh --release v3 --strategy Canary10Percent5Minutes     # first terminal
#   bash trigger-alarm.sh                                               # another terminal
#   Other options: --stack-name, --region (default eu-central-1), --profile
#
# "set-alarm-state" lasts only until the alarm's next evaluation, often a few seconds, and
# CodeDeploy checks the alarms from time to time. So the script sets the alarm again every
# 5 seconds, until CodeDeploy reacts (3 minutes at most).
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

usage() { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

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

alarm=$(stack_resource LambdaErrorAlarm)
deployment=$(list_deployments --include-only-statuses InProgress) || die 'Listing the CodeDeploy deployments failed.'
deployment=${deployment%%[[:space:]]*}
if [ -z "$deployment" ] || [ "$deployment" = 'None' ]; then
  die 'No deployment in progress. Start one first, for example:
  bash deploy.sh --release v3 --strategy Canary10Percent5Minutes
then run this script while the new release has 10% of the traffic.'
fi

echo "Deployment $deployment in progress. Every 5 s until CodeDeploy reacts:"
echo "  aws cloudwatch set-alarm-state --alarm-name $alarm --state-value ALARM --state-reason \"...\""
for _ in $(seq 1 36); do
  aws cloudwatch set-alarm-state --alarm-name "$alarm" --state-value ALARM \
    --state-reason 'Demo: set by hand with trigger-alarm' "${AWS_ARGS[@]}" || die 'Setting the alarm failed.'
  status=$(aws deploy get-deployment --deployment-id "$deployment" --query 'deploymentInfo.status' \
    --output text "${AWS_ARGS[@]}" | tr -d '\r') || die 'Reading the deployment failed.'
  echo "$(date +%H:%M:%S)  alarm: ALARM   deployment: $status"
  case "$status" in InProgress|Created|Queued|Ready) sleep 5 ;; *) break ;; esac
done

echo
aws deploy get-deployment --deployment-id "$deployment" "${AWS_ARGS[@]}" --output text \
  --query 'deploymentInfo.[status, errorInformation.code, errorInformation.message]'
echo 'The alarm goes back to OK by itself at its next evaluation: the function had no errors.'
