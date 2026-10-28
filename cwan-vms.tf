module "vms_region1" {
  source    = "../modules/linux"
  providers = { aws = aws.region1 }

  for_each = { for k, v in module.vpc_region1 : k => v if local.vpcs.region1[k].segment != "shared" }

  name = "${var.name}-${var.region1}-${each.key}"

  subnet_id  = each.value.subnets["workload-a"].id
  private_ip = cidrhost(each.value.subnets["workload-a"].cidr_block, 5)

  associate_public_ip = false

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    each.value.security_group_ids.public_mgmt,
    each.value.security_group_ids.private,
    each.value.security_group_ids.outbound,
  ]
}
