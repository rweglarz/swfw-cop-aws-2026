# private zone <hostname>.<name>.internal - vms and firewall mgmt interfaces
# hostname is the instance Name tag without the "<name>-" prefix, e.g. eu-west-1-prod11, eu-west-1-conn-fw1, tgw-app1-a, dc-fw

locals {
  dns_vpcs = merge(
    { for k, v in module.vpc_region1 : "region1-${k}" => { id = v.vpc.id, region = var.region1 } },
    { for k, v in module.vpc_region2 : "region2-${k}" => { id = v.vpc.id, region = var.region2 } },
    { for k, v in module.vpc_region3 : "region3-${k}" => { id = v.vpc.id, region = var.region3 } },
    { for k, v in module.vpc_tgw : "tgw-${k}" => { id = v.vpc.id, region = var.region1 } },
    { "region1-web" = { id = module.vpc_web.vpc.id, region = var.region1 } },
    {
      "region1-fw"   = { id = module.vpc_fw_region1.vpc.id, region = var.region1 }
      "region2-fw"   = { id = module.vpc_fw_region2.vpc.id, region = var.region2 }
      "region1-conn" = { id = module.vpc_conn_region1.vpc.id, region = var.region1 }
      "region2-conn" = { id = module.vpc_conn_region2.vpc.id, region = var.region2 }
    },
  )

  dns_records = merge(
    { for k, v in module.vms_region1 : "${var.region1}-${k}" => v.private_ip },
    { for k, v in module.vms_region2 : "${var.region2}-${k}" => v.private_ip },
    { for k, v in module.vms_region3 : "${var.region3}-${k}" => v.private_ip },
    { for k, v in module.vms_tgw : "tgw-${k}" => v.private_ip },
    { for k, v in module.vms_web : "${var.region1}-web-${k}" => v.private_ip },
    { for k, v in module.fw_region1 : "${var.region1}-${k}" => v.interfaces["mgmt"].private_ip },
    { for k, v in module.fw_region2 : "${var.region2}-${k}" => v.interfaces["mgmt"].private_ip },
    { for k, v in module.conn_fw_region1 : "${var.region1}-conn-${k}" => v.interfaces["mgmt"].private_ip },
    { for k, v in module.conn_fw_region2 : "${var.region2}-conn-${k}" => v.interfaces["mgmt"].private_ip },
    {
      "dc-fw" = local.dc_fw_ip
      "dc-h"  = local.dc_h_ip
    },
  )
}

# dc vpc is the anchor (singleton, not part of any vpc map), all other vpcs are separate associations -
# they are created in parallel, inline vpc blocks are associated one by one
resource "aws_route53_zone" "internal" {
  provider = aws.region1

  name = "${var.name}.internal"

  vpc {
    vpc_id     = module.vpc_dc.vpc.id
    vpc_region = var.region1
  }

  lifecycle {
    ignore_changes = [vpc]
  }
}

resource "aws_route53_zone_association" "internal" {
  provider = aws.region1
  for_each = local.dns_vpcs

  zone_id    = aws_route53_zone.internal.zone_id
  vpc_id     = each.value.id
  vpc_region = each.value.region
}

resource "aws_route53_record" "internal" {
  provider = aws.region1
  for_each = local.dns_records

  zone_id = aws_route53_zone.internal.zone_id
  name    = "${each.key}.${aws_route53_zone.internal.name}"
  type    = "A"
  ttl     = 180
  records = [each.value]
}
