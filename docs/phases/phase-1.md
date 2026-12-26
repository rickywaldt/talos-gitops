# Phase 1: three-node cluster

Tested on 2026-12-26 on iximiuz Labs: three Talos nodes (3 vCPU, 4.5 GiB each) and `ops-01`.

| Test | Result |
| --- | --- |
| Build without manual steps | Two builds on fresh VMs, 4 min 45 s and 4 min 39 s from start to three Ready nodes |
| `terraform plan` after the build | No changes |
| Shared API address after a power cut of the node that holds it | Moved to another node after 61 s |
| Shared API address during a clean reboot of the node that holds it | Moved, no failed request (checked five times per second) |
| Writing to the cluster with one node down | Works; etcd keeps its majority |
| Node returns after a power cut | Rejoined etcd by itself within a minute |
| Memory in use per node | About 1.1 of 4.3 GiB |

The 61 seconds are by design: Talos waits until the old holder's lease expires, so two
nodes never claim the address at once. Inside the cluster nothing depends on this address,
because every node reaches the API through KubePrism on `localhost:7445`.

## How this was tested

The cluster build ran on real VMs. The wrapper around it (`terraform/playground`,
`up.sh` and `down.sh`) was tested against a stand-in for `labctl`: normal build, failed VM
creation, failed cluster build, retry, change of branch and destroy.

- [x] Full `terraform apply` and `terraform destroy` with the real `labctl`, from an Ubuntu
  playground: 3 min 52 s to a ready cluster, nothing left behind after the destroy

## Watch out for

- **Drain before a planned reboot.** `cilium-operator` tolerates nodes that are not ready,
  which it needs to start at all. On a reboot without draining, Kubernetes keeps trying to
  place it on the node that is going down. That left over twenty failed pods, which
  disappeared when the node was back. Upgrades through Terraform drain the node first.
- **`labctl ssh` does not work from inside another playground,** because it connects straight
  to the server that hosts the target. Use the browser tab, or run it on your own machine.
- **Hubble TLS secrets appear a little after the first start,** so `hubble-relay` shows a
  mount error for the first minute.
