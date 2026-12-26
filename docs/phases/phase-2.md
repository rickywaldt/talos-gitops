# Phase 2: Argo CD

Tested on 2026-12-26 on three Talos nodes, with a probe that requests a service about eight
times per second from inside the cluster.

| Test | Result |
| --- | --- |
| Unattended build from scratch | 5 min 23 s, all applications `Synced` and `Healthy`; a second run changed nothing |
| Argo CD takes over Cilium from Talos | No pod restarted, no failed request |
| Manual change: scaled a Deployment, deleted a Service | Both reverted within 3 s |
| Change from Git | Applied 105 s after the push, without any action |
| Something removed from Git | Removed from the cluster (after the fix below) |
| Cilium configuration change, which restarts every agent | 1 failed request out of about 400 |
| Node reboot | Talos does not touch the objects that Argo CD owns |

## What the tests uncovered

- **Silent drift.** A label removed from Git stayed in the cluster while Argo CD reported
  `Synced`, because Talos was still registered as owner too. Solved with
  `ops/release-talos-ownership.sh`: [ADR 0005](../adr/0005-argocd-owns-the-platform.md).
- **NodePorts did not work on the shared address.** Cilium only serves them on each node's
  own address by default. Solved with `nodePort.addresses`.
- **A configuration change did not reach running Cilium pods.** The ConfigMap changed, the
  agents did not restart. Solved with the `rollOut...` settings.

## Watch out for

- **The first minute is busy.** While the nodes downloaded and started Argo CD, the probe
  had 12 failed requests in 20 seconds. The cause is not known. Nothing else runs at that
  point of a build, but keep it in mind when adding Argo CD to a cluster in use.
- **Argo CD runs without redundancy.** If its node fails, workloads keep running, but
  changes from Git wait until Kubernetes has started it elsewhere.
- **The initial admin password** stays valid until you change it. Single sign-on is not set
  up yet.

## Not tested yet

- [ ] Logging in through the **Argo CD** tab in the browser. Only the page itself was
  checked, from inside the playground.
- [ ] `terraform apply` with the real `labctl` for this phase. The build above used the same
  setup script and the same machines, created through the iximiuz API.
