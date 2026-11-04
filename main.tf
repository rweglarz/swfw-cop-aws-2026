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

provider "scm" {
  auth_file = var.scm_auth_file
}

terraform {
  required_version = ">= 1.8"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~>6.70"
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

resource "aws_key_pair" "region1" {
  provider   = aws.region1
  key_name   = var.name
  public_key = file("~/.ssh/id_rsa.pub")
}

resource "aws_key_pair" "region2" {
  provider   = aws.region2
  key_name   = var.name
  public_key = file("~/.ssh/id_rsa.pub")
}

