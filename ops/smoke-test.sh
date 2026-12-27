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

# Policies. The API server refuses these, a dry run is enough to see it. Each one breaks
# exactly one rule, because the API server only mentions one.
refused() { # refused <description> <policy>, with the manifest on standard input
  local out
  out=$(kubectl create --dry-run=server -f - 2>&1)
  if grep -q "ValidatingAdmissionPolicy '$2'" <<<"$out"; then
    echo "PASS  $1"
  else
    echo "FAIL  $1: ${out}"
    failed=1
  fi
}
deployment() { # deployment <image> <resources>
  kubectl -n demo create deployment test --image="$1" --dry-run=client -o json |
    jq --argjson resources "$2" '.spec.template.spec.containers[0].resources = $resources'
}
enough='{"requests": {"cpu": "10m", "memory": "16Mi"}, "limits": {"memory": "32Mi"}}'
refused "An image from an unknown source is refused" approved-images \
  < <(deployment docker.io/library/nginx:1.29.0 "$enough")
refused "A container without resource settings is refused" resources-required \
  < <(deployment ghcr.io/stefanprodan/podinfo:7.1.0 '{}')
refused "A namespace without an owner is refused" inventory-labels \
  < <(kubectl create namespace test --dry-run=client -o json)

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

# Monitoring.
check "Grafana is reachable over HTTPS" 200 \
  "$(request --write-out '%{http_code}' https://grafana.talos.internal/api/health)"
# shellcheck disable=SC2329,SC2317 # called through eventually
query() { # query <service:port> <path> <query>: the first value, asked through the API server
  kubectl get --raw "/api/v1/namespaces/monitoring/services/$1/proxy$2?query=$(jq -rn --arg q "$3" '$q|@uri')" |
    jq -r '.data.result[0].value[1] // "nothing"'
}
# shellcheck disable=SC2329,SC2317
prometheus() { query monitoring-prometheus:9090 /api/v1/query "$1"; }
# Right after a build, some software has not been measured or has not logged anything yet.
eventually() { # eventually <description> <expected> <command...>
  local what=$1 expected=$2 actual
  shift 2
  for _ in {1..24}; do
    actual=$("$@")
    [[ $actual != "$expected" ]] || break
    sleep 5
  done
  check "$what" "$expected" "$actual"
}
eventually "Prometheus measures all three nodes" 3 prometheus 'count(count by (node) (up{job="node-exporter"} == 1))'
eventually "Prometheus can measure everything it should" 0 \
  prometheus 'count(up == 0) or vector(0)'
eventually "No alert is going off" 0 prometheus 'count(ALERTS{alertstate="firing"}) or vector(0)'
eventually "The logs of the application are in Loki" 1 query loki:3100 /loki/api/v1/query \
  'sum(count_over_time({namespace="demo"}[1h])) > bool 0'

# Backups.
check "There is an etcd backup of the last two hours" yes \
  "$([[ -n $(find "$HOME/etcd-backups" -name 'etcd-*.db' -size +1M -mmin -120 2>/dev/null) ]] && echo yes || echo no)"

exit "$failed"
