locals {
  web_azs = {
    a = local.azs["region1"][0]
    b = local.azs["region1"][1]
  }
  # alb needs at least /27, the rest is /28 (module default)
  # alb-a .0/27, alb-b .32/27, then /28 from idx 4 (.64)
  web_subnets = merge(
    {
      for i, az in keys(local.web_azs) : "alb-${az}" => {
        idx                = i
        zone               = local.web_azs[az]
        subnet_mask_length = 27
      }
    },
    {
      for i, az in keys(local.web_azs) : "corea-${az}" => {
        idx  = 4 + i
        zone = local.web_azs[az]
      }
    },
    {
      for i, az in keys(local.web_azs) : "gwlbe-in-${az}" => {
        idx  = 6 + i
        zone = local.web_azs[az]
      }
    },
    {
      for i, az in keys(local.web_azs) : "gwlbe-be-${az}" => {
        idx  = 8 + i
        zone = local.web_azs[az]
      }
    },
    {
      for i, az in keys(local.web_azs) : "backend-${az}" => {
        idx  = 10 + i
        zone = local.web_azs[az]
      }
    },
  )
}

module "vpc_web" {
  source    = "github.com/rweglarz/c-aws//modules/vpc?ref=v1.3.1"
  providers = { aws = aws.region1 }

  name = "${var.name}-${var.region1}-web"

  cidr_block           = cidrsubnet(var.cidr["region1"], 8, local.web_vpc.cidr_idx)
  mgmt_ips             = [for e in var.mgmt_ips : e.cidr]
  deploy_igw           = true
  enable_dns_hostnames = true

  connect_cwan     = true
  core_network_id  = aws_networkmanager_core_network_policy_attachment.this.core_network_id
  core_network_arn = aws_networkmanager_core_network.this.arn

  subnets = local.web_subnets

  tags = {
    segment = local.web_vpc.segment
  }
}


#region gwlb endpoints
resource "aws_vpc_endpoint" "web_gwlbe" {
  provider = aws.region1
  for_each = {
    for k, v in module.vpc_web.subnets : k => v if startswith(k, "gwlbe-")
  }

  vpc_id            = module.vpc_web.vpc.id
  subnet_ids        = [each.value.id]
  vpc_endpoint_type = "GatewayLoadBalancer"
  service_name      = module.gwlb_region1.endpoint_service.service_name

  tags = {
    Name = "${var.name}-${var.region1}-web-${each.key}"
  }
}
#endregion


#region baseline routing
resource "aws_route_table_association" "web_alb" {
  provider = aws.region1
  for_each = local.web_azs

  subnet_id      = module.vpc_web.subnets["alb-${each.key}"].id
  route_table_id = module.vpc_web.route_tables.dg_igw
}

resource "aws_route_table_association" "web_backend" {
  provider = aws.region1
  for_each = local.web_azs

  subnet_id      = module.vpc_web.subnets["backend-${each.key}"].id
  route_table_id = module.vpc_web.route_tables.dg_cwan
}
#endregion


#region certificates - lab ca, alb and backend certs
resource "tls_private_key" "web_ca" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "web_ca" {
  private_key_pem = tls_private_key.web_ca.private_key_pem

  subject {
    common_name  = "${var.name} lab ca"
    organization = var.name
  }

  is_ca_certificate     = true
  validity_period_hours = 24 * 365
  allowed_uses = [
    "cert_signing",
    "crl_signing",
    "digital_signature",
  ]
}

locals {
  web_certs = {
    alb = {
      common_name  = aws_lb.web.dns_name
      dns_names    = [aws_lb.web.dns_name]
      ip_addresses = []
    }
    backend = {
      common_name  = "${var.region1}-web-backend"
      dns_names    = [for k in keys(local.web_azs) : "${var.region1}-web-${k}.${var.name}.internal"]
      ip_addresses = [for k in keys(local.web_azs) : local.web_backend_ip[k]]
    }
  }
  web_backend_ip = {
    for k in keys(local.web_azs) : k => cidrhost(module.vpc_web.subnets["backend-${k}"].cidr_block, 5)
  }
}

resource "tls_private_key" "web" {
  for_each = local.web_certs

  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "web" {
  for_each = local.web_certs

  private_key_pem = tls_private_key.web[each.key].private_key_pem
  dns_names       = each.value.dns_names
  ip_addresses    = each.value.ip_addresses

  subject {
    common_name  = each.value.common_name
    organization = var.name
  }
}

resource "tls_locally_signed_cert" "web" {
  for_each = local.web_certs

  cert_request_pem   = tls_cert_request.web[each.key].cert_request_pem
  ca_private_key_pem = tls_private_key.web_ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.web_ca.cert_pem

  validity_period_hours = 24 * 365
  allowed_uses = [
    "server_auth",
    "digital_signature",
    "key_encipherment",
  ]
}

# for the students to import into scm (decryption)
resource "local_file" "web_cert" {
  for_each = merge(
    { ca = tls_self_signed_cert.web_ca.cert_pem },
    { for k, v in tls_locally_signed_cert.web : k => v.cert_pem },
  )

  filename        = "${path.module}/certs/${each.key}.crt"
  content         = each.value
  file_permission = "0644"
}

resource "local_sensitive_file" "web_key" {
  for_each = merge(
    { ca = tls_private_key.web_ca.private_key_pem },
    { for k, v in tls_private_key.web : k => v.private_key_pem },
  )

  filename        = "${path.module}/certs/${each.key}.key"
  content         = each.value
  file_permission = "0600"
}

# passphrase protected copies for the scm import (scm requires a passphrase)
resource "random_string" "web_key_passphrase" {
  length  = 12
  special = false
}

resource "terraform_data" "web_key_encrypted" {
  for_each = toset(["alb", "backend"])

  triggers_replace = [
    local_sensitive_file.web_key[each.key].id,
    random_string.web_key_passphrase.result,
  ]

  provisioner "local-exec" {
    working_dir = path.module
    command     = "openssl pkcs8 -topk8 -v2 aes-256-cbc -in certs/${each.key}.key -out certs/${each.key}.enc.key -passout env:PASS && chmod 600 certs/${each.key}.enc.key"
    environment = {
      PASS = random_string.web_key_passphrase.result
    }
  }
}

resource "aws_acm_certificate" "web_alb" {
  provider = aws.region1

  private_key       = tls_private_key.web["alb"].private_key_pem
  certificate_body  = tls_locally_signed_cert.web["alb"].cert_pem
  certificate_chain = tls_self_signed_cert.web_ca.cert_pem

  tags = {
    Name = "${var.name}-${var.region1}-web-alb"
  }

  lifecycle {
    create_before_destroy = true
  }
}
#endregion


#region alb
# https from the lab's own egress ips (natgw, firewall public interfaces, jumphosts) - test from inside the lab
locals {
  web_alb_lab_ips = merge(
    { for k, v in module.vpc_sec_region1.nat_gateways : "natgw-${k}" => v.public_ip },
    { for k, v in module.vpc_sec_region2.nat_gateways : "natgw-${k}" => v.public_ip },
    { for k, v in module.fw_region1 : "${var.region1}-${k}" => v.public_ips["public"] },
    { for k, v in module.fw_region2 : "${var.region2}-${k}" => v.public_ips["public"] },
    { for k, v in local.cwan_vpcs["region1"] : "${var.region1}-${k}" => module.vms_region1[k].public_ip if v.vm == "jumphost" },
    { for k, v in local.cwan_vpcs["region2"] : "${var.region2}-${k}" => module.vms_region2[k].public_ip if v.vm == "jumphost" },
  )
}

resource "aws_security_group" "web_alb_lab" {
  provider = aws.region1

  vpc_id      = module.vpc_web.vpc.id
  name        = "${var.name}-${var.region1}-web-alb-lab"
  description = "https from lab egress ips - natgw and firewalls"

  tags = {
    Name = "${var.name}-${var.region1}-web-alb-lab"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web_alb_lab" {
  provider = aws.region1
  for_each = local.web_alb_lab_ips

  security_group_id = aws_security_group.web_alb_lab.id
  description       = each.key
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "${each.value}/32"
}

resource "aws_lb" "web" {
  provider = aws.region1

  name               = "${var.name}-web"
  load_balancer_type = "application"
  internal           = false
  subnets            = [for k in keys(local.web_azs) : module.vpc_web.subnets["alb-${k}"].id]
  security_groups = [
    module.vpc_web.security_group_ids.public_mgmt,
    module.vpc_web.security_group_ids.outbound,
    aws_security_group.web_alb_lab.id,
  ]

  depends_on = [aws_route_table_association.web_alb]
}

resource "aws_lb_target_group" "web" {
  provider = aws.region1

  name                 = "${var.name}-web-backend"
  vpc_id               = module.vpc_web.vpc.id
  port                 = 443
  protocol             = "HTTPS"
  target_type          = "instance"
  deregistration_delay = 0

  health_check {
    protocol            = "HTTPS"
    path                = "/alb-health-check"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group_attachment" "web" {
  provider = aws.region1
  for_each = module.vms_web

  target_group_arn = aws_lb_target_group.web.arn
  target_id        = each.value.id
  port             = 443
}

resource "aws_lb_listener" "web" {
  provider = aws.region1

  load_balancer_arn = aws_lb.web.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate.web_alb.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}
#endregion


#region backends
locals {
  web_nginx_conf = <<-EOT
    server {
      listen 443 ssl default_server;
      ssl_certificate     /etc/web/cert.pem;
      ssl_certificate_key /etc/web/key.pem;

      default_type text/plain;
      location / {
        return 200 "backend: $hostname\nsource-ip: $remote_addr\nx-forwarded-for: $http_x_forwarded_for\nhost: $host\nuri: $request_uri\n";
      }
    }
  EOT
  # on a fresh build the vm boots long before the firewalls (security nfg path) pass traffic,
  # vm-series bootstrap easily takes 20m+
  web_nginx_install = <<-EOT
    export DEBIAN_FRONTEND=noninteractive
    for i in $(seq 60); do
      apt-get update && apt-get install -y nginx && break
      sleep 60
    done
    rm -f /etc/nginx/sites-enabled/default
    cp /etc/web/nginx.conf /etc/nginx/sites-enabled/web
    systemctl reload nginx
  EOT
}

module "vms_web" {
  source    = "github.com/rweglarz/c-aws//modules/linux?ref=v1.3.2"
  providers = { aws = aws.region1 }

  for_each = local.web_azs

  name = "${var.name}-${var.region1}-web-${each.key}"

  subnet_id  = module.vpc_web.subnets["backend-${each.key}"].id
  private_ip = local.web_backend_ip[each.key]
  user_data = "#cloud-config\n${jsonencode({
    hostname         = "${var.region1}-web-${each.key}"
    manage_etc_hosts = true
    write_files = [
      {
        path        = "/etc/web/cert.pem"
        permissions = "0644"
        content     = tls_locally_signed_cert.web["backend"].cert_pem
      },
      {
        path        = "/etc/web/key.pem"
        permissions = "0600"
        content     = tls_private_key.web["backend"].private_key_pem
      },
      {
        path        = "/etc/web/nginx.conf"
        permissions = "0644"
        content     = local.web_nginx_conf
      },
    ]
    runcmd = [
      ["bash", "-c", local.web_nginx_install],
    ]
  })}"

  associate_public_ip = false

  key_name             = aws_key_pair.region1.key_name
  iam_instance_profile = aws_iam_instance_profile.ssm.name

  vpc_security_group_ids = [
    module.vpc_web.security_group_ids.private,
    module.vpc_web.security_group_ids.outbound,
  ]

  # cloud wan attachment and the backend default route
  depends_on = [
    module.vpc_web,
    aws_route_table_association.web_backend,
  ]
}
#endregion
