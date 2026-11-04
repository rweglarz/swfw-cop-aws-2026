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
