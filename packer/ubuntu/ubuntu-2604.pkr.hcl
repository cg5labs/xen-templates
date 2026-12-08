packer {
  required_plugins {
    xenserver = {
      version = ">= v0.7.4"
      source  = "github.com/vatesfr/xenserver"
    }
  }
}

# The ubuntu_version value determines what Ubuntu iso URL and sha256 hash we lookup. Updating
# this will allow a new version to be pulled in.
data "null" "ubuntu_version" {
  input = "26.04"
}

locals {
  timestamp            = regex_replace(timestamp(), "[- TZ:]", "")
  ubuntu_version       = data.null.ubuntu_version.output
  output_template_name = "ubuntu-${local.ubuntu_version}-amd64"
}

# TODO(ddelnano): Update this to use a local once https://github.com/hashicorp/packer/issues/11011
# is fixed.
#data "http" "ubuntu_sha_and_release" {
#  url = "https://releases.ubuntu.com/${data.null.ubuntu_version.output}/SHA256SUMS"
#}

#local "ubuntu_sha256" {
#  expression = regex("([A-Za-z0-9]+)[\\s\\*]+ubuntu-*server", data.http.ubuntu_sha_and_release.body)
#}

variable "remote_host" {
  type        = string
  description = "SSH host (IP or FQDN) of the primary hypervisor in the Xen pool; set with PKR_VAR_remote_host"
  sensitive   = true
  default     = null
}

variable "remote_password" {
  type        = string
  description = "SSH password for the primary hypervisor; set with PKR_VAR_remote_password"
  sensitive   = true
  default     = null
}

variable "remote_username" {
  type        = string
  description = "SSH username on the primary hypervisor in the Xen pool; set with PKR_VAR_remote_username"
  sensitive   = true
  default     = null
}

variable "sr_iso_name" {
  type        = string
  description = "The name of the SR packer will use to store the installation ISO"
  default     = ""
}

variable "sr_name" {
  type        = string
  description = "The name of the SR packer will use to create the VM"
  default     = ""
}

variable "ssh_username" {
  type        = string
  description = "SSH account created by the Ubuntu autoinstall configuration"
}

variable "ssh_password" {
  type        = string
  description = "SSH password for the autoinstall account; inject this at build time"
  sensitive   = true
}

source "xenserver-iso" "ubuntu-2604" {
  iso_checksum = "sha256:cc8a95cde20f6ced61a322420de00f10cc3c90ced545daa46cb9c1a117f1d927"
  iso_url      = "https://releases.ubuntu.com/${local.ubuntu_version}/ubuntu-${local.ubuntu_version}.1-live-server-amd64.iso"

  sr_name         = var.sr_name
  sr_iso_name     = var.sr_iso_name
  remote_host     = var.remote_host
  remote_password = var.remote_password
  remote_username = var.remote_username

  # Use XenServer's generic installer template as the build source. Packer
  # converts the installed VM into the output template unless this is skipped.
  clone_template    = "Other install media"
  vm_name           = local.output_template_name
  skip_set_template = false
  vm_description    = "Built at ${local.timestamp}"
  vm_memory         = 8192
  disk_size         = 10240
  vcpus_max         = 4
  vcpus_atstartup   = 4

  boot_command = [
    "c<wait5>",
    "set gfxpayload=keep<enter>",
    "linux /casper/vmlinuz autoinstall ---<enter>",
    "initrd /casper/initrd<enter>",
    "boot<enter>"
  ]
  cd_files = [
    "${path.root}/../http/ubuntu-2604/meta-data",
    "${path.root}/../http/ubuntu-2604/user-data"
  ]

  # The xenserver plugin needs to SSH in to the new VM, so we give it
  # the information to do so
  ssh_username           = var.ssh_username
  ssh_password           = var.ssh_password
  ssh_wait_timeout       = "60000s"
  ssh_handshake_attempts = 10000


  output_directory = null
  keep_vm          = "always"
}

build {
  sources = ["xenserver-iso.ubuntu-2604"]

  # Things to do on the new VM once it's past first reboot:

  # Wait for cloud-init to finish everything. We need to do this as a
  # packer provisioner to prevent packer-plugin-xenserver from shutting
  # the VM down before all cloud-init processing is complete.
  provisioner "shell" {
    environment_vars = ["PACKER_SSH_PASSWORD=${var.ssh_password}"]
    inline = [
      "printf '%s\\n' \"$PACKER_SSH_PASSWORD\" | sudo -S cloud-init status --wait",
      # Reset per-instance data so Xen clones process their own cloud-config.
      "printf '%s\\n' \"$PACKER_SSH_PASSWORD\" | sudo -S cloud-init clean --logs --seed",
      # Let each clone generate its own machine ID and DHCP client identifier.
      "printf '%s\\n' \"$PACKER_SSH_PASSWORD\" | sudo -S truncate -s 0 /etc/machine-id"
    ]
    valid_exit_codes = [0, 2]
  }
}
