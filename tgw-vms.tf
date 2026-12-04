module "vms_tgw" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region1 }

  # one vm per workload subnet (az), key: <vpc>-<az suffix>, e.g. app1-a
  for_each = merge([
    for k, v in local.tgw_spoke_vpcs : {
      for az in ["a", "b"] : "${k}-${az}" => { vpc = k, subnet = "workload-${az}" }
    } if v.vm != null
  ]...)

  name = "${var.name}-tgw-${each.key}"

  subnet_id  = module.vpc_tgw[each.value.vpc].subnets[each.value.subnet].id
  private_ip = cidrhost(module.vpc_tgw[each.value.vpc].subnets[each.value.subnet].cidr_block, 5)
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "tgw-${each.key}"
    manage_etc_hosts = true
  })}"

  associate_public_ip = false

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_tgw[each.value.vpc].security_group_ids.private,
    module.vpc_tgw[each.value.vpc].security_group_ids.outbound,
  ]
}
