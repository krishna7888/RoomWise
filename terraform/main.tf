# ============================================================
# RoomWise Azure Capstone
# Participant ID: 33
#
# File: main.tf
#
# Purpose:
# Provision the required RoomWise Azure infrastructure.
#
# Resources:
# 1. Virtual Network
# 2. Subnet
# 3. Network Security Group
# 4. SSH Security Rule
# 5. Standard Public IP
# 6. Network Interface
# 7. NSG Association
# 8. Ubuntu Linux VM with Managed OS Disk
#
# Important:
# - Uses an existing resource group.
# - Does not create managed identities.
# - Does not create Azure role assignments.
# - Does not modify other projects.
# ============================================================


# ============================================================
# 1. Existing Resource Group
# ============================================================

# Read the trainer-assigned resource group.
# Terraform will NOT create or delete this resource group.

data "azurerm_resource_group" "roomwise_rg" {

  name = var.resource_group_name

}


# ============================================================
# 2. Resource Naming
# ============================================================

locals {

  # Prefix ensures participant-specific resource names.
  resource_prefix = "roomwise${var.participant_id}"

}


# ============================================================
# 3. Virtual Network
# ============================================================

resource "azurerm_virtual_network" "roomwise_vnet" {

  name = "${local.resource_prefix}-vnet"

  location = var.location

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  address_space = var.vnet_address_space

  tags = var.resource_tags

}


# ============================================================
# 4. Subnet
# ============================================================

resource "azurerm_subnet" "roomwise_subnet" {

  name = "${local.resource_prefix}-subnet"

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  virtual_network_name = azurerm_virtual_network.roomwise_vnet.name

  address_prefixes = var.subnet_address_prefix

}


# ============================================================
# 5. Network Security Group
# ============================================================

resource "azurerm_network_security_group" "roomwise_nsg" {

  name = "${local.resource_prefix}-nsg"

  location = var.location

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  tags = var.resource_tags

}


# ============================================================
# 6. SSH Security Rule
# ============================================================

# Allow SSH only from the approved team IP address.
#
# Port 22 is required for SSH access and tunneling.
#
# HTTP, Grafana and monitoring ports are not opened publicly.

resource "azurerm_network_security_rule" "allow_ssh" {

  name = "Allow-SSH-Approved-IP"

  priority = 100

  direction = "Inbound"

  access = "Allow"

  protocol = "Tcp"

  source_port_range = "*"

  destination_port_range = "22"

  source_address_prefix = var.allowed_ssh_cidr

  destination_address_prefix = "*"

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  network_security_group_name = azurerm_network_security_group.roomwise_nsg.name

}


# ============================================================
# 7. Standard Public IP
# ============================================================

# Public IP is required for SSH access.
#
# Application and monitoring services will be accessed
# through SSH tunnels rather than public service ports.

resource "azurerm_public_ip" "roomwise_pip" {

  name = "${local.resource_prefix}-pip"

  location = var.location

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  allocation_method = "Static"

  sku = "Standard"

  tags = var.resource_tags

}


# ============================================================
# 8. Network Interface
# ============================================================

resource "azurerm_network_interface" "roomwise_nic" {

  name = "${local.resource_prefix}-nic"

  location = var.location

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  ip_configuration {

    name = "roomwise33-ipconfig"

    subnet_id = azurerm_subnet.roomwise_subnet.id

    private_ip_address_allocation = "Dynamic"

    public_ip_address_id = azurerm_public_ip.roomwise_pip.id

  }

  tags = var.resource_tags

}


# ============================================================
# 9. Associate NSG with Network Interface
# ============================================================

resource "azurerm_network_interface_security_group_association" "roomwise_nsg_association" {

  network_interface_id = azurerm_network_interface.roomwise_nic.id

  network_security_group_id = azurerm_network_security_group.roomwise_nsg.id

}


# ============================================================
# 10. Ubuntu Linux Virtual Machine
# ============================================================

resource "azurerm_linux_virtual_machine" "roomwise_vm" {

  name = "${local.resource_prefix}-vm"

  computer_name = "${local.resource_prefix}-vm"

  resource_group_name = data.azurerm_resource_group.roomwise_rg.name

  location = var.location

  size = var.vm_size

  admin_username = var.admin_username

  # Use SSH authentication instead of passwords.
  disable_password_authentication = true

  # Attach the participant-specific network interface.
  network_interface_ids = [
    azurerm_network_interface.roomwise_nic.id
  ]


  # ----------------------------------------------------------
  # SSH Public Key
  # ----------------------------------------------------------

  admin_ssh_key {

    username = var.admin_username

    public_key = var.ssh_public_key

  }


  # ----------------------------------------------------------
  # Managed OS Disk
  # ----------------------------------------------------------

  os_disk {

    name = "${local.resource_prefix}-osdisk"

    caching = "ReadWrite"

    storage_account_type = "Standard_LRS"

  }


  # ----------------------------------------------------------
  # Ubuntu Operating System Image
  # ----------------------------------------------------------

  source_image_reference {

    publisher = "Canonical"

    offer = "0001-com-ubuntu-server-jammy"

    sku = "22_04-lts-gen2"

    version = "latest"

  }


  # ----------------------------------------------------------
  # Trainer-Provided Managed Identity
  # ----------------------------------------------------------

  # Attach the existing user-assigned managed identity.
  #
  # This identity will later allow the VM to download
  # deployment artifacts from Azure Blob Storage.
  #
  # No new identity or role assignment is created.

  identity {

    type = "UserAssigned"

    identity_ids = [
      var.managed_identity_id
    ]

  }


  # ----------------------------------------------------------
  # Resource Tags
  # ----------------------------------------------------------

  tags = var.resource_tags


  # Ensure network security is associated before VM creation.
  depends_on = [
    azurerm_network_interface_security_group_association.roomwise_nsg_association
  ]

}