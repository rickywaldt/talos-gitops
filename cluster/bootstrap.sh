#!/usr/bin/env bash
# Phase 0: bring up a single Talos node from ops-01. Terraform replaces this in phase 1.
# Everything generated lands in _out/, which Git ignores: it holds cluster credentials.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
source versions.env
NODE_IP=172.16.0.11
VIP=172.16.0.10
mkdir -p _out
export TALOSCONFIG="$PWD/_out/talosconfig" KUBECONFIG="$PWD/_out/kubeconfig"

if [[ -e "$TALOSCONFIG" ]]; then
  echo "_out/talosconfig exists: refusing to overwrite the credentials of a cluster" >&2
  exit 1
fi

talosctl gen config platform "https://${VIP}:6443" \
  --kubernetes-version "${KUBERNETES_VERSION#v}" \
  --install-disk /dev/vda \
  --install-image "factory.talos.dev/metal-installer/${TALOS_SCHEMATIC}:${TALOS_VERSION}" \
  --output _out
talosctl machineconfig patch _out/controlplane.yaml \
  --patch @cluster/patches/common.yaml --patch @cluster/patches/node-01.yaml \
  -o _out/node-01.yaml
talosctl validate --mode metal --config _out/node-01.yaml
talosctl config endpoint "$NODE_IP"
talosctl config node "$NODE_IP"

talosctl apply-config --insecure -n "$NODE_IP" --file _out/node-01.yaml
echo "Waiting for the installed system..."
until talosctl bootstrap 2>/dev/null; do sleep 3; done
until talosctl kubeconfig "$KUBECONFIG" --force 2>/dev/null; do sleep 3; done
until kubectl get --raw /readyz >/dev/null 2>&1; do sleep 3; done

helm template cilium cilium --repo https://helm.cilium.io --version "$CILIUM_VERSION" \
  -n kube-system -f platform/cilium/values.yaml > _out/cilium.yaml
if grep -q '^kind: Secret' _out/cilium.yaml; then
  echo "Rendered Cilium contains a Secret; see docs/adr/0003" >&2
  exit 1
fi
kubectl apply --server-side -f _out/cilium.yaml
until kubectl get node node-01 >/dev/null 2>&1; do sleep 3; done
kubectl wait node node-01 --for=condition=Ready --timeout=5m

cat <<EOF

Cluster is ready. Point your shell at it:
  export KUBECONFIG=$KUBECONFIG
  export TALOSCONFIG=$TALOSCONFIG
EOF
