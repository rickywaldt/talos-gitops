#!/usr/bin/env bash
# Render the Helm charts and Kustomizations in platform/ to plain YAML in rendered/.
# The output has to be free of secrets and identical on every run: docs/adr/0003.
set -euo pipefail
cd "$(dirname "$0")/.."
version() { sed -n "s/^$1: *//p" versions.yaml; }

mkdir -p rendered/cilium
helm template cilium cilium \
  --repo https://helm.cilium.io \
  --version "$(version cilium)" \
  --kube-version "$(version kubernetes)" \
  --namespace kube-system \
  --values platform/cilium/values.yaml >rendered/cilium/cilium.yaml

mkdir -p rendered/argocd
kubectl kustomize platform/argocd >rendered/argocd/argocd.yaml

# Argo CD ships two empty Secrets that it fills in itself. A Secret with content is refused.
for file in rendered/*/*.yaml; do
  if awk 'BEGIN { RS = "\n---\n" }
    /(^|\n)kind: Secret(\n|$)/ && /\n(data|stringData):/ { found = 1 }
    END { exit !found }' "$file"; then
    echo "${file} contains a Secret with content and must not be committed" >&2
    exit 1
  fi
done
