#!/usr/bin/env bash
# Apply the policies to everything Argo CD will deploy, before it reaches the cluster.
# Otherwise Argo CD could end up refusing its own update.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The CLI applies a ValidatingAdmissionPolicy to every kind it is given, unlike the API
# server. So hand it only the kinds that a policy is about. It does not know the labels of
# kube-system either, which the policies exclude.
check() { # check <kinds, separated by |> <policy>...
  local kinds=$1 file
  shift
  : >"$work/resources.yaml"
  for file in rendered/*/*.yaml platform/gateway/*.yaml apps/*/*.yaml; do
    awk -v kinds="(^|\n)kind: (${kinds})(\n|\$)" 'BEGIN { RS = "\n---\n" }
      $0 ~ kinds && $0 !~ /\n  namespace: "?kube-system"?(\n|$)/ { printf "---\n%s\n", $0 }' "$file" >>"$work/resources.yaml"
  done
  echo "== ${*##*/}: $(grep -c '^kind: ' "$work/resources.yaml") resources"
  kyverno apply "$@" --resource "$work/resources.yaml"
}

check "Pod|Deployment|StatefulSet|DaemonSet|Job|CronJob" \
  policies/{no-privileged-pods,approved-images,resources-required}.yaml
check Namespace policies/{inventory-labels,default-deny-network}.yaml
