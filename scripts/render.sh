#!/usr/bin/env bash
# Render the Helm charts and Kustomizations in platform/ to plain YAML in rendered/.
# The output has to be free of secrets and identical on every run: docs/adr/0003.
set -euo pipefail
cd "$(dirname "$0")/.."
version() { sed -n "s/^$1: *\([^ ]*\).*/\1/p" versions.yaml; }

chart() { # chart <folder> <chart> <key in versions.yaml> <namespace> [helm arguments...]
  local name=$1 chart=$2 key=$3 namespace=$4
  shift 4
  mkdir -p "rendered/${name}"
  {
    if [[ -f platform/${name}/namespace.yaml ]]; then cat "platform/${name}/namespace.yaml"; fi
    helm template "$name" "$chart" \
      --version "$(version "$key")" \
      --kube-version "$(version kubernetes)" \
      --namespace "$namespace" \
      --values "platform/${name}/values.yaml" "$@"
  } >"rendered/${name}/${name}.yaml"
}

chart cilium cilium cilium kube-system --repo https://helm.cilium.io
chart cert-manager oci://quay.io/jetstack/charts/cert-manager cert_manager cert-manager
chart external-secrets oci://ghcr.io/external-secrets/charts/external-secrets \
  external_secrets external-secrets
# The hooks are for upgrades and removal with Helm itself. Argo CD does both here.
chart kyverno oci://ghcr.io/kyverno/charts/kyverno kyverno_chart kyverno --no-hooks --skip-tests
chart kube-prometheus-stack oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack \
  kube_prometheus_stack monitoring --include-crds --no-hooks --skip-tests
chart loki oci://ghcr.io/grafana-community/helm-charts/loki loki monitoring --no-hooks --skip-tests
chart alloy alloy alloy kube-system --repo https://grafana.github.io/helm-charts

# In the same folder as Cilium on purpose: docs/adr/0006-gateway-api-with-cilium.md
kubectl kustomize platform/gateway-api >rendered/cilium/gateway-api.yaml
for name in argocd storage; do
  mkdir -p "rendered/${name}"
  kubectl kustomize "platform/${name}" >"rendered/${name}/${name}.yaml"
done

# Some charts ship empty Secrets that the software fills in itself. A Secret with content
# is refused.
for file in rendered/*/*.yaml; do
  if awk 'BEGIN { RS = "\n---\n" }
    /(^|\n)kind: Secret(\n|$)/ && /\n(data|stringData):/ { found = 1 }
    END { exit !found }' "$file"; then
    echo "${file} contains a Secret with content and must not be committed" >&2
    exit 1
  fi
done
