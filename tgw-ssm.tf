resource "aws_vpc_endpoint" "tgw_ssm" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  vpc_id              = module.vpc_tgw["shared"].vpc.id
  service_name        = "com.amazonaws.${var.region1}.${each.key}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = false
  subnet_ids          = [for k, v in module.vpc_tgw["shared"].subnets : v.id if strcontains(k, "workload-")]
  security_group_ids  = [module.vpc_tgw["shared"].security_group_ids.private]

  tags = {
    Name = "${var.name}-tgw-shared-${each.key}"
  }
}

resource "aws_route53_zone" "tgw_ssm" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  name = "${each.key}.${var.region1}.amazonaws.com"

  dynamic "vpc" {
    for_each = module.vpc_tgw
    content {
      vpc_id     = vpc.value.vpc.id
      vpc_region = var.region1
    }
  }
}

resource "aws_route53_record" "tgw_ssm" {
  provider = aws.region1
  for_each = toset(local.ssm_services)

  zone_id = aws_route53_zone.tgw_ssm[each.key].zone_id
  name    = aws_route53_zone.tgw_ssm[each.key].name
  type    = "A"

  alias {
    name                   = aws_vpc_endpoint.tgw_ssm[each.key].dns_entry[0].dns_name
    zone_id                = aws_vpc_endpoint.tgw_ssm[each.key].dns_entry[0].hosted_zone_id
    evaluate_target_health = false
  }
}
