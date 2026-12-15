variable "resource_group_name" {
  type    = string
  default = "rg-jenkins-agent"
  validation {
    condition     = var.resource_group_name == "rg-jenkins-agent"
    error_message = "Use the dedicated agent resource group."
  }
}
variable "location" {
  type = string
}
variable "existing_subnet_id" {
  type = string
}
variable "controller_private_ip" {
  type = string
  validation {
    condition     = can(cidrnetmask("${var.controller_private_ip}/32"))
    error_message = "Enter the controller's IPv4 address without a CIDR suffix."
  }
}
variable "vm_size" {
  type    = string
  default = "Standard_D2as_v4"
}
git diff