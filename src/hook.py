import os
import json
import boto3

def lambda_handler(event, context):
    """
    Hook PreTraffic/PostTraffic.
    - If FAIL_HOOK == "true", we emulate a failure => CodeDeploy stop/rollback.
    - Else success.
    """
    codedeploy = boto3.client('codedeploy')
    deployment_id = event['DeploymentId']
    lifecycle_event_hook_execution_id = event['LifecycleEventHookExecutionId']
    
    fail = os.getenv("FAIL_HOOK", "false").lower() == "true"
    
    try:
        if fail:
            # Report failure to CodeDeploy
            codedeploy.put_lifecycle_event_hook_execution_status(
                deploymentId=deployment_id,
                lifecycleEventHookExecutionId=lifecycle_event_hook_execution_id,
                status='Failed'
            )
            return {'statusCode': 200, 'body': 'Hook failed intentionally'}
        else:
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
