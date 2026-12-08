locals {
  azs = {
    region1 = slice(data.aws_availability_zones.region1.names, 0, 2)
    region2 = slice(data.aws_availability_zones.region2.names, 0, 2)
    region3 = slice(data.aws_availability_zones.region3.names, 0, 2)
  }
  vpcs = {
    region1 = {
      prod11 = {
        cidr_idx = 1
        segment  = "prod"
      }
      prod12 = {
        cidr_idx = 2
        segment  = "prod"
      }
      dev16 = {
        cidr_idx = 6
        segment  = "dev"
      }
      dev17 = {
        cidr_idx = 7
        segment  = "dev"
      }
    }
    region2 = {
      prod21 = {
        cidr_idx = 1
        segment  = "prod"
      }
      dev26 = {
        cidr_idx = 6
        segment  = "dev"
      }
    }
    region3 = {
      prod31 = {
        cidr_idx = 1
        segment  = "prod"
      }
      prod32 = {
        cidr_idx = 2
        segment  = "prod"
      }
    }
  }
  # this is a bit special vpc, still connected to cloud wan but has very different architecture
  # deployed in region 1
  web_vpc = {
    cidr_idx = 8
    segment  = "dev"
  }
  infra_vpcs = {
    region1 = {
      shared = {
        cidr_idx = 250
        segment  = "shared"
        vm       = null
      }
      fw = {
        cidr_idx = 251
        segment  = "mgmt"
      }
      mgmt = {
        cidr_idx = 252
        segment  = "mgmt"
        vm       = "jumphost"
      }
      conn = {
        cidr_idx = 254
        segment  = "connectivity"
      }
      sec = {
        cidr_idx = 255
        nfg      = "security"
      }
    }
    region2 = {
      shared = {
        cidr_idx = 250
        segment  = "shared"
        vm       = null
      }
      fw = {
        cidr_idx = 251
        segment  = "mgmt"
      }
      mgmt = {
        cidr_idx = 252
        segment  = "mgmt"
        vm       = "jumphost"
      }
      conn = {
        cidr_idx = 254
        segment  = "connectivity"
      }
      sec = {
        cidr_idx = 255
        nfg      = "security"
      }
    }
    region3 = {
      shared = {
        cidr_idx = 250
        segment  = "shared"
        vm       = null
      }
    }
  }
  # vm: "test" (default) - private test vm, "jumphost" - public ip, null - no vm
  cwan_vpcs = {
    region1 = {
      for k, v in merge(
        local.vpcs.region1,
        { for k, v in local.infra_vpcs.region1 : k => v if contains(["mgmt", "shared"], k) },
      ) : k => merge({ vm = "test" }, v)
    }
    region2 = {
      for k, v in merge(
        local.vpcs.region2,
        { for k, v in local.infra_vpcs.region2 : k => v if contains(["mgmt", "shared"], k) },
      ) : k => merge({ vm = "test" }, v)
    }
    region3 = {
      for k, v in merge(
        local.vpcs.region3,
        { for k, v in local.infra_vpcs.region3 : k => v if contains(["mgmt", "shared"], k) },
      ) : k => merge({ vm = "test" }, v)
    }
  }
  tgw_vpcs = {
    app1 = {
      cidr_idx = 1
    }
    app2 = {
      cidr_idx = 2
    }
  }
  tgw_infra_vpcs = {
    shared = {
      cidr_idx = 250
      vm       = null
      tgw_rt   = "shared"
    }
    sec = {
      cidr_idx = 255
    }
  }
  # tgw_rt: "spoke" (default) - inspected spoke, "shared" - talks directly to spokes
  tgw_spoke_vpcs = {
    for k, v in merge(
      local.tgw_vpcs,
      { for k, v in local.tgw_infra_vpcs : k => v if contains(["shared"], k) },
    ) : k => merge({ vm = "test", tgw_rt = "spoke" }, v)
  }
  fws = {
    region1 = {
      fw1 = "a"
      fw2 = "b"
    }
    region2 = {
      fw1 = "a"
    }
  }
  regions = {
    region1 = var.region1
    region2 = var.region2
    region3 = var.region3
  }
  # last two digits = second octet of the cidr,
  # prefix = role: 646xx aws (cloud wan, tgw)
  #                650xx firewalls
  #                651xx on-prem
  asn = {
    cwan = { # must be within cwan_asn_range
      region1 = 64601
      region2 = 64602
      region3 = 64603
    }
    tgw = 64655
    conn_fw = {
      region1 = 65001
      region2 = 65002
    }
    dc = 65109
  }
  cwan_asn_range = "64601-64609"
  # connectivity vpc firewalls (vpn to on-prem dc)
  #   vpn_idx - tunnel number towards the dc (tunnel /30 and xfrm if_id)
  conn_fws = {
    region1 = {
      fw1 = {
        az      = "a"
        vpn_idx = 1
      }
      fw2 = {
        az      = "b"
        vpn_idx = 2
      }
    }
    region2 = {
      fw1 = {
        az      = "a"
        vpn_idx = 3
      }
    }
  }
}
