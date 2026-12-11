#!/bin/bash
# Run on EVERY node (master and workers): sudo ./k8s-node-setup.sh

set -e

if [[ $EUID -ne 0 ]]; then
  echo "Run as root: sudo ./k8s-node-setup.sh"
  exit 1
fi

echo "=== [1/3] Install Docker ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installDocker.sh -P /tmp
chmod 755 /tmp/installDocker.sh
bash /tmp/installDocker.sh
systemctl enable docker.service
systemctl restart docker.service

echo "=== [2/3] Install CRI-Dockerd ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installCRIDockerd.sh -P /tmp
chmod 755 /tmp/installCRIDockerd.sh
bash /tmp/installCRIDockerd.sh
systemctl enable cri-docker.service
systemctl restart cri-docker.service

echo "=== [3/3] Install kubeadm, kubelet, kubectl ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installK8S.sh -P /tmp
chmod 755 /tmp/installK8S.sh
bash /tmp/installK8S.sh

echo ""
echo "Setup complete. Versions:"
docker --version
kubeadm version -o short
kubelet --version
kubectl version --client
