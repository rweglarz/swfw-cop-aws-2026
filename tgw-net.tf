module "vpc_tgw" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.0"
  providers = { aws = aws.region1 }

  for_each = local.tgw_spoke_vpcs

  name = "${var.name}-tgw-${each.key}"

  cidr_block           = cidrsubnet(var.cidr["tgw"], 8, each.value.cidr_idx)
  deploy_igw           = true
  enable_dns_hostnames = true

  routing_scenario = 1

  connect_tgw                    = true
  transit_gateway_id             = aws_ec2_transit_gateway.this.id
  transit_gateway_route_table_id = local.tgw_route_tables[each.value.tgw_rt]

  subnets = {
    "tgwa-a" : { "idx" : 0, "zone" : local.azs["region1"][0] },
    "tgwa-b" : { "idx" : 1, "zone" : local.azs["region1"][1] },
    "workload-a" : { "idx" : 2, "zone" : local.azs["region1"][0] },
    "workload-b" : { "idx" : 3, "zone" : local.azs["region1"][1] },
  }
}
