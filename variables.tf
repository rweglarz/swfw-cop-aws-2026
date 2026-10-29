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

variable "cidr" {
  default = {
    region1 = "10.1.0.0/16"
    region2 = "10.2.0.0/16"
    dc      = "10.9.0.0/16"
    tgw     = "10.55.0.0/16"
  }
}

variable "mgmt_ips" {
  description = "List of IPs allowed for external access"
  type        = list(map(string))
}
