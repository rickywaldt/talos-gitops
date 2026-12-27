# Phase 3: certificates, secrets and access

Tested on 2026-12-26 on three Talos nodes. `ops/smoke-test.sh` runs after every build. For
the other tests, a probe on `ops-01` requested https://demo.talos.internal four times per
second, checking the certificate each time.

| Test | Result |
| --- | --- |
| Unattended build from scratch | 7 min 2 s, all applications `Synced` and `Healthy`, all smoke tests pass |
| Existing phase 2 cluster switched to this version | All applications in place within a minute, without any action |
| Certificate of the gateway renewed | New certificate in use, no failed request |
| CA renewed | Key unchanged, clients still trust it, no failed request |
| Password of the cache replaced | Works after restarting both parts |
| Route from a namespace without the label | Refused: `NotAllowedByListeners` |
| Platform resources in the `apps` project | Refused by Argo CD |
| Power cut on the node that holds the address | Website back after 15 s on another node |

## What the tests uncovered

- **Two caches at once.** During an update, the old and new cache briefly ran next to each
  other with different data. The cache now stops before its replacement starts.

## Watch out for

- **Switching an existing cluster interrupts some traffic.** Cilium restarts with new
  settings. A probe inside the cluster had 9 failed requests, spread over 14 s.
- **The cache is a single copy without storage.** If its node fails, the website stays up,
  but the cache is gone until the node is back or Kubernetes moves it, after about five
  minutes.
- **The browser shows the certificate of iximiuz**, not ours, because the playground page
  sits in between. Use `curl -v https://demo.talos.internal` on `ops-01` to see ours.

## Not tested yet

- [ ] The **Demo app** tab in the browser. The smoke test makes the same request from inside
  the playground.
- [ ] `terraform apply` with the real `labctl` for this phase. The build above used the same
  setup script and the same machines, created through the iximiuz API.
