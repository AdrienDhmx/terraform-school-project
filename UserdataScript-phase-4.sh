#!/bin/bash -xe
# Phase 4 : the web server runs the app image pulled from Amazon ECR.
apt update -y
apt install -y docker.io amazon-ecr-credential-helper
systemctl enable --now docker

# Docker authenticates to ECR with the instance role (LabInstanceProfile)
mkdir -p /root/.docker
echo '{ "credsStore": "ecr-login" }' > /root/.docker/config.json

docker pull ${image}

docker run -d --name webapp --restart always \
  -p 80:3000 \
  -e AWS_REGION=us-east-1 \
  ${image}
