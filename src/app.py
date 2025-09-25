import json
import os
import random

RESPONSES = ["Hello world from {version}", "{version} says hi", "{version} online", "Brand new release {version}"]

def lambda_handler(event, context):
    release = os.getenv("RELEASE_NAME", "v1")
    msg = random.choice(RESPONSES).format(version=release)
    version_label = release
    deployment_strategy = "Linear10PercentEvery1Minute"

    body = {
        "version": version_label,
        "msg": msg,
        "executedVersion": os.getenv("AWS_LAMBDA_FUNCTION_VERSION", "$LATEST"),
        "deployment_strategy": deployment_strategy
    }
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body)
    }
