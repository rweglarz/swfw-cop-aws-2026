module "vpc_tgw_sec" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.0"
  providers = { aws = aws.region1 }

  name = "${var.name}-tgw-sec"

  cidr_block = cidrsubnet(var.cidr["tgw"], 8, local.tgw_infra_vpcs.sec.cidr_idx)
  deploy_igw = false

  connect_tgw                    = true
  tgw_appliance_mode             = false
  transit_gateway_id             = aws_ec2_transit_gateway.this.id
  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.sec.id

  subnets = {
    "tgwa-a" : { "idx" : 0, "zone" : local.azs["region1"][0] },
    "tgwa-b" : { "idx" : 1, "zone" : local.azs["region1"][1] },
    "gwlbe-a" : { "idx" : 2, "zone" : local.azs["region1"][0] },
    "gwlbe-b" : { "idx" : 3, "zone" : local.azs["region1"][1] },
  }
}


#region routing
locals {
  tgw_sec_subnets = {
    tgwa  = { for k, v in module.vpc_tgw_sec.subnets : v.availability_zone => v if strcontains(k, "tgwa-") }
    gwlbe = { for k, v in module.vpc_tgw_sec.subnets : v.availability_zone => v if strcontains(k, "gwlbe-") }
  }
}

resource "aws_vpc_endpoint" "tgw_sec_gwlbe" {
  provider = aws.region1
  for_each = local.tgw_sec_subnets.gwlbe

  vpc_id            = module.vpc_tgw_sec.vpc.id
  subnet_ids        = [each.value.id]
  service_name      = module.gwlb_region1.endpoint_service.service_name
  vpc_endpoint_type = "GatewayLoadBalancer"

  tags = {
    Name = "${var.name}-tgw-sec-gwlbe-${each.key}"
  }
  lifecycle { create_before_destroy = true }
}

# tgwa: everything from tgw goes to the gwlbe in the same az
resource "aws_route_table" "tgw_sec_tgwa" {
  provider = aws.region1
  for_each = local.tgw_sec_subnets.tgwa

  vpc_id = module.vpc_tgw_sec.vpc.id
  tags = {
    Name = "${var.name}-tgw-sec-tgwa-${each.key}"
  }
}

resource "aws_route" "tgw_sec_tgwa_dg" {
  provider = aws.region1
  for_each = local.tgw_sec_subnets.tgwa

  route_table_id         = aws_route_table.tgw_sec_tgwa[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = aws_vpc_endpoint.tgw_sec_gwlbe[each.key].id
}

resource "aws_route_table_association" "tgw_sec_tgwa" {
  provider = aws.region1
  for_each = local.tgw_sec_subnets.tgwa

  subnet_id      = each.value.id
  route_table_id = aws_route_table.tgw_sec_tgwa[each.key].id
}

# gwlbe: inspected traffic back to tgw, no default route (no egress yet)
resource "aws_route_table" "tgw_sec_gwlbe" {
  provider = aws.region1

  vpc_id = module.vpc_tgw_sec.vpc.id
  tags = {
    Name = "${var.name}-tgw-sec-gwlbe"
  }
}

resource "aws_route" "tgw_sec_gwlbe" {
  provider = aws.region1
  for_each = toset(["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"])

  route_table_id         = aws_route_table.tgw_sec_gwlbe.id
  destination_cidr_block = each.key
  transit_gateway_id     = aws_ec2_transit_gateway.this.id

  depends_on = [module.vpc_tgw_sec]
}

resource "aws_route_table_association" "tgw_sec_gwlbe" {
  provider = aws.region1
  for_each = local.tgw_sec_subnets.gwlbe

  subnet_id      = each.value.id
  route_table_id = aws_route_table.tgw_sec_gwlbe.id
}
#endregion
