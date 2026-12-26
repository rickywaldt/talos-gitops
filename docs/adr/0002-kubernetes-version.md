# 0002: Kubernetes 1.36 instead of 1.37

**Status:** accepted, 2026-12-26

Talos 1.14, Argo CD 3.6 and Kyverno 1.20 all cover Kubernetes 1.37. Cilium 1.20
lists 1.33 to 1.36 as tested. The network layer is the last place to run an
untested combination, so the cluster is pinned to 1.36.

Revisit when a Cilium release lists 1.37.
