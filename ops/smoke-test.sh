#!/usr/bin/env bash
# Checks from the outside whether the platform works. ops/setup.sh runs it after every build.
set -uo pipefail
cd "$(dirname "$0")/.." || exit
export KUBECONFIG=${KUBECONFIG:-$PWD/_out/kubeconfig}
app=https://demo.talos.internal
failed=0

check() { # check <description> <expected> <actual>
  if [[ $3 == "$2" ]]; then
    echo "PASS  $1"
  else
    echo "FAIL  $1: expected '$2', got '$3'"
    failed=1
  fi
}
request() { curl --silent --max-time 5 --output /dev/null "$@"; }

# No --insecure here: these only pass if the certificate is valid and the CA is trusted.
check "HTTPS with a certificate from the internal CA" 200 \
  "$(request --retry 30 --retry-delay 2 --retry-all-errors --write-out '%{http_code}' "$app")"
check "HTTP redirects to HTTPS" "301 ${app}:443/" \
  "$(request --write-out '%{http_code} %{redirect_url}' "${app/https/http}")"

value="written at $(date -u +%T)"
request --request POST --data "$value" "$app/cache/smoke-test"
check "The application can use the cache with the generated password" "$value" \
  "$(curl --silent --max-time 5 "$app/cache/smoke-test")"
check "The cache refuses a client without the password" "NOAUTH Authentication required." \
  "$(kubectl -n demo exec deploy/cache -- valkey-cli ping 2>/dev/null)"

# This is what the "Demo app" tab in the browser does.
check "The browser tab reaches the application" 200 \
  "$(request --insecure --header "Host: ${app#https://}" --write-out '%{http_code}' https://127.0.0.1:8443)"

# Policies. The API server refuses these, a dry run is enough to see it.
refused() { # refused <description> <policy> <kubectl arguments...>
  local what=$1 policy=$2 out
  shift 2
  out=$(kubectl "$@" --dry-run=server 2>&1)
  if grep -q "ValidatingAdmissionPolicy '\?vpol-${policy}" <<<"$out"; then
    echo "PASS  $what"
  else
    echo "FAIL  $what: ${out}"
    failed=1
  fi
}
refused "An image from an unknown source is refused" approved-images \
  -n demo create deployment test --image=docker.io/library/nginx:1.29.0
refused "A container without resource settings is refused" resources-required \
  -n demo create deployment test --image=ghcr.io/stefanprodan/podinfo:7.1.0
refused "A namespace without an owner is refused" inventory-labels create namespace test

# Network. The first one proves that the other two fail because of a rule.
connect() { # connect <namespace> <workload> <host> <port>
  if kubectl -n "$1" exec "$2" -- timeout 3 sh -c "nc -z $3 $4" >/dev/null 2>&1; then
    echo open
  else
    echo closed
  fi
}
check "The frontend reaches the cache" open "$(connect demo deploy/frontend cache 6379)"
check "The frontend does not reach Argo CD" closed \
  "$(connect demo deploy/frontend argocd-server.argocd 443)"
check "Argo CD does not reach the cache" closed \
  "$(connect argocd deploy/argocd-redis cache.demo 6379)"

exit "$failed"
