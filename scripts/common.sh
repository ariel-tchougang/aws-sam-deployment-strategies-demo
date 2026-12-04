# Shared by the other scripts (sourced, not run). Reads nothing and changes nothing by itself.
# Works with bash on Linux, macOS, AWS CloudShell and Git Bash (Windows).
# shellcheck shell=bash
set -euo pipefail
export AWS_PAGER=''

REGION='eu-central-1'
PROFILE_NAME=''
STACK_NAME='sam-deploy-strategies-demo'

# All paths are relative to the demo folder
cd "$(dirname "${BASH_SOURCE[0]}")/.."

die() { echo "ERROR: $*" >&2; exit 1; }
need() { [ $# -ge 2 ] || die "$1 needs a value. See --help."; }

# Call once, after the options are read
start() {
  AWS_ARGS=(--region "$REGION")
  if [ -n "$PROFILE_NAME" ]; then AWS_ARGS+=(--profile "$PROFILE_NAME"); fi
}

# On Windows, SAM is installed as sam.cmd
sam_cli() {
  if command -v sam >/dev/null 2>&1; then sam "$@"; else sam.cmd "$@"; fi
}

# stack_output <output key>: prints one output of the stack
stack_output() {
  local value
  value=$(aws cloudformation describe-stacks --stack-name "$STACK_NAME" --output text "${AWS_ARGS[@]}" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" | tr -d '\r') ||
    die "Reading the stack $STACK_NAME failed. Is the demo deployed in $REGION?"
  [ -n "$value" ] && [ "$value" != 'None' ] || die "The stack $STACK_NAME has no output named $1."
  printf '%s' "$value"
}

# stack_resource <logical ID>: prints the physical ID (name) of a resource of the stack,
# for example the alarm, or the CodeDeploy application and deployment group that SAM creates
stack_resource() {
  local value
  value=$(aws cloudformation describe-stack-resource --stack-name "$STACK_NAME" --logical-resource-id "$1" \
    --query 'StackResourceDetail.PhysicalResourceId' --output text "${AWS_ARGS[@]}" | tr -d '\r') ||
    die "Reading the resource $1 of $STACK_NAME failed. Is the demo deployed in $REGION?"
  printf '%s' "$value"
}

# list_deployments <options...>: IDs of the deployments of the demo's deployment group
list_deployments() {
  aws deploy list-deployments --application-name "$(stack_resource ServerlessDeploymentApplication)" \
    --deployment-group-name "$(stack_resource FortuneFunctionDeploymentGroup)" \
    --query 'deployments' --output text "$@" "${AWS_ARGS[@]}" | tr -d '\r'
}

# stop_reason <ISO time>: "CODE<tab>message" of a deployment that CodeDeploy stopped since
# that time because of the test hook (HOOK_EXECUTION_FAILURE) or the alarm (ALARM_ACTIVE)
stop_reason() {
  local ids
  ids=$(list_deployments --create-time-range "start=$1") || return 1
  [ -n "$ids" ] && [ "$ids" != 'None' ] || return 1
  # shellcheck disable=SC2086 # one argument per ID
  aws deploy batch-get-deployments --deployment-ids $ids --output text "${AWS_ARGS[@]}" \
    --query "deploymentsInfo[?errorInformation.code=='HOOK_EXECUTION_FAILURE' || errorInformation.code=='ALARM_ACTIVE'] | [0].[errorInformation.code, errorInformation.message]" |
    tr -d '\r'
}
