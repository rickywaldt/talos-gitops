#!/usr/bin/env bash
# Make Argo CD the only owner of the objects that Talos created at bootstrap.
#
# Talos and Argo CD both use server-side apply, so both are registered as owner of every
# field. Kubernetes only removes a field when its last owner drops it. Without this step,
# something removed from Git stays in the cluster while Argo CD reports "Synced".
#
# Run it after Argo CD has synced the same manifest that Talos applied. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG=${KUBECONFIG:-$PWD/_out/kubeconfig}

# One line per object: type, name, namespace, and the position of Talos in its owner list.
owned_by_talos() {
  kubectl get -f rendered/cilium -o json --show-managed-fields | jq -r '
    .items[]
    | . as $object
    | .metadata.managedFields | to_entries[]
    | select(.value.manager == "talos" and .value.operation == "Apply")
    | [ $object.kind + ($object.apiVersion | split("/") | if length == 2 then "." + .[1] + "." + .[0] else "" end),
        $object.metadata.name, ($object.metadata.namespace // "-"), .key ]
    | @tsv'
}

# Collected first, so that a failing kubectl stops the script.
objects=$(owned_by_talos)
if [[ -z $objects ]]; then
  echo "Talos owns nothing here"
  exit 0
fi

count=0
while IFS=$'\t' read -r type name namespace index; do
  # "test" makes the patch fail if the list changed in the meantime, instead of removing
  # the wrong owner.
  scope=()
  [[ $namespace == - ]] || scope=(--namespace "$namespace")
  kubectl patch "$type" "$name" "${scope[@]}" \
    --type=json --patch "[
      {\"op\": \"test\", \"path\": \"/metadata/managedFields/${index}/manager\", \"value\": \"talos\"},
      {\"op\": \"remove\", \"path\": \"/metadata/managedFields/${index}\"}
    ]" >/dev/null
  count=$((count + 1))
done <<<"$objects"
echo "Released ${count} objects"
