locals {
  ssm_services = ["ssm", "ssmmessages", "ec2messages"]
}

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

resource "aws_route53_zone" "ssm_region1" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  name = "${each.key}.${var.region1}.amazonaws.com"

  dynamic "vpc" {
    for_each = module.vpc_region1
    content {
      vpc_id     = vpc.value.vpc.id
      vpc_region = var.region1
    }
  }
}

resource "aws_route53_record" "ssm_region1" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  zone_id = aws_route53_zone.ssm_region1[each.key].zone_id
  name    = aws_route53_zone.ssm_region1[each.key].name
  type    = "A"

  alias {
    name                   = aws_vpc_endpoint.ssm_region1[each.key].dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.ssm_region1[each.key].dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}
