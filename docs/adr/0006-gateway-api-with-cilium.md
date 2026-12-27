# 0006: Cilium provides the entrance, through Gateway API

**Status:** accepted, 2026-12-26

Traffic from outside enters through one Gateway on 172.16.0.20. Cilium implements it, so
there is no separate ingress controller and no MetalLB. Applications only bring an
HTTPRoute. The platform owns the address, the ports and the certificate.

Only namespaces with the label `gateway-access: "true"` can attach a route.

## The Gateway API definitions ship together with Cilium

Cilium looks for these definitions once, when its operator starts. If they are missing, it
turns Gateway API off until someone restarts it. They are therefore part of:

- **the bootstrap:** Talos applies them next to the Cilium manifest;
- **the `cilium` application:** Argo CD applies definitions before it updates the operator.

Their version follows Cilium, not the newest release. Cilium 1.20.6 is built with 1.6.3.

## Trade-offs

- Announcing addresses on the local network (layer 2) is still beta in Cilium. One node at a
  time receives all traffic. On a network with BGP routers, BGP is the better choice.
- The definitions add 1 MB to the machine configuration of every node.
- One wildcard certificate covers all applications. Anyone who can read Secrets in the
  `gateway` namespace can impersonate each of them.
