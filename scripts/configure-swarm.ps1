param(
    [string]$Region = "us-east-1",
    [string]$KeyPath = "$HOME\.ssh\labsuser.pem"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $KeyPath)) {
    throw "Llave SSH no encontrada"
}

function Get-Node {
    param([string]$Name)

    $json = aws ec2 describe-instances `
        --region $Region `
        --filters "Name=tag:Name,Values=$Name" "Name=tag:Project,Values=JVY0101" "Name=instance-state-name,Values=running" `
        --query "Reservations[].Instances[].{Public:PublicIpAddress,Private:PrivateIpAddress}" `
        --output json

    if ($LASTEXITCODE -ne 0) {
        throw "Error consultando nodo $Name"
    }

    $nodes = @($json | ConvertFrom-Json)

    if ($nodes.Count -ne 1 -or -not $nodes[0].Public) {
        throw "No se encontro un nodo unico para $Name"
    }

    return $nodes[0]
}

function Invoke-Remote {
    param(
        [string]$Address,
        [string]$Command
    )

    $result = ssh -i $KeyPath "ubuntu@$Address" $Command

    if ($LASTEXITCODE -ne 0) {
        throw "Error ejecutando comando remoto"
    }

    return $result
}

$manager = Get-Node "tienda-manager"
$worker = Get-Node "tienda-worker"

Write-Host "Comprobando Docker en ambos nodos"

Invoke-Remote $manager.Public "sudo docker --version"
Invoke-Remote $worker.Public "sudo docker --version"

$managerState = (
    Invoke-Remote $manager.Public "sudo docker info --format '{{.Swarm.LocalNodeState}}'"
).Trim()

if ($managerState -eq "inactive") {

    Write-Host "Inicializando Manager"

    Invoke-Remote $manager.Public "sudo docker swarm init --advertise-addr $($manager.Private)" | Out-Null

} elseif ($managerState -eq "active") {

    Write-Host "Swarm ya inicializado"

} else {
    throw "Estado inesperado del Manager"
}

$control = (
    Invoke-Remote $manager.Public "sudo docker info --format '{{.Swarm.ControlAvailable}}'"
).Trim()

if ($control -ne "true") {
    throw "El nodo seleccionado no es Manager"
}

$workerState = (
    Invoke-Remote $worker.Public "sudo docker info --format '{{.Swarm.LocalNodeState}}'"
).Trim()

if ($workerState -eq "inactive") {

    Write-Host "Incorporando Worker"

    $token = (
        Invoke-Remote $manager.Public "sudo docker swarm join-token -q worker"
    ).Trim()

    try {
        Invoke-Remote $worker.Public "sudo docker swarm join --token $token $($manager.Private):2377"
    } finally {
        Remove-Variable token -ErrorAction SilentlyContinue
    }

} elseif ($workerState -eq "active") {

    Write-Host "Worker ya incorporado a un Swarm"

} else {
    throw "Estado inesperado del Worker"
}

$workerId = (
    Invoke-Remote $worker.Public "sudo docker info --format '{{.Swarm.NodeID}}'"
).Trim()

Invoke-Remote $manager.Public "sudo docker node inspect $workerId --format '{{.Status.State}}'" | Out-Null

Write-Host "Worker verificado en el cluster"
Write-Host "Estado final de Docker Swarm"

Invoke-Remote $manager.Public "sudo docker node ls"
