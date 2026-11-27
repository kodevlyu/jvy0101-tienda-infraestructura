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

$root = Split-Path $PSScriptRoot -Parent
$nombre = "tienda-procesar-pedido"

$rol = Invoke-Aws -Arguments @(
    "iam", "get-role",
    "--role-name", "LabRole",
    "--query", "Role.Arn",
    "--output", "text"
)

$queueUrl = Invoke-Aws -Arguments @(
    "sqs", "get-queue-url",
    "--queue-name", "tienda-pedidos-eventos",
    "--region", $Region,
    "--query", "QueueUrl",
    "--output", "text"
)

$queueArn = Invoke-Aws -Arguments @(
    "sqs", "get-queue-attributes",
    "--queue-url", $queueUrl,
    "--attribute-names", "QueueArn",
    "--region", $Region,
    "--query", "Attributes.QueueArn",
    "--output", "text"
)

$zip = Join-Path $env:TEMP (
    "lambda-pedidos-" + [guid]::NewGuid() + ".zip"
)

try {

    Compress-Archive `
        -Path "$root\lambda\procesar-pedido\lambda_function.py" `
        -DestinationPath $zip -Force

    $funciones = Invoke-Aws -Arguments @(
        "lambda", "list-functions",
        "--region", $Region,
        "--output", "json"
    ) | ConvertFrom-Json

    $existente = $funciones.Functions |
        Where-Object { $_.FunctionName -eq $nombre }

    if ($existente) {

        Write-Host "Lambda existente: $nombre"

    } else {

        Invoke-Aws -Arguments @(
            "lambda", "create-function",
            "--function-name", $nombre,
            "--runtime", "python3.12",
            "--role", $rol,
            "--handler", "lambda_function.lambda_handler",
            "--zip-file", "fileb://$zip",
            "--timeout", "10",
            "--memory-size", "128",
            "--region", $Region
        ) | Out-Null

        Write-Host "Lambda creada correctamente"
    }

    Invoke-Aws -Arguments @(
        "lambda", "wait", "function-active-v2",
        "--function-name", $nombre,
        "--region", $Region
    ) | Out-Null

    $mappings = Invoke-Aws -Arguments @(
        "lambda", "list-event-source-mappings",
        "--function-name", $nombre,
        "--event-source-arn", $queueArn,
        "--region", $Region,
        "--output", "json"
    ) | ConvertFrom-Json

    if ($mappings.EventSourceMappings.Count -eq 0) {

        Invoke-Aws -Arguments @(
            "lambda", "create-event-source-mapping",
            "--function-name", $nombre,
            "--event-source-arn", $queueArn,
            "--batch-size", "5",
            "--function-response-types",
            "ReportBatchItemFailures",
            "--enabled",
            "--region", $Region
        ) | Out-Null

        Write-Host "Integracion SQS creada"

    } else {

        foreach ($mapping in $mappings.EventSourceMappings) {

            if ($mapping.State -eq "Disabled") {

                Invoke-Aws -Arguments @(
                    "lambda", "update-event-source-mapping",
                    "--uuid", $mapping.UUID,
                    "--enabled",
                    "--region", $Region
                ) | Out-Null

                Write-Host "Integracion SQS reactivada"

            } else {

                Write-Host "Integracion SQS existente: $($mapping.State)"
            }
        }
    }

    Invoke-Aws -Arguments @(
        "lambda", "get-function-configuration",
        "--function-name", $nombre,
        "--region", $Region,
        "--query",
        "{Nombre:FunctionName,Estado:State,Runtime:Runtime,Memoria:MemorySize}",
        "--output", "json"
    )

    Invoke-Aws -Arguments @(
        "lambda", "list-event-source-mappings",
        "--function-name", $nombre,
        "--event-source-arn", $queueArn,
        "--region", $Region,
        "--query",
        "EventSourceMappings[].{Estado:State,Lote:BatchSize,Respuestas:FunctionResponseTypes}",
        "--output", "json"
    )

    Write-Host "Aprovisionamiento Lambda finalizado" `
        -ForegroundColor Green

}
finally {

    Remove-Item $zip -ErrorAction SilentlyContinue

}
