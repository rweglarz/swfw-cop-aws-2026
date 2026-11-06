resource "aws_ec2_transit_gateway" "this" {
  provider = aws.region1

  description                     = var.name
  default_route_table_association = "disable"
  default_route_table_propagation = "disable"
  amazon_side_asn                 = local.asn.tgw

  tags = {
    Name = var.name
  }
}

resource "aws_ec2_transit_gateway_route_table" "spoke" {
  provider = aws.region1

  transit_gateway_id = aws_ec2_transit_gateway.this.id
  tags = {
    Name = "${var.name}-tgw-spoke"
  }
}

resource "aws_ec2_transit_gateway_route_table" "shared" {
  provider = aws.region1

  transit_gateway_id = aws_ec2_transit_gateway.this.id
  tags = {
    Name = "${var.name}-tgw-shared"
  }
}

resource "aws_ec2_transit_gateway_route_table" "sec" {
  provider = aws.region1

  transit_gateway_id = aws_ec2_transit_gateway.this.id
  tags = {
    Name = "${var.name}-tgw-sec"
  }
}

locals {
  tgw_route_tables = {
    spoke  = aws_ec2_transit_gateway_route_table.spoke.id
    shared = aws_ec2_transit_gateway_route_table.shared.id
  }
  tgw_spokes = { for k, v in local.tgw_spoke_vpcs : k => v if v.tgw_rt == "spoke" }
  tgw_shared = { for k, v in local.tgw_spoke_vpcs : k => v if v.tgw_rt == "shared" }
}

resource "aws_ec2_transit_gateway_route" "spoke_dg" {
  provider = aws.region1

  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spoke.id
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = module.vpc_tgw_sec.transit_gateway_attachment_id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "shared_to_spoke" {
  provider = aws.region1
  for_each = local.tgw_shared

  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.spoke.id
  transit_gateway_attachment_id  = module.vpc_tgw[each.key].transit_gateway_attachment_id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "spoke_to_shared" {
  provider = aws.region1
  for_each = local.tgw_spokes

  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.shared.id
  transit_gateway_attachment_id  = module.vpc_tgw[each.key].transit_gateway_attachment_id
}

resource "aws_ec2_transit_gateway_route_table_propagation" "spoke_to_sec" {
  provider = aws.region1
  for_each = local.tgw_spokes

  transit_gateway_route_table_id = aws_ec2_transit_gateway_route_table.sec.id
  transit_gateway_attachment_id  = module.vpc_tgw[each.key].transit_gateway_attachment_id
}
