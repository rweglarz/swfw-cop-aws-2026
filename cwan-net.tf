module "vpc_region1" {
  source    = "../modules/vpc"
  providers = { aws = aws.region1 }

  for_each = local.vpcs.region1

  name = "${var.name}-${var.region1}-${each.key}"

  cidr_block           = each.value.cidr
  deploy_igw           = true
  enable_dns_hostnames = true

  routing_scenario = try(each.value.routing_scenario, 6)

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = {
    "corea-a" : { "idx" : 0, "zone" : data.aws_availability_zones.region1.names[0] },
    "workload-a" : { "idx" : 1, "zone" : data.aws_availability_zones.region1.names[0] },
  }


  tags = {
    segment = each.value.segment
  }
}

# resource "aws_route" "region1_cwan" {
#   provider = aws.region1
#   for_each = local.vpcs.region1

#   route_table_id         = module.vpc_region1[each.key].vpc.main_route_table_id
#   destination_cidr_block = "10.0.0.0/8"
#   core_network_arn       = aws_networkmanager_core_network.this.arn

#   depends_on = [
#     module.vpc_region1
#   ]
# }
