locals {
  conn_vpcs = {
    region1 = module.vpc_conn_region1
    region2 = module.vpc_conn_region2
  }

  conn_fw_private_ip = {
    for r, fws in local.conn_fws : r => {
      for k, v in fws : k => cidrhost(local.conn_vpcs[r].subnets["fwprv-${v.az}"].cidr_block, 10)
    }
  }
  conn_fw_public_ip = {
    for r, fws in local.conn_fws : r => {
      for k, v in fws : k => cidrhost(local.conn_vpcs[r].subnets["fwpub-${v.az}"].cidr_block, 10)
    }
  }
}
