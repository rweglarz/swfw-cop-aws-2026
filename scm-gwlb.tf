resource "scm_snippet" "gwlb" {
  name        = "${var.name}-gwlb"
  description = "logical router and interfaces for gwlb vm-series"
}

resource "scm_folder" "region1_gwlb" {
  name        = "${var.name}-${var.region1}-gwlb"
  parent      = scm_folder.this.name
  description = "${var.region1}-gwlb"

  snippets = [
    scm_snippet.gwlb.name,
  ]
}

resource "scm_folder" "region2_gwlb" {
  name        = "${var.name}-${var.region2}-gwlb"
  parent      = scm_folder.this.name
  description = "${var.region2}-gwlb"

  snippets = [
    scm_snippet.gwlb.name,
  ]
}


resource "scm_interface_management_profile" "gwlb_health_check" {
  snippet = scm_snippet.gwlb.name
  name    = "gwlb-health-check"

  http  = true
  https = true
  ping  = true
}

resource "scm_ethernet_interface" "private" {
  snippet       = scm_snippet.gwlb.name
  name          = "$ethernet1_1"
  default_value = "ethernet1/1"
  comment       = "private - gwlb"

  layer3 = {
    interface_management_profile = scm_interface_management_profile.gwlb_health_check.name
    dhcp_client = {
      enable               = true
      create_default_route = false
    }
  }
}

resource "scm_logical_router" "default" {
  snippet = scm_snippet.gwlb.name
  name    = "default"

  vrf = [{
    name = "default"
    interface = [
      scm_ethernet_interface.private.name,
    ]
  }]
}

resource "scm_zone" "private" {
  snippet = scm_snippet.gwlb.name
  name    = "private"

  network = {
    layer3 = [
      scm_ethernet_interface.private.name,
    ]
  }
}
