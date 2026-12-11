#!/bin/bash
# Usage:
#   Master : sudo ./k8s-docker.sh master
#   Worker : sudo ./k8s-docker.sh worker "<kubeadm join command from master>"

set -e

ROLE="$1"
JOIN_CMD="$2"
CRI_SOCKET="unix:///var/run/cri-dockerd.sock"
POD_CIDR="192.168.0.0/16"     # Calico default
CALICO_URL="https://raw.githubusercontent.com/projectcalico/calico/v3.24.1/manifests/calico.yaml"

if [[ $EUID -ne 0 ]]; then
  echo "Run as root: sudo ./k8s-docker.sh master|worker"
  exit 1
fi

if [[ "$ROLE" != "master" && "$ROLE" != "worker" ]]; then
  echo "Usage: sudo ./k8s-docker.sh master"
  echo "       sudo ./k8s-docker.sh worker \"<join command>\""
  exit 1
fi

if [[ "$ROLE" == "worker" && -z "$JOIN_CMD" ]]; then
  echo "ERROR: Provide the join command, e.g."
  echo "sudo ./k8s-docker.sh worker \"kubeadm join 10.0.0.5:6443 --token xxx --discovery-token-ca-cert-hash sha256:xxx\""
  exit 1
fi

echo "=== [1/6] Install Docker ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installDocker.sh -P /tmp
chmod 755 /tmp/installDocker.sh
bash /tmp/installDocker.sh
systemctl enable docker.service
systemctl restart docker.service

echo "=== [2/6] Install CRI-Dockerd ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installCRIDockerd.sh -P /tmp
chmod 755 /tmp/installCRIDockerd.sh
bash /tmp/installCRIDockerd.sh
systemctl enable cri-docker.service
systemctl restart cri-docker.service

echo "=== [3/6] Install Kubernetes (kubeadm, kubelet, kubectl) ==="
wget -q https://raw.githubusercontent.com/lerndevops/labs/master/scripts/installK8S.sh -P /tmp
chmod 755 /tmp/installK8S.sh
bash /tmp/installK8S.sh

if [[ "$ROLE" == "master" ]]; then
  echo "=== [4/6] Initialize Kubernetes master ==="
  kubeadm init \
    --cri-socket "$CRI_SOCKET" \
    --pod-network-cidr="$POD_CIDR" \
    --ignore-preflight-errors=all

  echo "=== [5/6] Configure kubectl ==="
  REAL_USER="${SUDO_USER:-root}"
  REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
  mkdir -p "$REAL_HOME/.kube"
  cp -f /etc/kubernetes/admin.conf "$REAL_HOME/.kube/config"
  chown -R "$REAL_USER":"$REAL_USER" "$REAL_HOME/.kube"

  echo "=== [6/6] Install Calico network plugin ==="
  export KUBECONFIG=/etc/kubernetes/admin.conf
  kubectl apply -f "$CALICO_URL"

  echo ""
  echo "=============================================="
  echo " Master ready. Run this on each worker node:"
  echo "=============================================="
  echo "sudo ./k8s-docker.sh worker \"$(kubeadm token create --print-join-command) --cri-socket $CRI_SOCKET\""
  echo ""
  kubectl get nodes
else
  echo "=== [4/6] Join cluster ==="
  eval "$JOIN_CMD --cri-socket $CRI_SOCKET --ignore-preflight-errors=all"
  echo "=== [5/6] Worker joined ==="
  echo "=== [6/6] Verify on master: kubectl get nodes ==="
fi
