#!/bin/bash
set -Eeuo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get -o Acquire::Retries=5 update
apt-get -o Acquire::Retries=5 install -y fontconfig openjdk-21-jre-headless git openssh-server ca-certificates
install -d -m 0750 -o agentuser -g agentuser /home/agentuser/jenkins
systemctl enable --now ssh
java -version
git --version
echo AGENT_PREREQUISITES_READY
