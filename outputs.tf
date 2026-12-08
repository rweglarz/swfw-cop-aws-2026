output "vms" {
  value = {
    "${var.region1}" = { for k, v in module.vms_region1 : k => v.id }
    "${var.region2}" = { for k, v in module.vms_region2 : k => v.id }
    "${var.region3}" = { for k, v in module.vms_region3 : k => v.id }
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

output "conn_fws" {
  value = {
    for r, m in { (var.region1) = module.conn_fw_region1, (var.region2) = module.conn_fw_region2 } : r => {
      for k, v in m : k => {
        mgmt_public  = v.public_ips["mgmt"]
        mgmt_private = v.interfaces["mgmt"].private_ip
        vpn_public   = v.public_ips["public"]
        private_ip   = v.interfaces["private"].private_ip
      }
    }
  }
}

output "dc" {
  value = {
    fw_public_ip  = aws_eip.dc.public_ip
    fw_private_ip = local.dc_fw_ip
    h_private_ip  = local.dc_h_ip
    tunnels       = { for k, v in local.dc_tunnels : k => "${v.bgp_source_ip} -> ${v.peer_bgp_ip} (as ${v.peer_remote_asn})" }
  }
}

output "web" {
  value = {
    url   = "https://${aws_lb.web.dns_name}/"
    test  = "curl --cacert certs/ca.crt https://${aws_lb.web.dns_name}/"
    vms   = { for k, v in module.vms_web : k => v.id }
    gwlbe = { for k, v in aws_vpc_endpoint.web_gwlbe : k => v.id }
    # certs/alb.enc.key, certs/backend.enc.key
    key_passphrase = random_string.web_key_passphrase.result
  }
}
