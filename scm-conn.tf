resource "scm_snippet" "conn" {
  name        = "${var.name}-conn"
  description = "logical router, interfaces and zones for connectivity (vpn) vm-series"
}

resource "scm_folder" "region1_conn" {
  name        = "${var.name}-${var.region1}-conn"
  parent      = scm_folder.this.name
  description = "${var.region1}-conn"

  snippets = [
    scm_snippet.conn.name,
  ]
}

resource "scm_folder" "region2_conn" {
  name        = "${var.name}-${var.region2}-conn"
  parent      = scm_folder.this.name
  description = "${var.region2}-conn"

  snippets = [
    scm_snippet.conn.name,
  ]
}


resource "scm_interface_management_profile" "conn_ping" {
  snippet = scm_snippet.conn.name
  name    = "ping"

  ping = true
}

resource "scm_ethernet_interface" "conn_public" {
  snippet       = scm_snippet.conn.name
  name          = "$ethernet1_1"
  default_value = "ethernet1/1"
  comment       = "public - vpn to on-prem"

  layer3 = {
    dhcp_client = {
      enable               = true
      create_default_route = true
    }
  }
}

resource "scm_ethernet_interface" "conn_private" {
  snippet       = scm_snippet.conn.name
  name          = "$ethernet1_2"
  default_value = "ethernet1/2"
  comment       = "private - cloud wan connect peer"

  layer3 = {
    interface_management_profile = scm_interface_management_profile.conn_ping.name
    dhcp_client = {
      enable               = true
      create_default_route = false
    }
  }
}

resource "scm_zone" "conn_public" {
  snippet = scm_snippet.conn.name
  name    = "public"

  network = {
    layer3 = [
      scm_ethernet_interface.conn_public.name,
    ]
  }
}

resource "scm_zone" "conn_private" {
  snippet = scm_snippet.conn.name
  name    = "private"

  network = {
    layer3 = [
      scm_ethernet_interface.conn_private.name,
    ]
  }
}

#region folders and variables
locals {
  conn_region_folders = {
    region1 = scm_folder.region1_conn.name
    region2 = scm_folder.region2_conn.name
  }
  conn_connect_peers = {
    region1 = aws_networkmanager_connect_peer.conn_region1
    region2 = aws_networkmanager_connect_peer.conn_region2
  }
  conn_fw_all = merge([
    for r, fws in local.conn_fws : {
      for k, v in fws : "${r}-${k}" => merge(v, { region = r, fw = k })
    }
  ]...)

  # placeholders values
  conn_snippet_variables = {
    "$fw_asn"        = { type  = "as-number", value = "64500" }
    "$cwan_asn"      = { type  = "as-number", value = "65401" }
    "$router_id"     = { type = "ip-netmask", value = "192.0.2.1" }
    "$tunnel_dc_ip"  = { type = "ip-netmask", value = "169.254.10.1/30" }
    "$dc_bgp_ip"     = { type = "ip-netmask", value = "169.254.10.2" }
    "$cwan_bgp_ip_1" = { type = "ip-netmask", value = "192.0.2.11" }
    "$cwan_bgp_ip_2" = { type = "ip-netmask", value = "192.0.2.12" }
    "$prv_nh"        = { type = "ip-netmask", value = "192.0.2.254" }
  }
  conn_region_variables = merge([
    for r, f in local.conn_region_folders : {
      "${r}-fw_asn"   = { folder = f, name = "$fw_asn", type = "as-number", value = tostring(local.asn.conn_fw[r]) }
      "${r}-cwan_asn" = { folder = f, name = "$cwan_asn", type = "as-number", value = tostring(local.asn.cwan[r]) }
    }
  ]...)
  conn_fw_variables = merge([
    for k, v in local.conn_fw_all : {
      "${k}-router_id"    = { fw_key = k, name = "$router_id", type = "ip-netmask", value = local.conn_fw_private_ip[v.region][v.fw] }
      "${k}-tunnel_dc_ip" = { fw_key = k, name = "$tunnel_dc_ip", type = "ip-netmask", value = "${local.dc_tunnels["${v.region}-conn-${v.fw}"].peer_bgp_ip}/30" }
      "${k}-dc_bgp_ip"    = { fw_key = k, name = "$dc_bgp_ip", type = "ip-netmask", value = local.dc_tunnels["${v.region}-conn-${v.fw}"].bgp_source_ip }
      "${k}-cwan_bgp_ip_1" = { fw_key = k, name = "$cwan_bgp_ip_1", type = "ip-netmask",
      value = local.conn_connect_peers[v.region][v.fw].configuration[0].bgp_configurations[0].core_network_address }
      "${k}-cwan_bgp_ip_2" = { fw_key = k, name = "$cwan_bgp_ip_2", type = "ip-netmask",
      value = local.conn_connect_peers[v.region][v.fw].configuration[0].bgp_configurations[1].core_network_address }
      "${k}-prv_nh" = {
        fw_key = k
        name   = "$prv_nh"
        type   = "ip-netmask"
        value  = cidrhost(local.conn_vpcs[v.region].subnets["fwprv-${v.az}"].cidr_block, 1)
      }
    }
  ]...)
}

resource "scm_folder" "conn_fw" {
  for_each = local.conn_fw_all

  name        = "${var.name}-${local.regions[each.value.region]}-conn-${each.value.fw}"
  parent      = local.conn_region_folders[each.value.region]
  description = "${each.value.region}-conn-${each.value.fw}"
}

resource "scm_variable" "conn_snippet" {
  for_each = local.conn_snippet_variables
  snippet  = scm_snippet.conn.name

  name        = each.key
  description = "placeholder, overridden on region/firewall folder"
  type        = each.value.type
  value       = each.value.value
}

resource "scm_variable" "conn_region" {
  for_each = local.conn_region_variables
  folder   = each.value.folder

  name  = each.value.name
  type  = each.value.type
  value = each.value.value

  depends_on = [scm_variable.conn_snippet]
}

resource "scm_variable" "conn_fw" {
  for_each = local.conn_fw_variables
  folder   = scm_folder.conn_fw[each.value.fw_key].name

  name  = each.value.name
  type  = each.value.type
  value = each.value.value

  depends_on = [scm_variable.conn_snippet]
}
#endregion


#region vpn to dc
resource "scm_ike_crypto_profile" "conn_dc" {
  snippet = scm_snippet.conn.name
  name    = "dc"

  encryption = ["aes-256-cbc"]
  hash       = ["sha256"]
  dh_group   = ["group14"]
  lifetime = {
    hours = 8
  }
}

resource "scm_ipsec_crypto_profile" "conn_dc" {
  snippet = scm_snippet.conn.name
  name    = "dc"

  esp = {
    encryption     = ["aes-256-cbc"]
    authentication = ["sha256"]
  }
  dh_group = "group14"
  lifetime = {
    hours = 1
  }
}

resource "scm_ike_gateway" "conn_dc" {
  snippet = scm_snippet.conn.name
  name    = "dc"

  authentication = {
    pre_shared_key = {
      key = random_id.vpn_psk.hex
    }
  }
  # no local id - firewall sends its interface ip, dc expects it (conn_fw_public_ip)
  local_address = {
    interface = scm_ethernet_interface.conn_public.name
  }
  peer_address = {
    ip = aws_eip.dc.public_ip
  }
  peer_id = {
    type = "ipaddr"
    id   = aws_eip.dc.public_ip
  }
  protocol = {
    version = "ikev2"
    ikev2 = {
      ike_crypto_profile = scm_ike_crypto_profile.conn_dc.name
      dpd = {
        enable = true
      }
    }
  }
  # both sides behind 1:1 nat (eip)
  protocol_common = {
    nat_traversal = {
      enable = true
    }
  }
}

resource "scm_tunnel_interface" "conn_dc" {
  snippet       = scm_snippet.conn.name
  name          = "$tunnel_1"
  default_value = "tunnel.1"
  comment       = "vpn to dc"

  interface_management_profile = scm_interface_management_profile.conn_ping.name
  ip = [
    { name = scm_variable.conn_snippet["$tunnel_dc_ip"].name },
  ]
}

resource "scm_ipsec_tunnel" "conn_dc" {
  snippet = scm_snippet.conn.name
  name    = "dc"

  anti_replay      = true
  tunnel_interface = scm_tunnel_interface.conn_dc.name
  auto_key = {
    ike_gateway          = [{ name = scm_ike_gateway.conn_dc.name }]
    ipsec_crypto_profile = scm_ipsec_crypto_profile.conn_dc.name
  }
}

resource "scm_zone" "conn_dc" {
  snippet = scm_snippet.conn.name
  name    = "dc"

  network = {
    layer3 = [
      scm_tunnel_interface.conn_dc.name,
    ]
  }
}
#endregion


#region routing
resource "scm_logical_router" "conn" {
  snippet = scm_snippet.conn.name
  name    = "default"

  vrf = [{
    name = "default"
    interface = [
      scm_ethernet_interface.conn_public.name,
      scm_ethernet_interface.conn_private.name,
      scm_tunnel_interface.conn_dc.name,
    ]

    routing_table = {
      ip = {
        static_route = [
          {
            name        = "rfc1918-10"
            destination = "10.0.0.0/8"
            interface   = scm_ethernet_interface.conn_private.name
            nexthop = {
              ip_address = scm_variable.conn_snippet["$prv_nh"].name
            }
          },
        ]
      }
    }

    bgp = {
      enable        = true
      router_id     = scm_variable.conn_snippet["$router_id"].name
      local_as      = scm_variable.conn_snippet["$fw_asn"].name
      install_route = true

      peer_group = [
        {
          name   = "dc"
          enable = true
          address_family = {
            ipv4 = "default"
          }
          type = {
            ebgp = {}
          }
          peer = [
            {
              name    = "dc-peer"
              enable  = true
              peer_as = tostring(local.asn.dc)
              peer_address = {
                ip = scm_variable.conn_snippet["$dc_bgp_ip"].name
              }
              local_address = {
                interface = scm_tunnel_interface.conn_dc.name
              }
            },
          ]
        },
        {
          name   = "cwan"
          enable = true
          address_family = {
            ipv4 = "default"
          }
          connection_options = {
            multihop = 2
          }
          type = {
            ebgp = {}
          }
          peer = [
            for i in [1, 2] : {
              name    = "cwan-${i}"
              enable  = true
              peer_as = scm_variable.conn_snippet["$cwan_asn"].name
              peer_address = {
                ip = scm_variable.conn_snippet["$cwan_bgp_ip_${i}"].name
              }
              local_address = {
                interface = scm_ethernet_interface.conn_private.name
              }
            }
          ]
        },
      ]
    }
  }]
}
#endregion


#region security rules
resource "scm_security_rule" "conn_bgp" {
  snippet = scm_snippet.conn.name

  name     = "bgp"
  position = "pre"
  action   = "allow"

  from        = [scm_zone.conn_dc.name, scm_zone.conn_private.name]
  to          = [scm_zone.conn_dc.name, scm_zone.conn_private.name]
  source      = ["any"]
  destination = ["any"]
  source_user = ["any"]
  application = ["bgp"]
  category    = ["any"]
  service     = ["application-default"]

  log_end = true
}
#endregion
