# Phase 0: feasibility

Tested on 2026-12-26 with one Talos node (3 vCPU, 4.5 GiB) and `ops-01`.

| Question | Result |
| --- | --- |
| Fixed IP addresses on bare VMs | Works: `address` in the playground manifest |
| Shared API address (Talos layer 2 VIP) | Works with one node; failover is tested in phase 1 |
| State after stopping and restarting | Node, addresses, etcd and workloads came back by themselves |
| Rebuild from scratch | `cluster/bootstrap.sh` (replaced by Terraform in phase 1) on a wiped node gave a Ready node |
| Cilium 1.20 without kube-proxy | Works on Kubernetes 1.36 |
| Argo CD 3.6 | Works; reverted a manual scale from 3 back to 1 |
| Kyverno 1.20 | Works; denied a pod with a `latest` image |
| Memory with all of this running | About 2.5 GiB of 4.3 GiB in use |

## What this changed

- Kubernetes is pinned to 1.36, not 1.37 ([ADR 0002](../adr/0002-kubernetes-version.md)).
- Cilium generates its certificates in the cluster ([ADR 0003](../adr/0003-no-secrets-in-git.md)).
- Kyverno policies use the CEL-based `ValidatingPolicy`; the Kyverno chart points to a
  migration away from the older policy kinds.

## Watch out for

- After a restart, Kyverno blocks new pods until its webhook is up. With one node that
  took under two minutes. Phase 4 needs a decision on replicas and namespace exclusions.
- Stopping a playground takes a few minutes before it can be restarted, because the
  disks are saved first.

Rebuild time with `cluster/bootstrap.sh` (replaced by Terraform in phase 1): 2 min 7 s, from maintenance mode to a Ready node.
