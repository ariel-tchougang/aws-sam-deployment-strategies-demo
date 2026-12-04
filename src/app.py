import json
import os
import random

RESPONSES = ["Hello world from {version} - Dev on AWS Training Class", "{version} says hi - Dev on AWS Training Class", "{version} online", "Brand new release {version}", "AWS Training Demo release {version}"]

def lambda_handler(event, context):
    # Each Lambda version keeps the environment it was published with: v1 answers "v1"
    release = os.getenv("RELEASE_NAME", "demo-v10")
    msg = random.choice(RESPONSES).format(version=release)

    body = {
        "version": release,
        "msg": msg,
        "executedVersion": os.getenv("AWS_LAMBDA_FUNCTION_VERSION", "$LATEST"),
        "deployment_strategy": os.getenv("DEPLOY_STRATEGY", "unknown")
    }
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body)
    }
