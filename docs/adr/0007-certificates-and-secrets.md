# 0007: Certificates and secrets are created in the cluster

**Status:** accepted, 2026-12-26

[ADR 0003](0003-no-secrets-in-git.md) keeps every secret out of Git. So something else has
to create them.

## Certificates: cert-manager with its own CA

The CA is created in the cluster, and its private key never leaves it. Every new cluster
has a different CA. `ops/setup.sh` makes `ops-01` trust it.

When the CA certificate is renewed, its key stays the same (`rotationPolicy: Never`). With
a new key, every client that trusts the CA would have to be updated at the same moment.
Other certificates get a new key at every renewal, which is the default.

A production setup would keep the root key offline and only put an intermediate CA in the
cluster, for example with step-ca.

## Secrets: External Secrets with a generator

External Secrets normally copies secrets from a vault. This lab has no vault, so it
generates passwords instead. Applications see an ordinary Secret either way: moving to a
vault only changes the ExternalSecret.

Passwords are generated once and not on a schedule, because the demo application only reads
them when it starts. To replace the password:

```sh
kubectl -n demo delete secret cache
kubectl -n demo rollout restart deployment cache frontend
```

## Versions

- **cert-manager 1.21**, not 1.22, which was nine days old at the time. 1.21 is tested with
  Kubernetes 1.36 and supported until 1.23 is released.
- **External Secrets 3.0**, although it was eight days old: the project only supports its
  latest release.
