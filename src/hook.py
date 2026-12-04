import os
import json
import boto3
import time

def lambda_handler(event, context):
    """
    Hook PreTraffic/PostTraffic: CodeDeploy calls it before and after moving the traffic,
    and waits for its verdict. A real hook would test the new version here.
    - If FAIL_HOOK == "true", it pretends to test for HOOK_DELAY_SECONDS, then rejects the
      release (deliberate failure). The effect we're after: CodeDeploy stops before the new
      version gets any traffic, and CloudFormation rolls the stack back.
    - Else success.
    """
    codedeploy = boto3.client('codedeploy')
    deployment_id = event['DeploymentId']
    lifecycle_event_hook_execution_id = event['LifecycleEventHookExecutionId']
    
    fail = os.getenv("FAIL_HOOK", "false").lower() == "true"
    delay_seconds = int(os.getenv("HOOK_DELAY_SECONDS", "30"))
    
    try:
        if fail:
            print(f"Simulating validation for {delay_seconds} seconds before failing...")
            time.sleep(delay_seconds)
            # Report failure to CodeDeploy
            codedeploy.put_lifecycle_event_hook_execution_status(
                deploymentId=deployment_id,
                lifecycleEventHookExecutionId=lifecycle_event_hook_execution_id,
                status='Failed'
            )
            return {'statusCode': 200, 'body': 'Hook failed intentionally after delay'}
        else:
            print("Hook validation successful")
            # Report success to CodeDeploy
            codedeploy.put_lifecycle_event_hook_execution_status(
                deploymentId=deployment_id,
                lifecycleEventHookExecutionId=lifecycle_event_hook_execution_id,
                status='Succeeded'
            )
            return {'statusCode': 200, 'body': 'Hook succeeded'}
    except Exception as e:
        # Report failure to CodeDeploy in case of any error
        codedeploy.put_lifecycle_event_hook_execution_status(
            deploymentId=deployment_id,
            lifecycleEventHookExecutionId=lifecycle_event_hook_execution_id,
            status='Failed'
        )
        raise e
