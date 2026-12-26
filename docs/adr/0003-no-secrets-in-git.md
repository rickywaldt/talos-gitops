# 0003: No secrets in Git, not even encrypted

**Status:** accepted, 2026-12-26

Argo CD reads rendered manifests from a public repository. By default the Cilium
chart generates a CA and writes its private key into the rendered output. It also
does so with new values on every render, which makes diffs useless.

Setting `hubble.tls.auto.method: cronJob` moves generation into the cluster. The
render then contains no Secret objects and is identical on every run. Every
chart added later has to meet both conditions.
