provider "aws" {
  region  = var.region1
  profile = var.aws_profile
}

provider "aws" {
  alias   = "region1"
  region  = var.region1
  profile = var.aws_profile
}

provider "aws" {
  alias   = "region2"
  region  = var.region2
  profile = var.aws_profile
}

provider "aws" {
  alias   = "region3"
  region  = var.region3
  profile = var.aws_profile
}

provider "scm" {
  auth_file = var.scm_auth_file != null ? pathexpand(var.scm_auth_file) : null
}

terraform {
  required_version = ">= 1.8"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~>6.70"
    }
    cloudinit = {
      source  = "hashicorp/cloudinit"
      version = "~>2.3"
    }
    random = {
      source  = "hashicorp/random"
      version = "~>3.6"
    }
    local = {
      source  = "hashicorp/local"
      version = "~>2.5"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~>4.0"
    }
    scm = {
      source  = "PaloAltoNetworks/scm"
      version = "~>1.0"
    }
  }
}



data "aws_availability_zones" "region1" {
  provider = aws.region1
  state    = "available"
}

data "aws_availability_zones" "region2" {
  provider = aws.region2
  state    = "available"
}

data "aws_availability_zones" "region3" {
  provider = aws.region3
  state    = "available"
}

resource "aws_key_pair" "region1" {
  provider   = aws.region1
  key_name   = var.name
  public_key = file(pathexpand(var.ssh_key_file))
}

resource "aws_key_pair" "region2" {
  provider   = aws.region2
  key_name   = var.name
  public_key = file(pathexpand(var.ssh_key_file))
}

resource "aws_key_pair" "region3" {
  provider   = aws.region3
  key_name   = var.name
  public_key = file(pathexpand(var.ssh_key_file))
}

