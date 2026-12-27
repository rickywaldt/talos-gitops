#!/usr/bin/env bash
# Upgrades the nodes that differ from the code, one at a time. ops/setup.sh runs it before
# its normal "terraform apply", which would start on the next node as soon as the previous
# one is back. That is too soon: the workloads of the upgraded nodes have then just landed
# on the last node, which can become too busy to answer.
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG=$PWD/_out/kubeconfig TALOSCONFIG=$PWD/_out/talosconfig
nodes=(172.16.0.11 172.16.0.12 172.16.0.13)
max_load=3 # as many as a node has CPUs
tf() { terraform -chdir=terraform/cluster "$@"; }

# The plan contains secrets, so it goes to _out/ and is removed straight away.
plan=$PWD/_out/upgrade.tfplan
trap 'rm -f "$plan"' EXIT

# Prints what is wrong, or nothing when it is safe to take a node down.
problem() {
  local ip load ready
  for ip in "${nodes[@]}"; do
    curl -sk --max-time 3 -o /dev/null --fail "https://${ip}:6443/readyz" ||
      { echo "the API server on ${ip} does not answer"; return; }
    load=$(timeout 10 talosctl -n "$ip" read /proc/loadavg 2>/dev/null | cut -d' ' -f1) || true
    [[ -n $load ]] || { echo "Talos on ${ip} does not answer"; return; }
    awk -v load="$load" -v max="$max_load" 'BEGIN { exit !(load < max) }' ||
      { echo "${ip} is busy, load ${load}"; return; }
  done
  # Through the shared address, because that is what Terraform uses.
  ready=$(kubectl get nodes --request-timeout=5s --no-headers 2>/dev/null |
    awk '$2 ~ /^Ready/' | wc -l) || true
  [[ $ready -eq ${#nodes[@]} ]] || echo "${ready} of ${#nodes[@]} nodes are Ready"
}

wait_until_calm() {
  local calm=0 deadline=$((SECONDS + 900)) now last=
  while ((calm < 3)); do
    now=$(problem)
    if [[ -z $now ]]; then calm=$((calm + 1)); else calm=0; fi
    if [[ -n $now && $now != "$last" ]]; then echo "Waiting: ${now}"; fi
    last=$now
    if ((SECONDS > deadline)); then
      echo "The cluster did not settle down in 15 minutes, no node was touched: ${now}" >&2
      return 1
    fi
    sleep 5
  done
}

# Only machines that change in place. New and replaced ones are not upgrades.
tf plan -input=false -no-color -out="$plan" >/dev/null
mapfile -t changed < <(tf show -json "$plan" | jq -r '.resource_changes[]
  | select(.type == "talos_machine" and .change.actions == ["update"]) | .name' | sort)
((${#changed[@]})) || { echo "No node needs an upgrade"; exit 0; }

for name in "${changed[@]}"; do
  for attempt in 1 2 3; do
    wait_until_calm
    echo "Upgrading ${name/_/-}, attempt ${attempt} (${SECONDS}s)"
    if tf plan -input=false -no-color -target="talos_machine.${name}" -out="$plan" >/dev/null &&
      tf apply -input=false -no-color "$plan"; then
      continue 2
    fi
    # A failed attempt can leave the node closed for workloads.
    kubectl uncordon "${name/_/-}" --request-timeout=10s || true
  done
  echo "Upgrading ${name/_/-} failed three times, the nodes after it were not touched" >&2
  exit 1
done
wait_until_calm
echo "All nodes are up to date (${SECONDS}s)"
