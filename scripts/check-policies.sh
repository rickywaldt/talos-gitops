#!/usr/bin/env bash
# Apply the policies to everything Argo CD will deploy, before it reaches the cluster.
# Otherwise Argo CD could end up refusing its own update.
set -euo pipefail
cd "$(dirname "$0")/.."

# kube-system is excluded in the policies themselves, but the CLI does not know the labels
# of a namespace that it only sees by name.
files=()
for file in rendered/*/*.yaml platform/{gateway,pki}/*.yaml apps/*/*.yaml; do
  [[ $file == rendered/cilium/* ]] || files+=(--resource "$file")
done
kyverno apply policies/*-*.yaml "${files[@]}"
