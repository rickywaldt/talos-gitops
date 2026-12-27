#!/usr/bin/env bash
# Apply the policies to everything Argo CD will deploy, before it reaches the cluster.
# Otherwise Argo CD could end up refusing its own update.
set -euo pipefail
cd "$(dirname "$0")/.."

# Only the kinds that the policies look at: the CLI stops at kinds it does not know. Cilium
# runs in kube-system, which the policies exclude.
resources=$(mktemp --suffix=.yaml)
trap 'rm -f "$resources"' EXIT
for file in rendered/*/*.yaml platform/gateway/*.yaml apps/*/*.yaml; do
  [[ $file != rendered/cilium/* ]] || continue
  awk 'BEGIN { RS = "\n---\n" }
    /(^|\n)kind: (Namespace|Pod|Deployment|StatefulSet|DaemonSet|Job|CronJob)(\n|$)/ {
      printf "---\n%s\n", $0
    }' "$file" >>"$resources"
done
echo "Checking $(grep -c '^kind: ' "$resources") resources"
kyverno apply policies/*-*.yaml --resource "$resources"
