#!/usr/bin/env bash
# Remove the playground and VMs that up.sh created, and nothing else.
set -euo pipefail
cd "$(dirname "$0")"
work=../.playground
timeout=${TIMEOUT:-900}

[[ -d $work ]] || { echo "No .playground directory: nothing to remove"; exit 0; }

# iximiuz saves the disks of a stopped run before it lets go of the VMs, so removals
# are refused for the first few minutes. "Already gone" is success.
retry() { # retry <description> <command...>
  local what=$1 out deadline=$((SECONDS + timeout))
  shift
  until out=$("$@" 2>&1); do
    if grep -qiE 'not found|404' <<<"$out"; then return 0; fi
    if ((SECONDS >= deadline)); then
      printf 'Could not remove %s:\n%s\n' "$what" "$out" >&2
      return 1
    fi
    sleep 10
  done
}

if [[ -s $work/name ]]; then
  name=$(cat "$work/name")
  # Ask iximiuz for the runs instead of remembering them, so that a start that was
  # interrupted is found too.
  plays=$(labctl playground list -q --filter "playground=${name}")
  for play in $plays; do
    echo "Stopping run ${play} (takes a few minutes while the disks are saved)"
    labctl playground stop "$play" --grace-period 0s -q || true
    echo "Removing run ${play}"
    retry "run ${play}" labctl playground destroy "$play" -q
  done
  echo "Removing playground ${name}"
  retry "playground ${name}" labctl playground remove --force "$name"
fi
if [[ -s $work/vms ]]; then
  while read -r id; do
    echo "Removing VM ${id}"
    retry "VM ${id}" labctl vm delete --force "$id"
  done <"$work/vms"
fi
rm -rf "$work"
