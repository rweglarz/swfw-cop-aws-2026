output "vms" {
  value = {
    "${var.region1}" = { for k,v in module.vms_region1: k => v.id }
  }
}
