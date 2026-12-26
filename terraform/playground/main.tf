# Entry point, run on your own machine: creates the VMs and the playground on iximiuz
# Labs and waits until ops-01 has built the cluster with terraform/cluster.
#
# iximiuz Labs has no Terraform provider, so this wraps its CLI. The consequence is that
# Terraform cannot see drift in the VMs: docs/adr/0004-one-command-build.md

terraform {
  required_version = ">= 1.11"
}

variable "name" {
  description = "Name of the playground."
  type        = string
  default     = "talos-gitops"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,30}$", var.name))
    error_message = "Use 3 to 31 lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "repo_url" {
  description = "Public repository that ops-01 clones."
  type        = string
  default     = "https://github.com/rickywaldt/talos-gitops"

  validation {
    condition     = can(regex("^https://[A-Za-z0-9./_-]+$", var.repo_url))
    error_message = "Use a plain https URL without credentials."
  }
}

variable "git_ref" {
  description = "Branch or tag to build from."
  type        = string
  default     = "main"

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9./_-]*$", var.git_ref))
    error_message = "Use a plain branch or tag name."
  }
}

resource "terraform_data" "playground" {
  # Changing any of these rebuilds everything from scratch.
  input = {
    scripts  = abspath("${path.module}/../../playground")
    name     = var.name
    repo_url = var.repo_url
    git_ref  = var.git_ref
  }
  triggers_replace = [var.name, var.repo_url, var.git_ref]

  provisioner "local-exec" {
    command = "${self.input.scripts}/up.sh"
    environment = {
      NAME     = self.input.name
      REPO_URL = self.input.repo_url
      GIT_REF  = self.input.git_ref
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = "${self.input.scripts}/down.sh"
  }
}
