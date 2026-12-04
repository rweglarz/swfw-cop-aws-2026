data "aws_networkmanager_core_network_policy_document" "this" {
  core_network_configuration {
    vpn_ecmp_support   = true
    asn_ranges         = [local.cwan_asn_range]
    inside_cidr_blocks = [var.cidr["cwan"]]

    edge_locations {
      location           = var.region1
      asn                = local.asn.cwan["region1"]
      inside_cidr_blocks = [cidrsubnet(var.cidr["cwan"], 8, 1)]
    }
    edge_locations {
      location           = var.region2
      asn                = local.asn.cwan["region2"]
      inside_cidr_blocks = [cidrsubnet(var.cidr["cwan"], 8, 2)]
    }
    edge_locations {
      location           = var.region3
      asn                = local.asn.cwan["region3"]
      inside_cidr_blocks = [cidrsubnet(var.cidr["cwan"], 8, 3)]
    }
  }

  segments {
    name                          = "prod"
    require_attachment_acceptance = false
    isolate_attachments           = false
  }
  segments {
    name                          = "dev"
    require_attachment_acceptance = false
    isolate_attachments           = false
  }
  segments {
    name                          = "other"
    require_attachment_acceptance = false
    isolate_attachments           = true
  }
  segments {
    name                          = "mgmt"
    require_attachment_acceptance = false
    isolate_attachments           = false
  }
  segments {
    name                          = "connectivity"
    require_attachment_acceptance = false
  }
  segments {
    name                          = "shared"
    require_attachment_acceptance = false
    isolate_attachments           = false
  }

  network_function_groups {
    name                          = "security"
    require_attachment_acceptance = false
  }


  attachment_policies {
    rule_number     = 1
    condition_logic = "or"
    conditions {
      type     = "tag-value"
      operator = "equals"
      key      = "nfg"
      value    = "security"
    }
    action {
      add_to_network_function_group = "security"
    }
  }

  attachment_policies {
    rule_number     = 2
    condition_logic = "or"
    conditions {
      type     = "tag-value"
      operator = "equals"
      key      = "segment"
      value    = "connectivity"
    }
    action {
      association_method = "constant"
      segment            = "connectivity"
    }
  }

  attachment_policies {
    rule_number = 100
    conditions {
      type = "tag-exists"
      key  = "segment"
    }
    action {
      association_method = "tag"
      tag_value_of_key   = "segment"
    }
  }

  attachment_policies {
    rule_number     = 900
    condition_logic = "or"
    conditions {
      type = "any"
    }
    action {
      association_method = "constant"
      segment            = "other"
    }
  }

  segment_actions {
    action  = "send-via"
    segment = "connectivity"
    mode    = "single-hop"
    when_sent_to {
      segments = [
        "other",
      ]
    }
    via {
      network_function_groups = ["security"]
    }
  }

  segment_actions {
    action  = "share"
    mode    = "attachment-route"
    segment = "connectivity"
    share_with = [
      "prod",
      "dev",
    ]
  }

  segment_actions {
    action  = "share"
    mode    = "attachment-route"
    segment = "mgmt"
    share_with = [
      "dev",
      "prod",
      "connectivity",
    ]
  }

  segment_actions {
    action  = "share"
    mode    = "attachment-route"
    segment = "shared"
    share_with = [
      "prod",
      "dev",
      "mgmt",
    ]
  }

  segment_actions {
    action  = "send-to"
    segment = "dev"
    via {
      network_function_groups = ["security"]
    }
  }
}
