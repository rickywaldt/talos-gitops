# 0005: Argo CD owns everything in the cluster, including itself and Cilium

**Status:** accepted, 2026-12-26

After the bootstrap, Git is the only way to change the cluster. That takes three decisions.

## One root application, created outside Git

`root` reads `platform/apps` and creates the other Applications. It is not in Git itself,
because it says which repository and branch to follow. `ops/setup.sh` creates it from its
own clone. A fork or a feature branch therefore manages itself, instead of being pulled
back to `main`. That is what makes a branch testable before it is merged.

## Handing Cilium over from Talos

Argo CD needs a network to start, so Talos installs Cilium first. Both use server-side
apply, which makes both of them owner of every field. Kubernetes only removes a field when
its last owner drops it. The result, seen in a test: a label removed from Git stayed in the
cluster while Argo CD reported `Synced`.

`ops/release-talos-ownership.sh` removes Talos from the owner lists once, right after the
first sync. Talos does not claim the objects back after a reboot.

Beware of `talosctl upgrade-k8s`: it can apply bootstrap manifests again. After a Kubernetes
upgrade, run the script once more.

## Kustomize for Argo CD, Helm for Cilium

Argo CD publishes a plain manifest, so Kustomize with a few patches is enough. Cilium only
supports Helm. Both end up as plain YAML in `rendered/`, so Argo CD never runs Helm and a
pull request shows exactly what will change.

## Trade-offs

- `rendered/argocd/argocd.yaml` is over 2 MB, mostly resource definitions.
- Self-healing reverts manual changes within seconds. In an emergency, first turn off
  automatic sync on `root` and then on the application itself.
- A mistake in `main` reaches the cluster within two minutes, so the CI checks matter.
