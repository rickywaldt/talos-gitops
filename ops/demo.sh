#!/usr/bin/env bash
# A one-minute tour of the platform, for the recording in the README. Changes nothing that
# does not repair itself.
set -uo pipefail
cd "$(dirname "$0")/.." || exit
export KUBECONFIG=${KUBECONFIG:-$PWD/_out/kubeconfig}

say() {
  printf '\n\e[1;36m# %s\e[0m\n' "$1"
  sleep 1.5
}
run() {
  printf '\e[1;32m$\e[0m %s\n' "$1"
  sleep 1
  bash -c "$1" 2>&1 | grep -v '^Warning:'
  sleep 2.5
}

say "Three Talos nodes, built with one terraform apply"
run "kubectl get nodes"

say "Everything on it comes from Git, through Argo CD"
run "kubectl -n argocd get applications"

say "Somebody deletes the website by hand..."
run "kubectl -n demo delete deployment frontend"
say "...and Argo CD puts it back"
run "kubectl -n demo wait deployment/frontend --for=create --timeout=60s && kubectl -n demo rollout status deployment/frontend | tail -1"

say "The rules of the platform apply to everybody, also to administrators"
run "kubectl create namespace test"

say "Does it all work?"
run "./ops/smoke-test.sh"
