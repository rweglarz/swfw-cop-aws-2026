output "vms" {
  value = {
    "${var.region1}" = { for k, v in module.vms_region1 : k => v.id }
    "${var.region2}" = { for k, v in module.vms_region2 : k => v.id }
  }
}

output "jumphost" {
  value = {
    "${var.region1}" = { for k, v in module.vms_region1 : k => v.public_ip if v.public_ip != null }
    "${var.region2}" = { for k, v in module.vms_region2 : k => v.public_ip if v.public_ip != null }
  }
}

output "fws" {
  value = {
    "${var.region1}" = { for k, v in module.fw_region1 : k => {
        id         = v.instance.id
        mgmt       = v.interfaces["mgmt"].private_ip
        public_ips = v.public_ips
      }
    }
    "${var.region2}" = { for k, v in module.fw_region2 : k => {
        id         = v.instance.id
        mgmt       = v.interfaces["mgmt"].private_ip
        public_ips = v.public_ips
      }
    }
  }
}

output "vms_tgw" {
  value = { for k, v in module.vms_tgw : k => v.id }
}
