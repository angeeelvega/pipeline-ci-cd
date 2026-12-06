#!/bin/sh
# Actualiza el tablero y el monitoreo en la EC2.
# La clave no vive en el repo: EC2_KEY apunta al .pem o a la que inyecta Jenkins.
set -eu

KEY="${EC2_KEY:?Falta EC2_KEY}"
USER="${EC2_USER:-ec2-user}"
HOST="${EC2_HOST:-54.174.78.205}"

chmod 400 "$KEY"
ssh -i "$KEY" -o StrictHostKeyChecking=accept-new "$USER@$HOST" 'set -eu
  cd /home/ec2-user/pipeline-ci-cd
  git pull --ff-only
  sudo docker compose up -d --build
  if [ -f /home/ec2-user/monitoring/docker-compose.yml ]; then
    sudo docker compose -p monitoring -f /home/ec2-user/monitoring/docker-compose.yml down
  fi
  sudo docker compose -p monitoring -f monitoring/docker-compose.yml up -d
'
