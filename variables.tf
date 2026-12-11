variable "name" {
  default = "cwanl"
}

variable "aws_profile" {
  description = "aws cli config profile"
  default     = null
}

variable "region1" {
  default = "eu-west-1"
}

variable "region2" {
  default = "eu-west-2"
}

variable "region3" {
  default = "eu-west-3"
}

variable "cidr" {
  default = {
    cwan    = "10.0.0.0/16"
    region1 = "10.1.0.0/16"
    region2 = "10.2.0.0/16"
    region3 = "10.3.0.0/16"
    dc      = "10.9.0.0/16"
    tgw     = "10.55.0.0/16"
  }
}

variable "mgmt_ips" {
  description = "List of IPs allowed for external access"
  type        = list(map(string))
  # default = [
  #   {
  #     cidr        = "192.168.1.1/32"
  #     description = "addr-a"
  #   },
  #   {
  #     cidr        = "192.168.2.0/16"
  #     description = "addr-b"
  #   },
  # ]
}

variable "fw_version" {
  default = "12.1.9"
}

variable "fw_instance_type" {
  default = "m5.xlarge"
}

variable "bootstrap_options" {
  description = "VM-Series user-data bootstrap options, no dgname and hostname as this gets created/populated via tf"
  type        = map(map(string))
  # default = {
  #   common = {
  #     type                        = "dhcp-client"
  #     dhcp-accept-server-hostname = "no"
  #     panorama-server             = "cloud"

  #     authcodes                             = "Dxxxxxxx"
  #     vm-series-auto-registration-pin-id    = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
  #     vm-series-auto-registration-pin-value = "ffffffffffffffffffffffffffffffff"
  #   }
  #   gwlb = {
  #     plugin-op-commands          = "aws-gwlb-inspect:enable,advance-routing:enable,set-cores:2"
  #     mgmt-interface-swap         = "enable"
  #   }
  #   conn = {
  #     plugin-op-commands          = "advance-routing:enable,set-cores:2"
  #   }
  # }
}

variable "scm_auth_file" {
  description = "Strata Cloud Manager service account credentials file path"
  default     = null
}

variable "scm_parent_folder" {
  description = "parent folder for the folders deployed here, must exist"
  default     = "ngfw-shared"
}

variable "ssh_key_file" {
  description = "path to public key for ssh, uploaded to aws"
  default     = "~/.ssh/id_rsa.pub"
}
