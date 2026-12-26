#!/usr/bin/env bash
# Render every Helm chart in platform/ to plain YAML in rendered/.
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

if grep -rlE '^kind: Secret$' rendered/; then
  echo "The files above contain a Secret and must not be committed" >&2
  exit 1
fi
