output "agent_private_ip" {
  value = azurerm_network_interface.agent.private_ip_address
}
output "agent_vm_name" {
  value = azurerm_linux_virtual_machine.agent.name
}
output "agent_resource_group" {
  value = var.resource_group_name
}
