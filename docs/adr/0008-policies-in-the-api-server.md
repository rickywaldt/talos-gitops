# 0008: The API server enforces the policies, Kyverno does the rest

**Status:** accepted, 2026-12-27

Four of the five policies are a `ValidatingAdmissionPolicy`, the policy type built into
Kubernetes. The API server evaluates it itself.

Phase 0 showed why. Kyverno normally checks requests through a webhook. After a restart of
the cluster, new pods were refused until Kyverno was up, and Kyverno itself is made of
pods. The usual fixes are more copies of Kyverno, or allowing everything while it is down.

Kyverno still has three jobs:

- **Create:** it puts a default-deny NetworkPolicy in every application namespace, and puts
  it back when someone changes it. Kubernetes has nothing built in for this.
- **Test:** CI runs the good and bad examples in `policies/tests`, and checks everything in
  this repository against the policies before Argo CD sees it.
- **Report:** `kubectl get policyreport -A` shows which existing resources comply.

## Why not Kyverno's own ValidatingPolicy

It can generate a native policy too, and that was the first version. But Kyverno 1.20 then
leaves the policy out of its reports, because it does not put the required label
`reports.kyverno.io/enabled` on what it generates. The rules themselves are the same.

## Trade-offs

- **Platform namespaces have no default-deny yet.** They are listed in the policy. Each one
  first needs a rule for every connection it makes.
- **`kube-system` is excluded.** Cilium needs access to the node.
- **Debug containers** (`kubectl debug`) are not checked. The pod security level
  `restricted` on every namespace does limit their privileges.
- **There is no CPU limit rule** on purpose. A CPU limit slows a container down even when
  the node has nothing else to do.
- The links to ISO 27001 controls are my reading, not that of an auditor.
