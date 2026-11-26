param(
    [switch]$Deploy,
    [string]$Region = "us-east-1",
    [string]$SubnetId = "",
    [string]$InstanceType = "t3.medium",
    [string]$KeyName = "vockey",
    [int]$DiskSize = 20
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$sgId = (Get-Content "$root\docs\security-group-id.txt" -Raw).Trim()
$userData = "$PSScriptRoot\install-docker.sh"

if ($sgId -notmatch "^sg-[a-f0-9]+$") {
    throw "Grupo de seguridad invalido"
}

if (-not (Test-Path $userData)) {
    throw "Script de Docker no encontrado"
}

$amiJson = aws ec2 describe-images `
    --region $Region `
    --owners 099720109477 `
    --filters "Name=name,Values=ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*" "Name=state,Values=available" `
    --query "sort_by(Images,&CreationDate)[-1].{Id:ImageId,Root:RootDeviceName}" `
    --output json

if ($LASTEXITCODE -ne 0) {
    throw "Error consultando AMI"
}

$ami = $amiJson | ConvertFrom-Json

if (-not $ami.Id -or -not $ami.Root) {
    throw "AMI no encontrada"
}

if (-not $SubnetId) {

    $vpcId = aws ec2 describe-security-groups `
        --region $Region `
        --group-ids $sgId `
        --query "SecurityGroups[0].VpcId" `
        --output text

    if ($LASTEXITCODE -ne 0) {
        throw "Error consultando VPC"
    }

    $SubnetId = aws ec2 describe-subnets `
        --region $Region `
        --filters "Name=vpc-id,Values=$vpcId" "Name=map-public-ip-on-launch,Values=true" `
        --query "sort_by(Subnets,&AvailabilityZone)[0].SubnetId" `
        --output text

    if ($LASTEXITCODE -ne 0 -or $SubnetId -notmatch "^subnet-") {
        throw "Subred publica no encontrada"
    }
}

$disk = "DeviceName=$($ami.Root),Ebs={VolumeSize=$DiskSize,VolumeType=gp3,DeleteOnTermination=true,Encrypted=true}"

$nodos = @("tienda-manager", "tienda-worker")

foreach ($nodo in $nodos) {

    Write-Host "Comprobando nodo: $nodo"

    $existente = aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Name,Values=$nodo" "Name=tag:Project,Values=JVY0101" "Name=instance-state-name,Values=pending,running,stopping,stopped" `
        --query "Reservations[].Instances[].InstanceId" `
        --output text

    if ($LASTEXITCODE -ne 0) {
        throw "Error consultando instancias"
    }

    if ($existente -and $existente -ne "None") {
        Write-Host "El nodo ya existe: $existente"
        continue
    }

    $argumentos = @(
        "ec2", "run-instances",
        "--region", $Region,
        "--image-id", $ami.Id,
        "--instance-type", $InstanceType,
        "--subnet-id", $SubnetId,
        "--security-group-ids", $sgId,
        "--key-name", $KeyName,
        "--iam-instance-profile", "Name=LabInstanceProfile",
        "--associate-public-ip-address",
        "--metadata-options", "HttpTokens=required,HttpEndpoint=enabled,HttpPutResponseHopLimit=2",
        "--credit-specification", "CpuCredits=standard",
        "--block-device-mappings", $disk,
        "--user-data", "file://$userData",
        "--count", "1",
        "--tag-specifications",
        "ResourceType=instance,Tags=[{Key=Name,Value=$nodo},{Key=Project,Value=JVY0101}]",
        "--query", "Instances[0].InstanceId",
        "--output", "text"
    )

    if ($Deploy) {
        aws @argumentos

        if ($LASTEXITCODE -ne 0) {
            throw "Error creando el nodo $nodo"
        }
    } else {
        $argumentos += "--dry-run"

        $preferencia = $ErrorActionPreference
        $ErrorActionPreference = "Continue"

        try {
            $resultado = aws @argumentos 2>&1
            $codigo = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $preferencia
        }

        if (($resultado | Out-String) -match "DryRunOperation") {
            Write-Host "Permisos de creacion verificados"
        } else {
            throw "Validacion fallida ($codigo): $resultado"
        }
    }
}
