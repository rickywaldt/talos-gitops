# Phase 5: monitoring

Tested on 2026-12-27 on three Talos nodes. A probe on `ops-01` requested
https://demo.talos.internal about four times per second.

| Test | Result |
| --- | --- |
| Unattended build from scratch | 9 min 51 s, all applications `Synced` and `Healthy`, all smoke tests pass |
| Power cut on a node with one Prometheus, one Alertmanager and kube-state-metrics | Alert after 3 min 3 s, from the other copies |
| Two nodes carry everything | Yes, 759 MB of memory left on the fullest node |
| Node back | Alert clears by itself |
| Website during the power cut | Some requests failed for 46 s |
| Dashboard | All ten panels return data |
| Logs | Searchable for every namespace |
| Alert tests in CI | A short restart or sync does not raise an alert, a real problem does |

## What the tests uncovered

- **A smoke test that depended on luck.** The test image of phase 4 broke two rules, and the
  API server only names one of them. Each test now breaks exactly one rule.
- **A policy that could not handle an empty list.** One chart writes `volumes:` without a
  value. The API server ignores that, but the check in CI stopped on it.
- **The Loki chart has moved.** Since March 2026, the one in the old place is only for
  Grafana's paid product.

## Watch out for

- **An existing cluster needs `ops/setup.sh` once.** The storage folder is part of the Talos
  configuration, which Argo CD does not manage. Talos applies it without a restart. Until
  then, Prometheus and Loki wait for their storage.
- **Memory is getting tight.** After a failure, the workloads do not move back by themselves,
  and one node was at 87%.
- **One failed node raises more than one alert.** After ten minutes, `TargetDown` follows for
  what ran on it. Grouping them is part of sending alerts, which is not set up yet.

## Not tested yet

- [ ] The **Grafana** tab in the browser, and how the dashboard looks. The queries of all
  panels were tested through the API of Grafana.
- [ ] `terraform apply` with the real `labctl` for this phase. The build above used the same
  setup script and the same machines, created through the iximiuz API.
