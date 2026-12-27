# Phase 4: policies and network isolation

Tested on 2026-12-27 on three Talos nodes. A probe on `ops-01` requested
https://demo.talos.internal about four times per second.

| Test | Result |
| --- | --- |
| Unattended build from scratch | 6 min 53 s, all applications `Synced` and `Healthy`, all smoke tests pass |
| Existing phase 3 cluster switched to this version | No failed request |
| Policies measured first, on the manifests of phase 3 | 8 violations, all in `argocd`, all fixed |
| Image from an unknown source, no resource settings, no owner | Refused |
| Kyverno completely down | Still refused; new pods start normally |
| New namespace | Closed within 1 s |
| Default-deny rule deleted or weakened | Restored within 5 s |
| Namespace created while Kyverno is down | Open until Kyverno is back, then closed |
| Frontend to Argo CD, Argo CD to the cache | Blocked, and visible in Hubble |
| Power cut on all three nodes at once | Website back after 73 s by itself, all policies in force |

See who was blocked, on `ops-01`:

```sh
kubectl -n kube-system port-forward svc/hubble-relay 4245:80 &
hubble observe --server localhost:4245 --namespace demo --verdict DROPPED
```

## What the tests uncovered

- **Nearly empty compliance reports.** The policies were enforced, but Kyverno left them out
  of its reports: [ADR 0008](../adr/0008-policies-in-the-api-server.md).
- **Argo CD did not start on a new cluster.** Its preparation step got 128 MiB, but copies a
  program that is larger than that. It worked on one cluster and failed on the next, so
  only the build from scratch found it. The limit is now 512 MiB.
- **6 MB of YAML for Kyverno.** More than half of it was for old policy kinds that Kyverno
  1.20 no longer runs. They are left out.
- **The Kyverno CLI ignores which kinds a native policy is for.** It judged Deployments by
  the rule for namespaces. `scripts/check-policies.sh` hands it the right kinds.

## Watch out for

- **A new image source needs a change in `policies/approved-images.yaml` first.** CI fails
  if you forget.
- **Switching on a policy does not touch what already runs.** It is refused at the next
  change. Look at the report first.

## Not tested yet

- [ ] `terraform apply` with the real `labctl` for this phase. The build above used the same
  setup script and the same machines, created through the iximiuz API.
