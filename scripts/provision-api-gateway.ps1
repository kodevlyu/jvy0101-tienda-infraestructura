param(
    [string]$Region = "us-east-1"
)

$ErrorActionPreference = "Stop"
$env:AWS_PAGER = ""

function Invoke-Aws {
    param([string[]]$Arguments)

    $result = & aws @Arguments

    if ($LASTEXITCODE -ne 0) {
        throw "Error ejecutando AWS CLI: $($Arguments[0]) $($Arguments[1])"
    }

    return $result
}

$root = Split-Path $PSScriptRoot -Parent
$nombreProxy = "tienda-api-proxy"
$nombreApi = "tienda-api-gateway"

# Identificar infraestructura EC2

$manager = Invoke-Aws -Arguments @(
    "ec2", "describe-instances",
    "--filters",
    "Name=tag:Name,Values=tienda-manager",
    "Name=instance-state-name,Values=running",
    "--region", $Region,
    "--query", "Reservations[].Instances[]",
    "--output", "json"
) | ConvertFrom-Json

if (@($manager).Count -ne 1) {
    throw "Debe existir exactamente un nodo manager activo"
}

$managerIP = $manager.PrivateIpAddress
$vpcId = $manager.VpcId
$subnetA = $manager.SubnetId

$subnets = Invoke-Aws -Arguments @(
    "ec2", "describe-subnets",
    "--filters", "Name=vpc-id,Values=$vpcId",
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$subnetB = (
    $subnets.Subnets |
    Where-Object {
        $_.AvailabilityZone -ne $manager.Placement.AvailabilityZone
    } |
    Select-Object -First 1
).SubnetId

if (-not $subnetB) {
    throw "No existe una segunda subred disponible"
}

# Security Groups

$grupos = Invoke-Aws -Arguments @(
    "ec2", "describe-security-groups",
    "--filters", "Name=vpc-id,Values=$vpcId",
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$swarm = $grupos.SecurityGroups |
    Where-Object { $_.GroupName -eq "tienda-swarm-sg" }

if (-not $swarm) {
    throw "Security Group de Swarm no encontrado"
}

$proxy = $grupos.SecurityGroups |
    Where-Object { $_.GroupName -eq "tienda-api-proxy-sg" }

if ($proxy) {
    $proxySg = $proxy.GroupId
    Write-Host "Security Group Proxy existente"
} else {
    $proxySg = Invoke-Aws -Arguments @(
        "ec2", "create-security-group",
        "--group-name", "tienda-api-proxy-sg",
        "--description", "Acceso privado Lambda Proxy JVY0101",
        "--vpc-id", $vpcId,
        "--region", $Region,
        "--query", "GroupId",
        "--output", "text"
    )
}

$regla = $swarm.IpPermissions |
    Where-Object {
        $_.IpProtocol -eq "tcp" -and
        $_.FromPort -eq 8083 -and
        $_.ToPort -eq 8086 -and
        $_.UserIdGroupPairs.GroupId -contains $proxySg
    }

if (-not $regla) {
    Invoke-Aws -Arguments @(
        "ec2", "authorize-security-group-ingress",
        "--group-id", $swarm.GroupId,
        "--protocol", "tcp",
        "--port", "8083-8086",
        "--source-group", $proxySg,
        "--region", $Region
    ) | Out-Null
}

# Lambda Proxy

$rol = Invoke-Aws -Arguments @(
    "iam", "get-role",
    "--role-name", "LabRole",
    "--query", "Role.Arn",
    "--output", "text"
)

$funciones = Invoke-Aws -Arguments @(
    "lambda", "list-functions",
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$lambda = $funciones.Functions |
    Where-Object { $_.FunctionName -eq $nombreProxy }

if (-not $lambda) {

    $zip = Join-Path $env:TEMP (
        "proxy-" + [guid]::NewGuid() + ".zip"
    )

    try {
        Compress-Archive `
            -Path "$root\lambda\api-proxy\lambda_function.py" `
            -DestinationPath $zip -Force

        Invoke-Aws -Arguments @(
            "lambda", "create-function",
            "--function-name", $nombreProxy,
            "--runtime", "python3.12",
            "--role", $rol,
            "--handler", "lambda_function.lambda_handler",
            "--zip-file", "fileb://$zip",
            "--timeout", "15",
            "--memory-size", "128",
            "--vpc-config",
            "SubnetIds=$subnetA,$subnetB,SecurityGroupIds=$proxySg",
            "--environment",
            "Variables={BACKEND_HOST=$managerIP}",
            "--region", $Region
        ) | Out-Null

    } finally {
        Remove-Item $zip -ErrorAction SilentlyContinue
    }

} else {
    Write-Host "Lambda Proxy existente"
}

Invoke-Aws -Arguments @(
    "lambda", "wait", "function-active-v2",
    "--function-name", $nombreProxy,
    "--region", $Region
) | Out-Null

$config = Invoke-Aws -Arguments @(
    "lambda", "get-function-configuration",
    "--function-name", $nombreProxy,
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

if ($config.Environment.Variables.BACKEND_HOST -ne $managerIP) {
    throw "La IP privada configurada en Lambda no coincide con el manager"
}

$proxyArn = $config.FunctionArn

# API Gateway

$apis = Invoke-Aws -Arguments @(
    "apigatewayv2", "get-apis",
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$api = $apis.Items |
    Where-Object { $_.Name -eq $nombreApi }

if (@($api | Where-Object { $_ }).Count -gt 1) {
    throw "Existen varias APIs con el mismo nombre"
}

if ($api) {
    $apiId = $api.ApiId
    Write-Host "API Gateway existente"
} else {
    $apiId = Invoke-Aws -Arguments @(
        "apigatewayv2", "create-api",
        "--name", $nombreApi,
        "--protocol-type", "HTTP",
        "--region", $Region,
        "--query", "ApiId",
        "--output", "text"
    )
}

# Integracion

$integraciones = Invoke-Aws -Arguments @(
    "apigatewayv2", "get-integrations",
    "--api-id", $apiId,
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$integracion = $integraciones.Items |
    Where-Object {
        $_.IntegrationUri -eq $proxyArn -and
        $_.IntegrationType -eq "AWS_PROXY" -and
        $_.PayloadFormatVersion -eq "2.0"
    } |
    Select-Object -First 1

if ($integracion) {
    $integrationId = $integracion.IntegrationId
    Write-Host "Integracion Lambda existente"
} else {
    $integrationId = Invoke-Aws -Arguments @(
        "apigatewayv2", "create-integration",
        "--api-id", $apiId,
        "--integration-type", "AWS_PROXY",
        "--integration-uri", $proxyArn,
        "--integration-method", "POST",
        "--payload-format-version", "2.0",
        "--timeout-in-millis", "20000",
        "--region", $Region,
        "--query", "IntegrationId",
        "--output", "text"
    )
}

# Ruta protegida

$rutas = Invoke-Aws -Arguments @(
    "apigatewayv2", "get-routes",
    "--api-id", $apiId,
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$ruta = $rutas.Items |
    Where-Object { $_.RouteKey -eq "ANY /api/{proxy+}" }

if (-not $ruta) {

    Invoke-Aws -Arguments @(
        "apigatewayv2", "create-route",
        "--api-id", $apiId,
        "--route-key", "ANY /api/{proxy+}",
        "--target", "integrations/$integrationId",
        "--authorization-type", "AWS_IAM",
        "--region", $Region
    ) | Out-Null

} elseif (
    $ruta.AuthorizationType -ne "AWS_IAM" -or
    $ruta.Target -ne "integrations/$integrationId"
) {
    throw "La ruta existente tiene una configuracion diferente"
} else {
    Write-Host "Ruta protegida IAM existente"
}

# Permiso de invocacion

$accountId = Invoke-Aws -Arguments @(
    "sts", "get-caller-identity",
    "--query", "Account",
    "--output", "text"
)

$sourceArn = "arn:aws:execute-api:${Region}:${accountId}:${apiId}/*/*/api/*"

$policy = & aws lambda get-policy `
    --function-name $nombreProxy `
    --region $Region `
    --query Policy `
    --output text 2>&1

$policyExit = $LASTEXITCODE
$permiso = $null

if ($policyExit -eq 0) {
    $permiso = ($policy | ConvertFrom-Json).Statement |
        Where-Object {
            $_.Sid -eq "permitir-api-gateway-tienda"
        }
} elseif (($policy | Out-String) -notmatch "ResourceNotFoundException") {
    throw "No fue posible consultar la politica Lambda"
}

if (-not $permiso) {
    Invoke-Aws -Arguments @(
        "lambda", "add-permission",
        "--function-name", $nombreProxy,
        "--statement-id", "permitir-api-gateway-tienda",
        "--action", "lambda:InvokeFunction",
        "--principal", "apigateway.amazonaws.com",
        "--source-arn", $sourceArn,
        "--region", $Region
    ) | Out-Null
} else {
    Write-Host "Permiso de invocacion existente"
}

# Stage

$stages = Invoke-Aws -Arguments @(
    "apigatewayv2", "get-stages",
    "--api-id", $apiId,
    "--region", $Region,
    "--output", "json"
) | ConvertFrom-Json

$stage = $stages.Items |
    Where-Object { $_.StageName -eq '$default' }

if (-not $stage) {
    Invoke-Aws -Arguments @(
        "apigatewayv2", "create-stage",
        "--api-id", $apiId,
        "--stage-name", '$default',
        "--auto-deploy",
        "--region", $Region
    ) | Out-Null
}

Invoke-Aws -Arguments @(
    "apigatewayv2", "update-stage",
    "--api-id", $apiId,
    "--stage-name", '$default',
    "--auto-deploy",
    "--default-route-settings",
    "ThrottlingBurstLimit=20,ThrottlingRateLimit=10",
    "--region", $Region
) | Out-Null

# Resultado final

$apiUrl = Invoke-Aws -Arguments @(
    "apigatewayv2", "get-api",
    "--api-id", $apiId,
    "--region", $Region,
    "--query", "ApiEndpoint",
    "--output", "text"
)

Write-Host "Aprovisionamiento API Gateway finalizado" -ForegroundColor Green
Write-Host "Lambda Proxy: $nombreProxy"
Write-Host "API Gateway: $apiId"
Write-Host "Endpoint: $apiUrl"
Write-Host "Autorizacion: AWS_IAM"
