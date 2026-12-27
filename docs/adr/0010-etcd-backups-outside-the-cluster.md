# 0010: etcd backups are made from outside the cluster

**Status:** accepted, 2026-12-27

`ops-01` saves a snapshot of etcd every hour and keeps the last 48. A CronJob in the cluster
would be the usual choice, but it depends on what it has to protect. The same goes for
storing the files on a volume in the cluster.

Almost everything can be rebuilt from Git without a backup. The snapshot matters for what is
not in Git: the key of the certificate authority and the generated passwords.

## A snapshot alone is not enough

Talos encrypts Secrets before they reach etcd. The key is in the machine secrets, which are
in the Terraform state on `ops-01`. Without that file, a restored cluster cannot read its own
Secrets. A real setup has to store both somewhere else, encrypted and separate from each
other.

## Trade-offs

- **`ops-01` is a single machine.** If it is lost, so are the backups and the Terraform state.
- **Nobody is warned when a backup fails.** The smoke test checks it, but only when it runs.
- **Volumes are not in the backup.** Metrics and logs are lost when a node is wiped.
