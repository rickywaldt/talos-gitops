# 0009: Monitoring has to survive the failure it reports

**Status:** accepted, 2026-12-27

## Two copies of what raises the alarm

Prometheus and Alertmanager run twice, on different nodes. With one copy, there is a one in
three chance that a failing node takes the alarm down with it. Each Prometheus measures
everything itself and has its own data. Alertmanager removes the duplicates.

Grafana and Loki run once. Without them you cannot look around for a while, but the alarm
still works.

For the same reason, `NodeDown` measures the node directly. The usual rule relies on
kube-state-metrics, a single pod that may be on the failed node.

## Few alerts, each with a test

There are four, and the rules of the chart are off. An alert means that somebody has to do
something. `platform/monitoring/tests` checks in CI that each one goes off when it should,
and stays quiet when it should not.

## Node agents live in `kube-system`

Three parts need access to the node: node-exporter, Alloy (logs) and the storage
provisioner. The policies only allow that in `kube-system`, so that is where they run. No
policy needed an exception.

## Trade-offs

- **Nobody is notified yet.** Alerts are visible in Alertmanager and Grafana. Sending them
  needs an address or token, which belongs in a vault and not in Git.
- **A volume is as reliable as its node.** The storage is a folder on the disk. If the node
  is lost, so are its metrics or logs. That is acceptable for 24 hours of history.
- **Argo CD reports on itself.** If its controller is down, `ApplicationNotInSync` cannot go
  off, but `TargetDown` does.
- **Logs can contain secrets**, and everyone with access to Grafana can read them.
