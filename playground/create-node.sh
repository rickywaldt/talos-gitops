#!/usr/bin/env bash
# Create one Talos bare VM and print its id. Usage: create-node.sh node-01
set -euo pipefail
name="${1:?usage: create-node.sh <node-name>}"
labctl vm create talos-1.14 \
  --title "talos-gitops ${name}" \
  --playground-name "talos-gitops-${name}" \
  --cpu-count 3 --ram-size 4608MiB --disk-size 20GiB -q
