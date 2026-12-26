# 0001: Three combined nodes

**Status:** accepted, 2026-12-26

A playground allows 5 machines, 10 vCPU and 16 GiB in total. Three nodes that are
both control plane and worker give etcd a real quorum within that budget.
Dedicated workers would leave too little memory for the platform.

Trade-off: workloads share memory with the API server and etcd. Resource limits
are therefore mandatory, enforced by policy.
