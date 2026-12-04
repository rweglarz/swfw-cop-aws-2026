locals {
  dc_cidr  = var.cidr["dc"]
  dc_fw_ip = cidrhost(module.vpc_dc.subnets["fw-a"].cidr_block, 10)
  dc_h_ip  = cidrhost(module.vpc_dc.subnets["workload-a"].cidr_block, 10)

  dc_vpn_peers = merge(
    { for k, v in local.conn_fws.region1 : "region1-conn-${k}" => merge(v, {
      public_ip = module.conn_fw_region1[k].public_ips["public"]
      ike_id    = local.conn_fw_public_ip.region1[k]
      asn       = local.asn.conn_fw["region1"]
    }) },
    { for k, v in local.conn_fws.region2 : "region2-conn-${k}" => merge(v, {
      public_ip = module.conn_fw_region2[k].public_ips["public"]
      ike_id    = local.conn_fw_public_ip.region2[k]
      asn       = local.asn.conn_fw["region2"]
    }) },
  )

  # /30 per tunnel: peer (firewall) .1, dc .2
  dc_tunnels = { for k, v in local.dc_vpn_peers : k => {
    peer_ip         = v.public_ip
    peer_id         = v.ike_id
    if_id           = 10 + v.vpn_idx
    peer_bgp_ip     = cidrhost(cidrsubnet("169.254.10.0/24", 6, v.vpn_idx), 1)
    bgp_source_ip   = cidrhost(cidrsubnet("169.254.10.0/24", 6, v.vpn_idx), 2)
    peer_remote_asn = v.asn
  } }
}

resource "random_id" "vpn_psk" {
  byte_length = 16
}


module "vpc_dc" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  name = "${var.name}-dc"

  cidr_block           = local.dc_cidr
  mgmt_ips             = [for e in var.mgmt_ips : e.cidr]
  deploy_igw           = true
  enable_dns_hostnames = true

  subnets = {
    "fw-a" : { "idx" : 0, "zone" : local.azs["region1"][0], "subnet_mask_length" : 24 },
    "workload-a" : { "idx" : 1, "zone" : local.azs["region1"][0], "subnet_mask_length" : 24 },
  }
}

resource "aws_route_table_association" "dc_fw" {
  provider = aws.region1

  subnet_id      = module.vpc_dc.subnets["fw-a"].id
  route_table_id = module.vpc_dc.route_tables.dg_igw
}

# workload (dc-h): everything via dc-fw, internet is nat'ed on dc-fw
resource "aws_route_table" "dc_h" {
  provider = aws.region1

  vpc_id = module.vpc_dc.vpc.id

  tags = {
    Name = "${var.name}-dc-h"
  }
}

resource "aws_route" "dc_h_dg" {
  provider = aws.region1

  route_table_id         = aws_route_table.dc_h.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = module.dc_fw.network_interface_id
}

resource "aws_route_table_association" "dc_h" {
  provider = aws.region1

  subnet_id      = module.vpc_dc.subnets["workload-a"].id
  route_table_id = aws_route_table.dc_h.id
}

resource "aws_security_group" "dc_vpn" {
  provider = aws.region1

  vpc_id      = module.vpc_dc.vpc.id
  name        = "${var.name}-dc-vpn"
  description = "ike and nat-t from the vpn peers"

  tags = {
    Name = "${var.name}-dc-vpn"
  }
}

resource "aws_vpc_security_group_ingress_rule" "dc_vpn" {
  provider = aws.region1
  for_each = merge([
    for k, v in local.dc_vpn_peers : { for p in ["500", "4500"] : "${k}-${p}" => { ip = v.public_ip, port = p } }
  ]...)

  security_group_id = aws_security_group.dc_vpn.id
  ip_protocol       = "udp"
  from_port         = each.value.port
  to_port           = each.value.port
  cidr_ipv4         = "${each.value.ip}/32"
}

resource "aws_eip" "dc" {
  provider = aws.region1

  tags = {
    Name = "${var.name}-dc"
  }
}

resource "aws_eip_association" "dc" {
  provider = aws.region1

  allocation_id = aws_eip.dc.id
  instance_id   = module.dc_fw.id
}


data "cloudinit_config" "dc_fw" {
  gzip          = false
  base64_encode = false

  part {
    filename     = "init.cfg"
    content_type = "text/cloud-config"
    content = jsonencode({
      hostname         = "dc-fw"
      manage_etc_hosts = true
      write_files = [
        {
          path = "/etc/bird/bird.conf"
          content = templatefile("${path.module}/init/dc_bird.conf.tfpl", {
            router_id = local.dc_fw_ip
            local_asn = local.asn.dc
            dc_nets   = [local.dc_cidr]
            dc_gw     = cidrhost(module.vpc_dc.subnets["fw-a"].cidr_block, 1)
            tunnels   = local.dc_tunnels
          })
        },
        {
          path = "/etc/swanctl/swanctl.conf"
          content = templatefile("${path.module}/init/swanctl.conf.tfpl", {
            local_ip = local.dc_fw_ip
            local_id = aws_eip.dc.public_ip
            vpn_psk  = random_id.vpn_psk.hex
            tunnels  = local.dc_tunnels
          })
        },
        {
          path = "/etc/nftables.conf"
          content = templatefile("${path.module}/init/dc_nftables.conf.tfpl", {
            workload_cidr = module.vpc_dc.subnets["workload-a"].cidr_block
          })
        },
        {
          path = "/var/lib/cloud/scripts/per-boot/dc.sh"
          content = templatefile("${path.module}/init/dc.sh.tfpl", {
            tunnels = local.dc_tunnels
          })
          permissions = "0744"
        },
      ]
      packages = [
        "bird2",
        "fping",
        "net-tools",
        "nftables",
        "strongswan-charon",
        "strongswan-swanctl",
        "tcpdump",
      ]
    })
  }
}

module "dc_fw" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region1 }

  name = "${var.name}-dc-fw"

  subnet_id  = module.vpc_dc.subnets["fw-a"].id
  private_ip = local.dc_fw_ip
  user_data  = data.cloudinit_config.dc_fw.rendered

  associate_public_ip = false
  source_dest_check   = false

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_dc.security_group_ids.public_mgmt,
    module.vpc_dc.security_group_ids.private,
    module.vpc_dc.security_group_ids.outbound,
    aws_security_group.dc_vpn.id,
  ]
}

module "dc_h" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region1 }

  name = "${var.name}-dc-h"

  subnet_id  = module.vpc_dc.subnets["workload-a"].id
  private_ip = local.dc_h_ip
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "dc-h"
    manage_etc_hosts = true
  })}"

  associate_public_ip = false

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_dc.security_group_ids.private,
    module.vpc_dc.security_group_ids.outbound,
  ]
}
