# Phase 6: operations

Tested on 2026-12-27 on three Talos nodes. A probe on `ops-01` requested
https://demo.talos.internal about four times per second.

| Test | Result |
| --- | --- |
| Unattended build from scratch, now with Talos 1.14.9 | 7 min 42 s, all smoke tests pass |
| Talos upgrade from 1.14.7 to 1.14.9, all nodes | Under 4 minutes, 3 of 1,161 requests failed |
| The same upgrade with the API address blocked before node-02 | First attempt failed, second one worked, 17 of 17 checks after 6 min 11 s |
| Roll one node back | 45 s, 1 failed request |
| All etcd data wiped, restored from a backup | Same CA and passwords, all smoke tests pass after replacing three volumes |
| Node wiped and replaced | Back in 30 s after `terraform apply`, no failed requests |

The upgrade is described in a [runbook](../runbooks/upgrade-talos.md).

## What the tests uncovered

- **A wiped node can rejoin the old cluster.** All three nodes got the command to wipe
  etcd at the same moment. One was back before the others were down, and joined what was
  left of the old cluster. Restoring at that point would have gone wrong. Check that etcd is
  `Preparing` on every node first.
- **An upgrade can overload the last node.** The review run stopped at node-03 with a timeout
  of the Kubernetes API. Most workloads had moved there, and its load was 24 on 3 CPUs.
  `ops/upgrade-nodes.sh` now waits for a calm cluster before every node and retries.
- **Volumes do not survive a wipe, but Kubernetes thinks they do.** After the restore,
  Prometheus and Loki got an empty folder that they could not write to. Their volume claims
  have to be deleted, so that they get new ones.
- **"Five nodes up" with three nodes.** After a restart, old and new measurements of the same
  node overlap for a few minutes. The dashboard and the smoke test now count nodes.

## Watch out for

- **Backups and keys are on the same machine**, `ops-01`. See
  [ADR 0010](../adr/0010-etcd-backups-outside-the-cluster.md).
- **A rollback does not move workloads away first**, unlike an upgrade.

## Not tested yet

- [ ] The overload itself with the new script. It did not come back in the test: the highest
  load was 4.3. The failed connection was therefore caused on purpose.
- [ ] `terraform apply` with the real `labctl` for this phase. The build above used the same
  setup script and the same machines, created through the iximiuz API.
- [ ] An upgrade to a new minor version, such as Talos 1.15.
