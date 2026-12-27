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

exit "$failed"
