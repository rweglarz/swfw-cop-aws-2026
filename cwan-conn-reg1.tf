module "vpc_conn_region1" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  name = "${var.name}-${var.region1}-conn"

  cidr_block           = cidrsubnet(var.cidr["region1"], 8, local.infra_vpcs["region1"]["conn"].cidr_idx)
  mgmt_ips             = [for e in var.mgmt_ips : e.cidr]
  deploy_igw           = true
  deploy_natgw         = false
  enable_dns_hostnames = true

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : local.azs["region1"][0] },
    "corea-b" : { "idx" : 1, "zone" : local.azs["region1"][1] },
    "mgmt-a" : { "idx" : 2, "zone" : local.azs["region1"][0] },
    "mgmt-b" : { "idx" : 3, "zone" : local.azs["region1"][1] },
    "fwpub-a" : { "idx" : 4, "zone" : local.azs["region1"][0] },
    "fwpub-b" : { "idx" : 5, "zone" : local.azs["region1"][1] },
    "fwprv-a" : { "idx" : 6, "zone" : local.azs["region1"][0] },
    "fwprv-b" : { "idx" : 7, "zone" : local.azs["region1"][1] },
  }

  tags = {
    segment = local.infra_vpcs["region1"]["conn"].segment
  }
}


#region firewalls
module "conn_fw_region1" {
  source    = "github.com/rweglarz/terraform-aws-swfw-modules//modules/vmseries?ref=fix-ec2-eip"
  providers = { aws = aws.region1 }

  for_each = local.conn_fws["region1"]

  name             = "${var.name}-${var.region1}-conn-${each.key}"
  vmseries_version = var.fw_version
  instance_type    = var.fw_instance_type
  ssh_key_name     = aws_key_pair.region1.key_name

  iam_instance_profile = aws_iam_instance_profile.fw.name

  bootstrap_options = join("\n", [
    for k, v in merge(
      var.bootstrap_options["common"],
      var.bootstrap_options["conn"],
      {
        dgname   = scm_folder.conn_fw["region1-${each.key}"].name
        hostname = "${var.region1}-conn-${each.key}"
      },
    ) : "${k}=${v}"
  ])

  interfaces = {
    mgmt = {
      device_index     = 0
      subnet_id        = module.vpc_conn_region1.subnets["mgmt-${each.value.az}"].id
      create_public_ip = true
      security_group_ids = [
        module.vpc_conn_region1.security_group_ids.public_mgmt,
        module.vpc_conn_region1.security_group_ids.private,
        module.vpc_conn_region1.security_group_ids.outbound,
      ]
    }
    public = {
      device_index     = 1
      subnet_id        = module.vpc_conn_region1.subnets["fwpub-${each.value.az}"].id
      create_public_ip = true
      private_ips      = [local.conn_fw_public_ip["region1"][each.key]]
      security_group_ids = [
        module.vpc_conn_region1.security_group_ids.outbound,
        aws_security_group.conn_region1_vpn.id,
      ]
    }
    private = {
      device_index = 2
      subnet_id    = module.vpc_conn_region1.subnets["fwprv-${each.value.az}"].id
      private_ips  = [local.conn_fw_private_ip["region1"][each.key]]
      security_group_ids = [
        module.vpc_conn_region1.security_group_ids.private,
        module.vpc_conn_region1.security_group_ids.outbound,
      ]
    }
  }
  depends_on = [
    scm_folder.conn_fw
  ]
}
#endregion


#region cloud wan connect - no gre, bgp
resource "aws_networkmanager_connect_attachment" "conn_region1" {
  core_network_id         = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  transport_attachment_id = module.vpc_conn_region1.core_network_attachment_id
  edge_location           = var.region1

  options {
    protocol = "NO_ENCAP"
  }

  tags = {
    Name    = "${var.name}-${var.region1}-conn"
    segment = local.infra_vpcs["region1"]["conn"].segment
  }
}

resource "aws_networkmanager_connect_peer" "conn_region1" {
  for_each = local.conn_fws["region1"]

  connect_attachment_id = aws_networkmanager_connect_attachment.conn_region1.id
  peer_address          = local.conn_fw_private_ip["region1"][each.key]
  subnet_arn            = module.vpc_conn_region1.subnets["fwprv-${each.value.az}"].arn

  bgp_options {
    peer_asn = local.asn.conn_fw["region1"]
  }

  tags = {
    Name = "${var.name}-${var.region1}-conn-${each.key}"
  }
}
#endregion


#region vpn to dc
resource "aws_security_group" "conn_region1_vpn" {
  provider = aws.region1

  vpc_id      = module.vpc_conn_region1.vpc.id
  name        = "${var.name}-${var.region1}-conn-vpn"
  description = "ike and nat-t from the dc"

  tags = {
    Name = "${var.name}-${var.region1}-conn-vpn"
  }
}

resource "aws_vpc_security_group_ingress_rule" "conn_region1_vpn" {
  provider = aws.region1
  for_each = toset(["500", "4500"])

  security_group_id = aws_security_group.conn_region1_vpn.id
  ip_protocol       = "udp"
  from_port         = each.key
  to_port           = each.key
  cidr_ipv4         = "${aws_eip.dc.public_ip}/32"
}
#endregion


#region routing
resource "aws_route_table_association" "conn_region1_mgmt" {
  provider = aws.region1
  for_each = { for k, v in module.vpc_conn_region1.subnets : k => v if strcontains(k, "mgmt-") }

  subnet_id      = each.value.id
  route_table_id = module.vpc_conn_region1.route_tables.dg_igw_prv_cwan
}

resource "aws_route_table_association" "conn_region1_fwpub" {
  provider = aws.region1
  for_each = { for k, v in module.vpc_conn_region1.subnets : k => v if strcontains(k, "fwpub-") }

  subnet_id      = each.value.id
  route_table_id = module.vpc_conn_region1.route_tables.dg_igw
}

resource "aws_route_table_association" "conn_region1_fwprv" {
  provider = aws.region1
  for_each = { for k, v in module.vpc_conn_region1.subnets : k => v if strcontains(k, "fwprv-") }

  subnet_id      = each.value.id
  route_table_id = module.vpc_conn_region1.route_tables.dg_cwan
}
#endregion
