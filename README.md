# talos-gitops

A highly available Kubernetes platform on [Talos Linux](https://www.talos.dev), built
entirely from this repository with one command and managed from Git after that.

![A tour of the platform in the terminal](docs/images/demo.gif)

It runs on three virtual machines in an [iximiuz Labs](https://labs.iximiuz.com) playground.
It is a lab, but built and tested as if other people depend on it.

## What it does

```mermaid
flowchart LR
  you([You]) -- "terraform apply" --> ops
  you -- "pull request,<br/>checked by CI" --> git[(This repository)]
  subgraph playground [iximiuz Labs playground]
    ops[ops-01<br/>tools, etcd backups]
    subgraph nodes [Three Talos nodes]
      argo[Argo CD]
      argo --> net[Cilium<br/>network, gateway]
      argo --> sec[cert-manager<br/>External Secrets]
      argo --> pol[Policies<br/>Kyverno]
      argo --> mon[Prometheus, Loki<br/>Grafana]
      argo --> app[Demo application]
    end
    ops -- "builds and<br/>upgrades" --> nodes
  end
  git -- "applied within<br/>two minutes" --> argo
```

| | How | Why this way |
| --- | --- | --- |
| **Build** | Terraform and Ansible, one command | [ADR 0004](docs/adr/0004-one-command-build.md) |
| **High availability** | Three nodes with etcd, shared API address | [ADR 0001](docs/adr/0001-compact-ha-topology.md) |
| **Network** | Cilium without kube-proxy, Gateway API | [ADR 0006](docs/adr/0006-gateway-api-with-cilium.md) |
| **GitOps** | Argo CD, which also manages itself. Helm only renders | [ADR 0005](docs/adr/0005-argocd-owns-the-platform.md) |
| **Secrets** | Generated in the cluster, none in Git | [ADR 0003](docs/adr/0003-no-secrets-in-git.md), [0007](docs/adr/0007-certificates-and-secrets.md) |
| **Policies** | Enforced by the API server, tested in CI | [ADR 0008](docs/adr/0008-policies-in-the-api-server.md) |
| **Monitoring** | Survives the failure of a node, alerts have tests | [ADR 0009](docs/adr/0009-monitoring-that-survives-a-node.md) |
| **Backups** | etcd, every hour, outside the cluster | [ADR 0010](docs/adr/0010-etcd-backups-outside-the-cluster.md) |

## What was tested

Each phase was tested on a new cluster. The [reports](docs/phases) also say what went wrong.

| Test | Result |
| --- | --- |
| Build from nothing | 7 min 42 s, no manual steps |
| Upgrade Talos on all nodes | 3 of 1,161 requests to the website failed |
| Lose all etcd data | Restored from a backup, with the same certificates and passwords |
| Replace a dead node | No failed requests, back in the cluster in 30 s |
| Power cut on one node | Alert after 3 min 3 s, the other two nodes carry everything |
| Power cut on all nodes | Website back by itself after 73 s |
| Policy engine down | Rules still enforced, new pods still start |
| Somebody changes the cluster by hand | Reverted within seconds |

![The Grafana dashboard](docs/images/grafana.webp)

## Build it

You need Terraform 1.11 or newer, [`labctl`](https://github.com/iximiuz/labctl) (logged in
with `labctl auth login`), and a paid iximiuz Labs plan, because the nodes are bare VMs.

```sh
cd terraform/playground
terraform init
terraform apply     # VMs, playground and cluster
terraform destroy   # removes all of it, including the data in the cluster
```

A playground with bare VMs is always private, so you run your own copy. To build from a
fork, pass `-var repo_url=https://github.com/<you>/talos-gitops`.

When it is ready, the playground page has tabs that only you can open:

| Tab | User | Password, on `ops-01` |
| --- | --- | --- |
| Argo CD | `admin` | `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' \| base64 -d` |
| Grafana | `admin` | `kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.password}' \| base64 -d` |
| Demo app | | |

## Work on it

The repository ends up on two machines, and each has its own job:

| Machine | Use it for |
| --- | --- |
| **Yours**, where you cloned this repository | `terraform apply` and `terraform destroy`, nothing else |
| **`ops-01`**, a tab in the playground | Everything on the cluster: `ops/setup.sh`, the tools below and the [runbooks](docs/runbooks) |

Only `ops-01` can reach the nodes. The build clones the repository there, to
`~/talos-gitops`, and installs these tools:

| Tool | Use it to | Try |
| --- | --- | --- |
| `k9s` | Browse the cluster: pods, logs, events | `k9s -A -c pods` |
| `kubectl` | Ask or change anything in Kubernetes | `kubectl get nodes` |
| `kubens` | Switch to another namespace | `kubens demo` |
| `talosctl` | Look inside a node, which has no shell or SSH | `talosctl -n 172.16.0.11 dmesg` |
| `hubble` | See network traffic, and what was blocked | [Two commands](docs/phases/phase-4.md) |
| `helm` | Render charts, never to install them | `scripts/render.sh` |
| `yq`, `jq` | Read YAML and JSON | `yq .talos versions.yaml` |

![All pods of the cluster in k9s](docs/images/k9s.webp)

Two more things to try: `./ops/demo.sh` is a one-minute tour, and
`curl -v https://demo.talos.internal` shows a certificate from the CA of the cluster.

## Change something

Change it here, not in the cluster: Argo CD reverts manual changes within seconds.

1. Edit `platform/<component>` or `apps/<application>`. Versions are in `versions.yaml`,
   except those of Argo CD, Gateway API and storage: see `kustomization.yaml` in their folders.
2. If the component has a folder in `rendered/`, run `scripts/render.sh`. It needs Helm and
   kubectl, which `ops-01` has.
3. Commit both and open a pull request. The diff in `rendered/` is exactly what will change
   in the cluster.
4. CI checks that you rendered, that everything follows the [policies](policies), and that
   the alerts still work.
5. After the merge, Argo CD applies it within two minutes. Changes to Talos itself need
   `ops/setup.sh` on `ops-01`.

To test a branch first, build a cluster that follows it:
`terraform apply -var git_ref=<branch>`.

For maintenance, see the [runbooks](docs/runbooks).

## Limits

- **It is one playground.** All machines share 16 GiB of memory. It shows how a platform
  survives a failing node, not a failing data centre.
- **Losing one node is fine, losing two is not.** The nodes are control plane and worker at
  once. A larger setup would separate them.
- **Storage is not replicated.** Metrics and logs are lost together with their node.
- **There is no vault and no single sign-on.** Passwords are generated in the cluster, and
  administrators share an account.
- **Alerts are not sent anywhere.** They are visible in Grafana and Alertmanager.
- **The namespaces of the platform have no network rules yet**, only those of applications.
- **`ops-01` holds the keys and the backups.** A real setup keeps those apart, and encrypted.
