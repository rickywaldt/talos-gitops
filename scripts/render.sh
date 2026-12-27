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

# In the same folder as Cilium on purpose: docs/adr/0006-gateway-api-with-cilium.md
kubectl kustomize platform/gateway-api >rendered/cilium/gateway-api.yaml

mkdir -p rendered/cert-manager
{
  cat platform/cert-manager/namespace.yaml
  helm template cert-manager oci://quay.io/jetstack/charts/cert-manager \
    --version "$(version cert_manager)" \
    --kube-version "$(version kubernetes)" \
    --namespace cert-manager \
    --values platform/cert-manager/values.yaml
} >rendered/cert-manager/cert-manager.yaml

mkdir -p rendered/external-secrets
{
  cat platform/external-secrets/namespace.yaml
  helm template external-secrets oci://ghcr.io/external-secrets/charts/external-secrets \
    --version "$(version external_secrets)" \
    --kube-version "$(version kubernetes)" \
    --namespace external-secrets \
    --values platform/external-secrets/values.yaml
} >rendered/external-secrets/external-secrets.yaml

mkdir -p rendered/kyverno
{
  cat platform/kyverno/namespace.yaml
  # The hooks are for upgrades and removal with Helm itself. Argo CD does both here.
  helm template kyverno oci://ghcr.io/kyverno/charts/kyverno \
    --version "$(version kyverno_chart)" \
    --kube-version "$(version kubernetes)" \
    --namespace kyverno \
    --no-hooks --skip-tests \
    --values platform/kyverno/values.yaml
} >rendered/kyverno/kyverno.yaml

mkdir -p rendered/argocd
kubectl kustomize platform/argocd >rendered/argocd/argocd.yaml

# Some charts ship empty Secrets that the software fills in itself. A Secret with content is refused.
for file in rendered/*/*.yaml; do
  if awk 'BEGIN { RS = "\n---\n" }
    /(^|\n)kind: Secret(\n|$)/ && /\n(data|stringData):/ { found = 1 }
    END { exit !found }' "$file"; then
    echo "${file} contains a Secret with content and must not be committed" >&2
    exit 1
  fi
done
