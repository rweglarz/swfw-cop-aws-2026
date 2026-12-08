locals {
  ssm_services = ["ssm", "ssmmessages", "ec2messages"]
}

#region regional endpoints
resource "aws_vpc_endpoint" "ssm_region1" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  vpc_id              = module.vpc_region1["shared"].vpc.id
  service_name        = "com.amazonaws.${var.region1}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false
  subnet_ids          = [module.vpc_region1["shared"].subnets["workload-a"].id]
  security_group_ids  = [module.vpc_region1["shared"].security_group_ids.private]

  tags = {
    Name = "${var.name}-${var.region1}-shared-${each.key}"
  }
}

resource "aws_vpc_endpoint" "ssm_region2" {
  provider = aws.region2
  for_each = toset(local.ssm_services)

  vpc_id              = module.vpc_region2["shared"].vpc.id
  service_name        = "com.amazonaws.${var.region2}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false
  subnet_ids          = [module.vpc_region2["shared"].subnets["workload-a"].id]
  security_group_ids  = [module.vpc_region2["shared"].security_group_ids.private]

  tags = {
    Name = "${var.name}-${var.region2}-shared-${each.key}"
  }
}

resource "aws_vpc_endpoint" "ssm_region3" {
  provider = aws.region3
  for_each = toset(local.ssm_services)

  vpc_id              = module.vpc_region3["shared"].vpc.id
  service_name        = "com.amazonaws.${var.region3}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false
  subnet_ids          = [module.vpc_region3["shared"].subnets["workload-a"].id]
  security_group_ids  = [module.vpc_region3["shared"].security_group_ids.private]

  tags = {
    Name = "${var.name}-${var.region3}-shared-${each.key}"
  }
}
#endregion


#region dns globally used
locals {
  ssm_regions = {
    region1 = {
      region    = var.region1
      vpcs      = concat([for v in module.vpc_region1 : v.vpc.id], [module.vpc_web.vpc.id])
      endpoints = aws_vpc_endpoint.ssm_region1
    }
    region2 = {
      region    = var.region2
      vpcs      = concat([for v in module.vpc_region2 : v.vpc.id])
      endpoints = aws_vpc_endpoint.ssm_region2
    }
    region3 = {
      region    = var.region3
      vpcs      = concat([for v in module.vpc_region3 : v.vpc.id])
      endpoints = aws_vpc_endpoint.ssm_region3
    }
  }
  ssm_zones = merge([
    for r, v in local.ssm_regions : {
      for s in local.ssm_services : "${r}-${s}" => { region_key = r, region = v.region, service = s }
    }
  ]...)
}

resource "aws_route53_zone" "ssm" {
  provider = aws.region1
  for_each = local.ssm_zones

  name = "${each.value.service}.${each.value.region}.amazonaws.com"

  dynamic "vpc" {
    for_each = local.ssm_regions[each.value.region_key].vpcs
    content {
      vpc_id     = vpc.value
      vpc_region = each.value.region
    }
  }
}

resource "aws_route53_record" "ssm" {
  provider = aws.region1
  for_each = local.ssm_zones

  zone_id = aws_route53_zone.ssm[each.key].zone_id
  name    = aws_route53_zone.ssm[each.key].name
  type    = "A"

  alias {
    name                   = local.ssm_regions[each.value.region_key].endpoints[each.value.service].dns_entry[0].dns_name
    zone_id                = local.ssm_regions[each.value.region_key].endpoints[each.value.service].dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}
#endregion
