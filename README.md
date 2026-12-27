# talos-gitops

A three-node Kubernetes platform on Talos Linux, built entirely from this repository
with one command. It runs on bare VMs in an [iximiuz Labs](https://labs.iximiuz.com)
playground.

**Status:** phase 5 of 7. You get a highly available cluster, managed from Git by Argo CD,
with its own certificate authority, generated secrets, enforced policies, network isolation,
monitoring and a demo application over HTTPS.
See [docs/phases](docs/phases) for test results.

## Build it

You need Terraform 1.11 or newer, [`labctl`](https://github.com/iximiuz/labctl) (logged
in with `labctl auth login`), and a paid iximiuz Labs plan, because the nodes are bare VMs.

```sh
cd terraform/playground
terraform init
terraform apply     # VMs, playground and cluster
terraform destroy   # removes all of it, including the data in the cluster
```

When it is ready, the playground page has an **Argo CD** tab that only you can open. Log in
as `admin`, with the password that this prints on `ops-01`:

```sh
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

The **Grafana** tab shows the state of the platform and all logs. Log in as `admin` too:

```sh
kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.password}' | base64 -d; echo
```

The **Demo app** tab shows a small application that uses the whole platform. On `ops-01`, you
can also open it with its real certificate:

```sh
curl -v https://demo.talos.internal
```

A playground with bare VMs is always private, so you run your own copy. To build from a
fork, pass `-var repo_url=https://github.com/<you>/talos-gitops`.

## How it works

| Step | Where | What |
| --- | --- | --- |
| 1 | Your machine | `terraform/playground` creates three VMs and the playground through `labctl` |
| 2 | `ops-01` | `ansible/ops.yml` installs pinned tools and hardens the machine |
| 3 | `ops-01` | `terraform/cluster` configures Talos, bootstraps etcd and installs Cilium |
| 4 | `ops-01` | `ops/setup.sh` installs Argo CD and points it at this repository |
| 5 | Cluster | Argo CD takes over: `platform/apps` lists everything it manages, itself included |
| 6 | `ops-01` | `ops/smoke-test.sh` checks the result from the outside |

`ops-01` is an Ubuntu machine next to the cluster. Its shell is already set up for
`kubectl` and `talosctl`. Why the build is split like this:
[ADR 0004](docs/adr/0004-one-command-build.md).

## Change something

Change it here, not in the cluster: Argo CD reverts manual changes within seconds.

1. Edit `platform/<component>` or `apps/<application>`. Versions are in `versions.yaml`,
   except those of Argo CD and Gateway API: see `kustomization.yaml` in their folders.
2. If the component has a folder in `rendered/`, run `scripts/render.sh`. It
   needs Helm and kubectl, which `ops-01` has.
3. Commit both and open a pull request. The diff in `rendered/` is exactly what will change
   in the cluster. CI fails if you forgot to render.
4. CI also checks everything against the [policies](policies). A new image source or
   namespace label is the usual reason for a failure.
5. After the merge, Argo CD applies it within two minutes.

To test a branch first, build a cluster that follows it:
`terraform apply -var git_ref=<branch>`.

Design choices are explained in [docs/adr](docs/adr).

## Limits

This is a lab. All machines share one playground with 16 GiB of memory, and the nodes are
control plane and worker at once. Losing one node is fine; losing two is not.
