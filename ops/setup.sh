#!/usr/bin/env bash
# Runs on ops-01, started by the init task of the playground: tools first, then the cluster.
# Safe to run again. Everything it prints also ends up in ~/setup.log.
set -euo pipefail
umask 077
exec > >(tee -a "$HOME/setup.log") 2>&1
cd "$(dirname "$0")/.."
trap 'echo "FAILED at line $LINENO after ${SECONDS}s"' ERR

step() { printf '\n== %s (%ss)\n' "$1" "$SECONDS"; }

step "Install Ansible"
if ! command -v ansible-playbook >/dev/null; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ansible-core >/dev/null
fi

step "Configure ops-01"
ansible-playbook ansible/ops.yml

step "Wait for the nodes to boot"
for ip in 172.16.0.11 172.16.0.12 172.16.0.13; do
  until timeout 2 bash -c "</dev/tcp/${ip}/50000" 2>/dev/null; do sleep 2; done
done

step "Build the cluster"
# Plan to a file, because the plan output would print the whole Cilium manifest three times.
# The plan file contains secrets, so it goes to _out/ and is removed straight away.
mkdir -p _out
plan=$PWD/_out/tfplan
trap 'rm -f "$plan"' EXIT
terraform -chdir=terraform/cluster init -input=false -no-color -lockfile=readonly
terraform -chdir=terraform/cluster plan -input=false -no-color -out="$plan" >/dev/null
terraform -chdir=terraform/cluster apply -input=false -no-color "$plan"

export KUBECONFIG=$PWD/_out/kubeconfig TALOSCONFIG=$PWD/_out/talosconfig
step "Wait until the cluster is healthy"
until kubectl wait node --all --for=condition=Ready --timeout=10s >/dev/null 2>&1 &&
  [[ $(kubectl get nodes --no-headers | wc -l) -eq 3 ]]; do
  ((SECONDS < 1500)) || { echo "Nodes are not Ready in time" >&2; kubectl get nodes,pods -A; exit 1; }
  sleep 3
done
kubectl -n kube-system rollout status ds/cilium deploy/coredns --timeout=5m

step "Done"
kubectl get nodes -o wide
