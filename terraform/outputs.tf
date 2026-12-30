# ============================================================
# RoomWise Azure Capstone
# Participant ID: 33
#
# File: outputs.tf
# Purpose:
# Display important infrastructure information.
# ============================================================


# ------------------------------------------------------------
# Resource Group
# ------------------------------------------------------------

output "resource_group_name" {

  description = "Existing RoomWise resource group"

  value = data.azurerm_resource_group.roomwise_rg.name

}


# ------------------------------------------------------------
# Virtual Network
# ------------------------------------------------------------

output "vnet_name" {

  description = "RoomWise Virtual Network name"

  value = azurerm_virtual_network.roomwise_vnet.name

}


# ------------------------------------------------------------
# Subnet
# ------------------------------------------------------------

output "subnet_id" {

  description = "RoomWise subnet resource ID"

  value = azurerm_subnet.roomwise_subnet.id

}


# ------------------------------------------------------------
# Network Security Group
# ------------------------------------------------------------

output "nsg_name" {

  description = "RoomWise Network Security Group"

  value = azurerm_network_security_group.roomwise_nsg.name

}


# ------------------------------------------------------------
# VM Name
# ------------------------------------------------------------

output "vm_name" {

  description = "RoomWise Ubuntu VM name"

  value = azurerm_linux_virtual_machine.roomwise_vm.name

}


# ------------------------------------------------------------
# VM Resource ID
# ------------------------------------------------------------

# Required later for trainer pipeline authorization.

output "vm_resource_id" {

  description = "Azure resource ID of the RoomWise VM"

  value = azurerm_linux_virtual_machine.roomwise_vm.id

}


# ------------------------------------------------------------
# VM Public IP
# ------------------------------------------------------------

output "vm_public_ip" {

  description = "Public IP used for SSH tunneling"

  value = azurerm_public_ip.roomwise_pip.ip_address

}


# ------------------------------------------------------------
# VM Private IP
# ------------------------------------------------------------

output "vm_private_ip" {

  description = "Private IP of the RoomWise VM"

  value = azurerm_network_interface.roomwise_nic.private_ip_address

}


# ------------------------------------------------------------
# Managed Identity
# ------------------------------------------------------------

output "managed_identity_id" {

  description = "Trainer-provided managed identity resource ID"

  value = var.managed_identity_id

}