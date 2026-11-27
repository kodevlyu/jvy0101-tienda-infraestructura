#!/usr/bin/env bash
set -euo pipefail

export AWS_PAGER=""

AWS="/usr/local/bin/aws"
REGION="us-east-1"

echo "=== APROVISIONAMIENTO AWS ==="

DLQ_URL=$("$AWS" sqs create-queue \
    --queue-name tienda-pedidos-dlq \
    --attributes MessageRetentionPeriod=1209600,SqsManagedSseEnabled=true \
    --region "$REGION" \
    --query QueueUrl \
    --output text)

DLQ_ARN=$("$AWS" sqs get-queue-attributes \
    --queue-url "$DLQ_URL" \
    --attribute-names QueueArn \
    --region "$REGION" \
    --query Attributes.QueueArn \
    --output text)

ATTRIBUTES=$(python3 - "$DLQ_ARN" <<'PY'
import json
import sys

print(json.dumps({
    "VisibilityTimeout": "60",
    "MessageRetentionPeriod": "345600",
    "ReceiveMessageWaitTimeSeconds": "10",
    "SqsManagedSseEnabled": "true",
    "RedrivePolicy": json.dumps({
        "deadLetterTargetArn": sys.argv[1],
        "maxReceiveCount": 3
    })
}))
PY
)

QUEUE_URL=$("$AWS" sqs create-queue \
    --queue-name tienda-pedidos-eventos \
    --attributes "$ATTRIBUTES" \
    --region "$REGION" \
    --query QueueUrl \
    --output text)

echo "Cola principal: $QUEUE_URL"
echo "Cola DLQ: $DLQ_URL"

"$AWS" sqs get-queue-attributes \
    --queue-url "$QUEUE_URL" \
    --attribute-names All \
    --region "$REGION"

echo "APROVISIONAMIENTO EXITOSO"
