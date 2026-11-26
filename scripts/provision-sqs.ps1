param(
    [string]$Region = "us-east-1"
)

$ErrorActionPreference = "Stop"
$env:AWS_PAGER = ""

function Invoke-Aws {
    param([string[]]$Arguments)

    $result = & aws @Arguments

    if ($LASTEXITCODE -ne 0) {
        throw "Error ejecutando AWS CLI"
    }

    return $result
}

$dlqName = "tienda-pedidos-dlq"
$queueName = "tienda-pedidos-eventos"

$dlqUrl = Invoke-Aws -Arguments @(
    "sqs", "create-queue",
    "--queue-name", $dlqName,
    "--attributes",
    "MessageRetentionPeriod=1209600,SqsManagedSseEnabled=true",
    "--region", $Region,
    "--query", "QueueUrl",
    "--output", "text"
)

$dlqArn = Invoke-Aws -Arguments @(
    "sqs", "get-queue-attributes",
    "--queue-url", $dlqUrl,
    "--attribute-names", "QueueArn",
    "--region", $Region,
    "--query", "Attributes.QueueArn",
    "--output", "text"
)

$redrive = @{
    deadLetterTargetArn = $dlqArn
    maxReceiveCount = "3"
} | ConvertTo-Json -Compress

$attributes = @{
    VisibilityTimeout = "60"
    MessageRetentionPeriod = "345600"
    ReceiveMessageWaitTimeSeconds = "10"
    SqsManagedSseEnabled = "true"
    RedrivePolicy = $redrive
} | ConvertTo-Json -Compress

$tempFile = Join-Path $env:TEMP (
    "sqs-attributes-" + [guid]::NewGuid() + ".json"
)

try {
    $attributes | Set-Content $tempFile -Encoding ascii

    $queueUrl = Invoke-Aws -Arguments @(
        "sqs", "create-queue",
        "--queue-name", $queueName,
        "--attributes", "file://$tempFile",
        "--region", $Region,
        "--query", "QueueUrl",
        "--output", "text"
    )

    Write-Host "SQS configurado correctamente" -ForegroundColor Green
    Write-Host "Cola principal: $queueUrl"
    Write-Host "Cola de errores: $dlqUrl"

    Invoke-Aws -Arguments @(
        "sqs", "get-queue-attributes",
        "--queue-url", $queueUrl,
        "--attribute-names", "All",
        "--region", $Region,
        "--output", "json"
    )
}
finally {
    Remove-Item $tempFile -ErrorAction SilentlyContinue
}
