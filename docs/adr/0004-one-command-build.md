# 0004: One command builds everything, through the iximiuz CLI

**Status:** accepted, 2026-12-26

The goal is that `terraform apply` builds the platform and `terraform destroy` removes
it. iximiuz Labs has no Terraform provider, and its nodes sit on a private network that
is not reachable from outside.

The build is therefore split in two:

1. `terraform/playground` runs on your own machine. A `terraform_data` resource calls
   `labctl` to create the VMs and the playground, and to remove them again.
2. `terraform/cluster` runs on `ops-01`, inside the network, started by the playground's
   init task. It uses the official Talos provider.

Alternatives considered:

- **Tunnel the Talos API to your own machine.** One configuration instead of two, but the
  tunnel has to stay open during every plan and apply.
- **Write a provider for iximiuz Labs.** Cleaner, but a project of its own.

Trade-offs:

- Terraform cannot see drift in the VMs. It only knows that the script ran.
- The state with the private keys of the cluster lives on `ops-01` and disappears with
  it. That suits a disposable lab. A permanent cluster needs an encrypted remote backend.
