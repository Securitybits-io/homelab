locals {
  ansible = {
    name        = "ansible"
    cpu_cores   = 2
    memory_mb   = 2048
    disk_size   = 40
    vlan_id     = 40
    mac_address = "00:50:56:b9:1e:9d"
    description = "Hashistack ansible Server"
  }
}

resource "proxmox_virtual_environment_vm" "ansible" {
  provider    = bpg-proxmox
  name        = local.ansible.name
  description = local.ansible.description
  node_name   = var.PVE_NODE
  started     = true
  tags        = [ "terraform","debian","hashistack" ]

  clone {
    vm_id = 9000
  }

  cpu {
    cores = local.ansible.cpu_cores
  }

  memory {
    dedicated = local.ansible.memory_mb
  }

  disk {
    datastore_id = var.STORAGE_POOL
    interface    = "scsi0"
    size         = local.ansible.disk_size
  }

  agent {
    enabled = true
    timeout = "5m"
  }

  network_device {
    bridge      = var.VM_BRIDGE
    mac_address = local.ansible.mac_address
    model       = "virtio"
    vlan_id     = local.ansible.vlan_id
  }
}
