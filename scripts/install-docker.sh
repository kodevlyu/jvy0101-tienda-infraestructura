#!/bin/bash
set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y docker.io curl ca-certificates unzip

systemctl enable --now docker
usermod -aG docker ubuntu

docker --version

echo "Docker instalado correctamente"
