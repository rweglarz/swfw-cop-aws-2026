locals {
  vpcs = {
    region1 = {
      dev16 = {
        cidr    = cidrsubnet(var.cidr["region1"], 8, 6)
        segment = "dev"
      }
      dev17 = {
        cidr    = cidrsubnet(var.cidr["region1"], 8, 7)
        segment = "dev"
      }
      prod11 = {
        cidr    = cidrsubnet(var.cidr["region1"], 8, 1)
        segment = "prod"
      }
      prod12 = {
        cidr    = cidrsubnet(var.cidr["region1"], 8, 2)
        segment = "prod"
      }
      shared = {
        cidr    = cidrsubnet(var.cidr["region1"], 8, 250)
        segment = "shared"
      }
    }
  }
}
