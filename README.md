# talos-gitops

A Kubernetes platform on Talos Linux, built entirely from this repository. It runs
in an [iximiuz Labs](https://labs.iximiuz.com) playground on bare VMs.

**Status:** phase 0 of 7, feasibility on a single node. See [docs/phases](docs/phases).

## Try it

You need an iximiuz Labs account that can use bare VMs in playgrounds, and `labctl`.
Playgrounds with bare VMs are always private, so you run your own copy.

```sh
export NODE_01_VM_ID=$(playground/create-node.sh node-01)
envsubst < playground/manifest.yaml | labctl playground create talos-gitops --base flexbox -f -
```

Then, on `ops-01`, with `talosctl`, `kubectl` and `helm` in the versions from `versions.env`:

```sh
cluster/bootstrap.sh
```

## Limits

This is a lab. Every machine runs inside one playground and shares 16 GiB of memory.
Phase 0 has a single node, so it has no high availability yet.
