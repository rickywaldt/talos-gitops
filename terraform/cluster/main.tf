# Runs on ops-01: turns three VMs in Talos maintenance mode into one cluster.
# The state of this configuration contains the private keys of the cluster.

terraform {
  required_version = ">= 1.11"
  required_providers {
    talos = {
      source  = "siderolabs/talos"
      version = "0.12.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

locals {
  versions = yamldecode(file("${path.module}/../../versions.yaml"))

  cluster_name = "talos-gitops"
  vip          = "172.16.0.10"
  endpoint     = "https://${local.vip}:6443"
  nodes = {
    node-01 = "172.16.0.11"
    node-02 = "172.16.0.12"
    node-03 = "172.16.0.13"
  }
  installer = "factory.talos.dev/metal-installer/${local.versions.talos_schematic}:${local.versions.talos}"
}

resource "talos_machine_secrets" "this" {
  # The contract the cluster was created with. Do not bump it for an upgrade.
  talos_version = "v1.14"
}

data "talos_machine_configuration" "node" {
  for_each = local.nodes

  cluster_name       = local.cluster_name
  cluster_endpoint   = local.endpoint
  machine_type       = "controlplane"
  machine_secrets    = talos_machine_secrets.this.machine_secrets
  talos_version      = "v1.14"
  kubernetes_version = local.versions.kubernetes

  config_patches = [
    templatefile("${path.module}/patches/node.yaml.tftpl", {
      hostname  = each.key
      vip       = local.vip
      installer = local.installer
    }),
    # Nodes cannot become Ready without a network, and Argo CD cannot start before they
    # are. Talos therefore applies the rendered Cilium manifest once, at bootstrap.
    # Talos never updates it afterwards; from phase 2 on that is Argo CD's job.
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = "cilium"
      manifest   = file("${path.module}/../../rendered/cilium/cilium.yaml")
    }),
    # Cilium only looks for these definitions when it starts.
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = "cilium-gateway-api"
      manifest   = file("${path.module}/../../rendered/cilium/gateway-api.yaml")
    }),
  ]
}

# Generated from the cluster secrets and never written to the state.
ephemeral "talos_cluster_kubeconfig" "drain" {
  cluster_name    = local.cluster_name
  endpoint        = local.endpoint
  machine_secrets = talos_machine_secrets.this.machine_secrets
}

# Three separate resources instead of for_each: depends_on chains them, so that an
# upgrade never takes two etcd members down at once.
resource "talos_machine" "node_01" {
  node                            = local.nodes["node-01"]
  client_configuration            = talos_machine_secrets.this.client_configuration
  machine_configuration           = data.talos_machine_configuration.node["node-01"].machine_configuration
  image                           = local.installer
  kubeconfig_wo                   = ephemeral.talos_cluster_kubeconfig.drain.kubeconfig_raw
  ignore_kubernetes_upgrade_drift = true
}

resource "talos_machine" "node_02" {
  depends_on = [talos_machine.node_01]

  node                            = local.nodes["node-02"]
  client_configuration            = talos_machine_secrets.this.client_configuration
  machine_configuration           = data.talos_machine_configuration.node["node-02"].machine_configuration
  image                           = local.installer
  kubeconfig_wo                   = ephemeral.talos_cluster_kubeconfig.drain.kubeconfig_raw
  ignore_kubernetes_upgrade_drift = true
}

resource "talos_machine" "node_03" {
  depends_on = [talos_machine.node_02]

  node                            = local.nodes["node-03"]
  client_configuration            = talos_machine_secrets.this.client_configuration
  machine_configuration           = data.talos_machine_configuration.node["node-03"].machine_configuration
  image                           = local.installer
  kubeconfig_wo                   = ephemeral.talos_cluster_kubeconfig.drain.kubeconfig_raw
  ignore_kubernetes_upgrade_drift = true
}

# Bootstraps etcd on node-01 and owns Kubernetes upgrades.
resource "talos_cluster" "this" {
  depends_on = [talos_machine.node_03]

  node                 = local.nodes["node-01"]
  control_plane_nodes  = values(local.nodes)
  client_configuration = talos_machine_secrets.this.client_configuration
  kubernetes_version   = local.versions.kubernetes
}

resource "talos_cluster_kubeconfig" "this" {
  depends_on = [talos_cluster.this]

  node                 = local.nodes["node-01"]
  client_configuration = talos_machine_secrets.this.client_configuration
}

data "talos_client_configuration" "this" {
  cluster_name         = local.cluster_name
  client_configuration = talos_machine_secrets.this.client_configuration
  # Not the VIP: it depends on etcd, and you need this access most when etcd is down.
  endpoints = values(local.nodes)
  nodes     = values(local.nodes)
}

resource "local_sensitive_file" "kubeconfig" {
  content         = talos_cluster_kubeconfig.this.kubeconfig_raw
  filename        = "${path.module}/../../_out/kubeconfig"
  file_permission = "0600"
}

resource "local_sensitive_file" "talosconfig" {
  content         = data.talos_client_configuration.this.talos_config
  filename        = "${path.module}/../../_out/talosconfig"
  file_permission = "0600"
}
