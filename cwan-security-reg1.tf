module "vpc_sec_region1" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  name = "${var.name}-${var.region1}-sec"

  cidr_block   = cidrsubnet(var.cidr["region1"], 8, local.infra_vpcs["region1"]["sec"].cidr_idx)
  deploy_igw   = true
  deploy_natgw = true

  connect_cwan     = true
  appliance_mode   = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  gwlb_service_name = module.gwlb_region1.endpoint_service.service_name
  routing_scenario  = 8

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : local.azs["region1"][0] },
    "corea-b" : { "idx" : 1, "zone" : local.azs["region1"][1] },
    "gwlbe-a" : { "idx" : 2, "zone" : local.azs["region1"][0] },
    "gwlbe-b" : { "idx" : 3, "zone" : local.azs["region1"][1] },
    "natgw-a" : { "idx" : 4, "zone" : local.azs["region1"][0] },
    "natgw-b" : { "idx" : 5, "zone" : local.azs["region1"][1] },
  }

  tags = {
    nfg = "security"
  }
}

module "vpc_fw_region1" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  name = "${var.name}-${var.region1}-fw"

  cidr_block           = cidrsubnet(var.cidr["region1"], 8, local.infra_vpcs["region1"]["fw"].cidr_idx)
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
    "gwlb-a" : { "idx" : 2, "zone" : local.azs["region1"][0] },
    "gwlb-b" : { "idx" : 3, "zone" : local.azs["region1"][1] },
    "mgmt-a" : { "idx" : 4, "zone" : local.azs["region1"][0] },
    "mgmt-b" : { "idx" : 5, "zone" : local.azs["region1"][1] },
    "fwprv-a" : { "idx" : 6, "zone" : local.azs["region1"][0] },
    "fwprv-b" : { "idx" : 7, "zone" : local.azs["region1"][1] },
    "fwpub-a" : { "idx" : 8, "zone" : local.azs["region1"][0] },
    "fwpub-b" : { "idx" : 9, "zone" : local.azs["region1"][1] },
  }

  tags = {
    segment = "mgmt"
  }
}


module "gwlb_region1" {
  source    = "github.com/PaloAltoNetworks/terraform-aws-swfw-modules//modules/gwlb?ref=v2.2.7"
  providers = { aws = aws.region1 }

  name   = "${var.name}-sec"
  vpc_id = module.vpc_fw_region1.vpc.id

  subnets = {
    for k, v in module.vpc_fw_region1.subnets : v.availability_zone => { id = v.id } if strcontains(k, "fwprv-")
  }

  health_check_protocol = "HTTP"
  health_check_port     = 80
  health_check_path     = "/unauth/php/health.php"
  healthy_threshold     = 2
  unhealthy_threshold   = 2
  deregistration_delay  = 0

  target_instances = {
    for k, v in module.fw_region1 : k => { id = v.instance.id }
  }
}

#region firewalls
module "fw_region1" {
  source    = "github.com/rweglarz/terraform-aws-swfw-modules//modules/vmseries?ref=fix-ec2-eip"
  providers = { aws = aws.region1 }

  for_each = local.fws["region1"]

  name             = "${var.name}-${var.region1}-${each.key}"
  vmseries_version = var.fw_version
  instance_type    = var.fw_instance_type
  ssh_key_name     = aws_key_pair.region1.key_name

  iam_instance_profile = aws_iam_instance_profile.fw.name

  bootstrap_options = join("\n", [
    for k, v in merge(
      var.bootstrap_options["common"],
      var.bootstrap_options["gwlb"],
      {
        dgname   = scm_folder.region1_gwlb.name
        hostname = "${var.region1}-${each.key}"
      },
    ) : "${k}=${v}"
  ])

  # mgmt-interface-swap: dataplane on device_index 0, mgmt on 1
  interfaces = {
    private = {
      device_index = 0
      subnet_id    = module.vpc_fw_region1.subnets["fwprv-${each.value}"].id
      security_group_ids = [
        module.vpc_fw_region1.security_group_ids.local_vpc,
        module.vpc_fw_region1.security_group_ids.outbound,
      ]
    }
    mgmt = {
      device_index     = 1
      subnet_id        = module.vpc_fw_region1.subnets["mgmt-${each.value}"].id
      create_public_ip = true
      security_group_ids = [
        module.vpc_fw_region1.security_group_ids.public_mgmt,
        module.vpc_fw_region1.security_group_ids.private,
        module.vpc_fw_region1.security_group_ids.outbound,
      ]
    }
    public = {
      device_index     = 2
      subnet_id        = module.vpc_fw_region1.subnets["fwpub-${each.value}"].id
      create_public_ip = true
      security_group_ids = [
        module.vpc_fw_region1.security_group_ids.outbound,
      ]
    }
  }
  depends_on = [
    scm_folder.region1_gwlb
  ]
}
#endregion



#region routing fw
resource "aws_route_table_association" "fw_region1_igw" {
  provider = aws.region1
  for_each = { for k, v in module.vpc_fw_region1.subnets : k => v if strcontains(k, "mgmt-") || strcontains(k, "fwpub-") }

  subnet_id      = each.value.id
  route_table_id = module.vpc_fw_region1.route_tables.dg_igw_prv_cwan
}

#endregion
