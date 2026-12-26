#!/usr/bin/env bash
# Create the VMs and the playground, start it, and wait until ops-01 has built the cluster.
# Called by terraform/playground. IDs go to .playground/, so down.sh can remove exactly these.
set -euo pipefail
cd "$(dirname "$0")"
work=../.playground
: "${NAME:?}" "${REPO_URL:?}" "${GIT_REF:?}"

labctl vm list -q >/dev/null || {
  echo "labctl is missing or not logged in; run: labctl auth login" >&2
  exit 1
}

# A failed run is kept for debugging. Clean it up before trying again.
if [[ -d $work ]]; then ./down.sh; fi
mkdir -p "$work"

cp manifest.yaml.tmpl "$work/manifest.yaml"
fill() { # fill <placeholder> <value>
  local value=${2//&/\\&}
  sed "s|@@$1@@|${value}|g" "$work/manifest.yaml" >"$work/manifest.tmp"
  mv "$work/manifest.tmp" "$work/manifest.yaml"
}
fill NAME "$NAME"
fill REPO_URL "$REPO_URL"
fill GIT_REF "$GIT_REF"

for node in 01 02 03; do
  echo "Creating VM node-${node}"
  id=$(labctl vm create talos-1.14 \
    --title "${NAME} node-${node}" \
    --playground-name "${NAME}-node-${node}" \
    --cpu-count 3 --ram-size 4608MiB --disk-size 20GiB -q)
  echo "$id" >>"$work/vms"
  fill "VM_NODE_${node}" "$id"
done

labctl playground create "$NAME" --base flexbox -f "$work/manifest.yaml" -q >"$work/name"
# By default labctl waits until every machine accepts SSH. Talos never does, so that
# would time out after ten minutes. The init task tells us when the cluster is ready.
play=$(labctl playground start "$(cat "$work/name")" --skip-wait-ready --skip-wait-init -q)
echo "Started run ${play}; ops-01 is now building the cluster"
labctl playground tasks "$play" --wait --fail-fast --timeout 35m || {
  echo "The build on ops-01 failed. Look at ~/setup.log on that machine:" >&2
  echo "  labctl ssh ${play} --machine ops-01" >&2
  exit 1
}
echo "Cluster is ready. Connect with: labctl ssh ${play} --machine ops-01"
