module "vpc_region1" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  for_each = local.cwan_vpcs["region1"]

  name = "${var.name}-${var.region1}-${each.key}"

  cidr_block           = cidrsubnet(var.cidr["region1"], 8, each.value.cidr_idx)
  mgmt_ips             = each.value.vm == "jumphost" ? [for e in var.mgmt_ips : e.cidr] : []
  deploy_igw           = true
  enable_dns_hostnames = true

  routing_scenario = each.key == "mgmt" ? null : 6

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : local.azs["region1"][0] },
    "workload-a" : { "idx" : 1, "zone" : local.azs["region1"][0] },
  }


  tags = {
    segment = each.value.segment
  }
}

resource "aws_route_table_association" "region1_mgmt" {
  provider = aws.region1

  subnet_id      = module.vpc_region1["mgmt"].subnets["workload-a"].id
  route_table_id = module.vpc_region1["mgmt"].route_tables.dg_cwan_mgmt_igw
}



module "vpc_region2" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region2 }

  for_each = local.cwan_vpcs["region2"]

  name = "${var.name}-${var.region2}-${each.key}"

  cidr_block           = cidrsubnet(var.cidr["region2"], 8, each.value.cidr_idx)
  mgmt_ips             = each.value.vm == "jumphost" ? [for e in var.mgmt_ips : e.cidr] : []
  deploy_igw           = true
  enable_dns_hostnames = true

  routing_scenario = each.key == "mgmt" ? null : 6

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : local.azs["region2"][0] },
    "workload-a" : { "idx" : 1, "zone" : local.azs["region2"][0] },
  }


  tags = {
    segment = each.value.segment
  }
}

resource "aws_route_table_association" "region2_mgmt" {
  provider = aws.region2

  subnet_id      = module.vpc_region2["mgmt"].subnets["workload-a"].id
  route_table_id = module.vpc_region2["mgmt"].route_tables.dg_cwan_mgmt_igw
}



module "vpc_region3" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region3 }

  for_each = local.cwan_vpcs["region3"]

  name = "${var.name}-${var.region3}-${each.key}"

  cidr_block           = cidrsubnet(var.cidr["region3"], 8, each.value.cidr_idx)
  mgmt_ips             = each.value.vm == "jumphost" ? [for e in var.mgmt_ips : e.cidr] : []
  deploy_igw           = true
  enable_dns_hostnames = true

  routing_scenario = each.key == "mgmt" ? null : 6

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : local.azs["region3"][0] },
    "workload-a" : { "idx" : 1, "zone" : local.azs["region3"][0] },
  }


  tags = {
    segment = each.value.segment
  }
}
