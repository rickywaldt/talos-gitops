#!/usr/bin/env bash
# Save a snapshot of etcd, which holds everything Kubernetes knows. A systemd timer on ops-01
# runs this every hour, because a backup inside the cluster is lost together with it.
#
# A snapshot is only useful with the machine secrets in terraform/cluster/terraform.tfstate:
# they contain the key that the Secrets in it are encrypted with.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export TALOSCONFIG=${TALOSCONFIG:-$PWD/_out/talosconfig}
folder=${BACKUP_FOLDER:-$HOME/etcd-backups}
keep=48

mkdir -p "$folder"
file=$folder/etcd-$(date -u +%Y%m%dT%H%M%SZ).db
trap 'rm -f "$file.part"' EXIT

# Any member will do, so a failed node does not stop the backup.
for node in 172.16.0.11 172.16.0.12 172.16.0.13; do
  if timeout 120 talosctl --nodes "$node" etcd snapshot "$file.part"; then
    mv "$file.part" "$file"
    break
  fi
done
[[ -s $file ]] || { echo "No node could make a snapshot" >&2; exit 1; }

# Names sort by date, so everything but the last ones can go.
mapfile -t old < <(find "$folder" -name 'etcd-*.db' | sort | head -n "-$keep")
((${#old[@]} == 0)) || rm -- "${old[@]}"
echo "Saved $file"
