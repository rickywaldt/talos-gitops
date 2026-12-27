# Upgrade Talos

Upgrade the operating system of all nodes, one at a time, while applications keep running.

| | |
| --- | --- |
| **When** | A new patch release of Talos (1.14.x) |
| **Duration** | 5 to 10 minutes, of which 1 minute per node |
| **Impact** | A few failed requests when the shared address moves to another node |
| **Last practised** | 2026-12-27, from 1.14.7 to 1.14.9 |

This runbook is not for a new minor version such as 1.15. Read its upgrade notes first, and
check that Cilium and Kubernetes support it: [ADR 0002](../adr/0002-kubernetes-version.md).

## Before you start

Run these on `ops-01`, in `~/talos-gitops`. Stop if one of them is not right.

1. **All nodes are up.** With one node already missing, the upgrade takes down a second one,
   and etcd stops.

   ```sh
   kubectl get nodes                          # three times Ready
   talosctl -n 172.16.0.11 etcd members       # three members, LEARNER is false
   ```

2. **The platform works.**

   ```sh
   ./ops/smoke-test.sh                        # only PASS
   ```

3. **There is a fresh backup.**

   ```sh
   ./ops/backup-etcd.sh
   ```

## Upgrade

1. Change `talos` in `versions.yaml`, open a pull request and merge it. Leave
   `talos_version` in `terraform/cluster/main.tf` alone: that is the version the cluster was
   created with.

2. Get the change on `ops-01` and look at the plan. It should only update the three machines.

   ```sh
   git pull
   terraform -chdir=terraform/cluster plan | grep -E 'will be|Plan:'
   ```

   ```text
   # talos_machine.node_01 will be updated in-place
   # talos_machine.node_02 will be updated in-place
   # talos_machine.node_03 will be updated in-place
   Plan: 0 to add, 3 to change, 0 to destroy.
   ```

   Does it say `destroy` or `replace`? Stop, that would wipe a node.

3. Start the upgrade. It is the same command as for the first build.

   ```sh
   ./ops/setup.sh
   ```

4. Watch it in a second terminal.

   ```sh
   kubectl get nodes -o wide --watch
   ```

   For each node, you see `SchedulingDisabled` (its workloads move away), `NotReady` (it
   restarts) and `Ready` with the new version. The next
   one only starts when all API servers answer and no node is busy, so a line with `Waiting`
   is normal.

## Check

`ops/setup.sh` ends with the smoke test. Every line has to say `PASS`. Then check the version:

```sh
talosctl version --short | grep Tag           # three times the new version
```

## When it goes wrong

**`error cordoning node ... TLS handshake timeout`.** The Kubernetes API did not answer in
time. The node in the message was not touched. The script waits until the cluster is calm and
tries again, three times at most. When it gives up, find the busy node:

```sh
for ip in 172.16.0.11 172.16.0.12 172.16.0.13; do
  talosctl -n $ip read /proc/loadavg         # the first number should be below 3
done
kubectl get nodes                            # three times Ready
```

Then run `./ops/setup.sh` again. It skips the nodes that are done.

**One node does not come back.** Terraform stops there, so the other nodes keep the old
version and the cluster keeps running. Look at the console of the machine, then at its log:

```sh
talosctl -n 172.16.0.12 dmesg | tail -50
```

**The node runs, but something is wrong with the new version.** Go back. Talos keeps the
previous version on the disk.

```sh
talosctl -n 172.16.0.13 rollback
```

This took 45 seconds. It does not move the workloads away first, so expect a short
interruption. Afterwards, put the old version back in `versions.yaml` too. Otherwise the next
run of `ops/setup.sh` upgrades the node again.

**A node stays on `SchedulingDisabled`.** The upgrade was interrupted after its workloads had
moved. Release it by hand:

```sh
kubectl uncordon node-02
```

## Notes from the last time

- **An upgrade stopped before the last node.** 36 of the 61 pods had ended up there, with a
  load of 24 on 3 CPUs, and its API server restarted. The two finished nodes were almost
  idle, because Kubernetes does not move workloads back. The upgrade now waits for a calm
  cluster before every node.
- The three nodes took 53, 65 and 53 seconds.
- 3 of 1,161 requests to the demo application failed. All of them were while the address of
  the gateway moved.
- For a few minutes afterwards, Prometheus had old and new measurements of the same node. A
  check that added them up said five nodes were up. It now counts nodes.
