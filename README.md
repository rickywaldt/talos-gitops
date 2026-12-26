# talos-gitops

A three-node Kubernetes platform on Talos Linux, built entirely from this repository
with one command. It runs on bare VMs in an [iximiuz Labs](https://labs.iximiuz.com)
playground.

**Status:** phase 1 of 7. You get a highly available cluster with Cilium. Argo CD
follows in phase 2. See [docs/phases](docs/phases) for test results.

## Build it

You need Terraform 1.11 or newer, [`labctl`](https://github.com/iximiuz/labctl) (logged
in with `labctl auth login`), and a paid iximiuz Labs plan, because the nodes are bare VMs.

```sh
cd terraform/playground
terraform init
terraform apply     # VMs, playground and cluster
terraform destroy   # removes all of it, including the data in the cluster
```

A playground with bare VMs is always private, so you run your own copy. To build from a
fork, pass `-var repo_url=https://github.com/<you>/talos-gitops`.

## How it works

| Step | Where | What |
| --- | --- | --- |
| 1 | Your machine | `terraform/playground` creates three VMs and the playground through `labctl` |
| 2 | `ops-01` | `ansible/ops.yml` installs pinned tools and hardens the machine |
| 3 | `ops-01` | `terraform/cluster` configures Talos, bootstraps etcd and installs Cilium |

`ops-01` is an Ubuntu machine next to the cluster. Its shell is already set up for
`kubectl` and `talosctl`. Why the build is split like this:
[ADR 0004](docs/adr/0004-one-command-build.md).

## Change something

- **Versions** live in `versions.yaml`. After changing the Cilium version or its values,
  run `scripts/render.sh` and commit the result. CI fails if you forget.
- **Design choices** are explained in [docs/adr](docs/adr).

## Limits

This is a lab. All machines share one playground with 16 GiB of memory, and the nodes are
control plane and worker at once. Losing one node is fine; losing two is not.
