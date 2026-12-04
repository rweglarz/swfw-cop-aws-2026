module "vms_region1" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region1 }

  for_each = {
    for k, v in local.cwan_vpcs["region1"] : k => v.vm if v.vm != null
  }

  name = "${var.name}-${var.region1}-${each.key}"

  subnet_id  = module.vpc_region1[each.key].subnets["workload-a"].id
  private_ip = cidrhost(module.vpc_region1[each.key].subnets["workload-a"].cidr_block, 5)
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "${var.region1}-${each.key}"
    manage_etc_hosts = true
  })}"

  associate_public_ip = each.value == "jumphost"

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_region1[each.key].security_group_ids.public_mgmt,
    module.vpc_region1[each.key].security_group_ids.private,
    module.vpc_region1[each.key].security_group_ids.outbound,
  ]
}



module "vms_region2" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region2 }

  for_each = {
    for k, v in local.cwan_vpcs["region2"] : k => v.vm if v.vm != null
  }

  name = "${var.name}-${var.region2}-${each.key}"

  subnet_id  = module.vpc_region2[each.key].subnets["workload-a"].id
  private_ip = cidrhost(module.vpc_region2[each.key].subnets["workload-a"].cidr_block, 5)
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "${var.region2}-${each.key}"
    manage_etc_hosts = true
  })}"

  associate_public_ip = each.value == "jumphost"

  key_name             = aws_key_pair.region2.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_region2[each.key].security_group_ids.public_mgmt,
    module.vpc_region2[each.key].security_group_ids.private,
    module.vpc_region2[each.key].security_group_ids.outbound,
  ]
}



module "vms_region3" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region3 }

  for_each = {
    for k, v in local.cwan_vpcs["region3"] : k => v.vm if v.vm != null
  }

  name = "${var.name}-${var.region3}-${each.key}"

  subnet_id  = module.vpc_region3[each.key].subnets["workload-a"].id
  private_ip = cidrhost(module.vpc_region3[each.key].subnets["workload-a"].cidr_block, 5)
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "${var.region3}-${each.key}"
    manage_etc_hosts = true
  })}"

  associate_public_ip = each.value == "jumphost"

  key_name             = aws_key_pair.region3.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_region3[each.key].security_group_ids.public_mgmt,
    module.vpc_region3[each.key].security_group_ids.private,
    module.vpc_region3[each.key].security_group_ids.outbound,
  ]
}
