resource "scm_folder" "this" {
  name        = var.name
  parent      = var.scm_parent_folder
  description = "cloud wan lab"
}

locals {
  rfc1918 = {
    rfc1918-10  = "10.0.0.0/8"
    rfc1918-172 = "172.16.0.0/12"
    rfc1918-192 = "192.168.0.0/16"
  }
  scm_inbound_addresses = merge(
    {
      for e in var.mgmt_ips : "mgmt-${replace(e.cidr, "/", "_")}" => {
        ip_netmask  = e.cidr
        description = e.description
      }
    },
    {
      for k, v in local.web_alb_lab_ips : "lab-${k}" => {
        ip_netmask  = "${v}/32"
        description = k
      }
    },
  )
}


resource "scm_address" "rfc1918" {
  for_each = local.rfc1918

  folder     = scm_folder.this.name
  name       = each.key
  ip_netmask = each.value
}

resource "scm_address_group" "rfc1918" {
  folder = scm_folder.this.name
  name   = "rfc1918"
  static = [for k, v in scm_address.rfc1918 : v.name]
}

resource "scm_address" "inbound" {
  for_each = local.scm_inbound_addresses

  folder      = scm_folder.this.name
  name        = each.key
  ip_netmask  = each.value.ip_netmask
  description = each.value.description
}

resource "scm_address_group" "mgmt" {
  folder      = scm_folder.this.name
  name        = "mgmt"
  description = "mgmt ips"
  static      = [for k, v in scm_address.inbound : v.name if startswith(k, "mgmt-")]
}

resource "scm_address_group" "lab" {
  folder      = scm_folder.this.name
  name        = "lab"
  description = "lab egress ips (natgw, firewall public interfaces, jumphosts)"
  static      = [for k, v in scm_address.inbound : v.name if startswith(k, "lab-")]
}

locals {
  web_scm_addresses = merge(
    { for k in keys(local.web_azs) : "web-alb-${k}" => { cidr = module.vpc_web.subnets["alb-${k}"].cidr_block, group = "alb" } },
    { for k in keys(local.web_azs) : "web-backend-${k}" => { cidr = module.vpc_web.subnets["backend-${k}"].cidr_block, group = "backend" } },
  )
}

resource "scm_address" "web" {
  for_each = local.web_scm_addresses

  folder      = scm_folder.this.name
  name        = each.key
  ip_netmask  = each.value.cidr
  description = "${var.region1} web vpc ${each.value.group} subnet"
}

resource "scm_address_group" "web" {
  for_each = toset(["alb", "backend"])

  folder      = scm_folder.this.name
  name        = "web-${each.key}"
  description = "${var.region1} web vpc ${each.key} subnets"
  static      = [for k, v in scm_address.web : v.name if local.web_scm_addresses[k].group == each.key]
}

#region rules
resource "scm_security_rule" "rfc1918" {
  folder = scm_folder.this.name

  name     = "rfc1918"
  position = "pre"
  action   = "allow"

  from        = ["any"]
  to          = ["any"]
  source      = [scm_address_group.rfc1918.name]
  destination = [scm_address_group.rfc1918.name]
  source_user = ["any"]
  application = ["any"]
  category    = ["any"]
  service     = ["any"]

  log_end = true
}

resource "scm_security_rule" "outgoing" {
  folder = scm_folder.this.name

  name   = "outgoing"
  action = "allow"

  relative_position = "after"
  target_rule       = scm_security_rule.rfc1918.id


  from        = ["any"]
  to          = ["any"]
  source      = [scm_address_group.rfc1918.name]
  destination = ["any"]
  source_user = ["any"]
  application = ["any"]
  category    = ["any"]
  service     = ["any"]

  log_end = true
}

resource "scm_security_rule" "inbound" {
  folder = scm_folder.this.name

  name   = "inbound from mgmt lab"
  action = "allow"

  relative_position = "before"
  target_rule       = scm_security_rule.rfc1918.id

  from = ["any"]
  to   = ["any"]
  source = [
    scm_address_group.mgmt.name,
    scm_address_group.lab.name,
  ]
  destination = ["any"]
  source_user = ["any"]
  application = ["any"]
  category    = ["any"]
  service     = ["any"]

  log_end = true
}

resource "scm_security_rule" "web_alb_backend" {
  folder = scm_folder.this.name

  name   = "web alb to backend"
  action = "allow"

  relative_position = "after"
  target_rule       = scm_security_rule.inbound.id

  from        = ["any"]
  to          = ["any"]
  source      = [scm_address_group.web["alb"].name]
  destination = [scm_address_group.web["backend"].name]
  source_user = ["any"]
  application = ["any"]
  category    = ["any"]
  service     = ["service-https"]

  log_end = true
}

resource "scm_security_rule" "cleanup_deny_bottom" {
  folder = scm_folder.this.name

  name              = "${var.name}-deny-any"
  position          = "post"
  relative_position = "bottom"

  action      = "deny"
  from        = ["any"]
  to          = ["any"]
  source      = ["any"]
  destination = ["any"]
  source_user = ["any"]
  category    = ["any"]
  application = ["any"]
  service     = ["any"]

  log_end = true
}
#region
