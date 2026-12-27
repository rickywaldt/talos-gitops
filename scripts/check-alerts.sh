#!/usr/bin/env bash
# Run the alert tests. Needs promtool and yq.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
yq '.spec' platform/monitoring/alerts.yaml >"$work/rules.yaml"
cp platform/monitoring/tests/alerts_test.yaml "$work/"
promtool check rules "$work/rules.yaml"
promtool test rules "$work/alerts_test.yaml"
