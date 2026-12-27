#!/usr/bin/env bash
# Runs on ops-01, started by the init task of the playground: tools first, then the cluster.
# Safe to run again. Everything it prints also ends up in ~/setup.log.
set -euo pipefail
umask 077
# The repository is often cloned on the machine that runs "terraform apply" too. From there,
# the nodes are out of reach, and this script would wait for them forever.
if [[ $(uname -n) != ops-01 ]]; then
  echo "Run this on ops-01, not on $(uname -n). Nothing was changed." >&2
  echo "Open the ops-01 tab of the playground, then: cd ~/talos-gitops && ./ops/setup.sh" >&2
  exit 1
fi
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
if [[ -s _out/kubeconfig ]]; then ./ops/upgrade-nodes.sh; fi
terraform -chdir=terraform/cluster plan -input=false -no-color -out="$plan" >/dev/null
terraform -chdir=terraform/cluster apply -input=false -no-color "$plan"

export KUBECONFIG=$PWD/_out/kubeconfig TALOSCONFIG=$PWD/_out/talosconfig
# A copy for people: kubens changes the file, and Terraform would want to undo that.
install -D -m 0600 "$KUBECONFIG" "$HOME/.kube/config"
step "Wait until the cluster is healthy"
until kubectl wait node --all --for=condition=Ready --timeout=10s >/dev/null 2>&1 &&
  [[ $(kubectl get nodes --no-headers | wc -l) -eq 3 ]]; do
  ((SECONDS < 1500)) || { echo "Nodes are not Ready in time" >&2; kubectl get nodes,pods -A; exit 1; }
  sleep 3
done
kubectl -n kube-system rollout status ds/cilium deploy/coredns --timeout=5m

step "Install Argo CD"
# Same field manager as Argo CD itself, so that it fully owns these objects afterwards.
kubectl apply --server-side --force-conflicts --field-manager=argocd-controller \
  -f rendered/argocd/argocd.yaml >/dev/null
kubectl -n argocd rollout status --timeout=5m \
  deploy/argocd-redis deploy/argocd-repo-server deploy/argocd-server sts/argocd-application-controller

step "Hand the cluster over to Argo CD"
repo_url=$(git remote get-url origin)
git_ref=$(git symbolic-ref --short HEAD 2>/dev/null || git describe --tags --exact-match)
sed -e "s|@@REPO_URL@@|${repo_url}|g" -e "s|@@GIT_REF@@|${git_ref}|g" ops/root-app.yaml.tmpl |
  kubectl apply --server-side -f -
kubectl -n argocd wait application root --timeout=5m --for=jsonpath='{.status.sync.status}'=Synced
for condition in sync.status=Synced health.status=Healthy; do
  kubectl -n argocd wait application --all --timeout=10m \
    --for="jsonpath={.status.${condition%=*}}=${condition#*=}"
done

./ops/release-talos-ownership.sh

step "Make the first backup"
sudo systemctl start etcd-backup.service

step "Trust the CA of this cluster and test the platform"
# Only the certificate, never the private key.
kubectl -n cert-manager get secret internal-ca -o jsonpath='{.data.ca\.crt}' | base64 -d |
  sudo tee /usr/local/share/ca-certificates/talos-gitops.crt >/dev/null
sudo chmod 0644 /usr/local/share/ca-certificates/talos-gitops.crt
sudo update-ca-certificates >/dev/null 2>&1
./ops/smoke-test.sh

step "Done"
kubectl get nodes
kubectl -n argocd get applications
