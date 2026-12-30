# ============================================================
# RoomWise Azure Capstone
# Participant ID: 33
#
# File: variables.tf
# Purpose:
# Define configurable infrastructure parameters.
# ============================================================


# ------------------------------------------------------------
# Azure Subscription
# ------------------------------------------------------------

variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}


# ------------------------------------------------------------
# Existing Resource Group
# ------------------------------------------------------------

variable "resource_group_name" {
  description = "Existing trainer-assigned resource group"
  type        = string
  default     = "RG-Birlasoft33"
}


# ------------------------------------------------------------
# Azure Region
# ------------------------------------------------------------

variable "location" {
  description = "Approved Azure deployment region"
  type        = string
  default     = "centralindia"
}


# ------------------------------------------------------------
# Participant Identification
# ------------------------------------------------------------

variable "participant_id" {
  description = "Participant ID used in resource naming"
  type        = string
  default     = "33"
}


# ------------------------------------------------------------
# Virtual Machine Configuration
# ------------------------------------------------------------

variable "vm_size" {
  description = "Approved Azure VM size"
  type        = string
  default     = "Standard_B2s"
}


variable "admin_username" {
  description = "Linux VM administrator username"
  type        = string
  default     = "azureuser"
}


# ------------------------------------------------------------
# SSH Authentication
# ------------------------------------------------------------

variable "ssh_public_key" {
  description = "SSH public key used to access the VM"
  type        = string

  validation {
    condition = (
      startswith(trimspace(var.ssh_public_key), "ssh-rsa ") ||
      startswith(trimspace(var.ssh_public_key), "ssh-ed25519 ")
    )

    error_message = "Provide a valid SSH public key."
  }
}


# ------------------------------------------------------------
# Network Configuration
# ------------------------------------------------------------

variable "vnet_address_space" {
  description = "Address space for the RoomWise VNet"
  type        = list(string)
  default     = ["10.33.0.0/16"]
}


variable "subnet_address_prefix" {
  description = "Address prefix for the RoomWise subnet"
  type        = list(string)
  default     = ["10.33.1.0/24"]
}


# ------------------------------------------------------------
# SSH Access Restriction
# ------------------------------------------------------------

variable "allowed_ssh_cidr" {
  description = "Trainer-approved public IP/CIDR for SSH access"
  type        = string

  validation {
    condition = (
      can(cidrhost(var.allowed_ssh_cidr, 0)) &&
      var.allowed_ssh_cidr != "0.0.0.0/0"
    )

    error_message = "Provide an approved SSH CIDR. Public access from 0.0.0.0/0 is prohibited."
  }
}


# ------------------------------------------------------------
# Trainer-Provided Managed Identity
# ------------------------------------------------------------

variable "managed_identity_id" {
  description = "Resource ID of the trainer-provided user-assigned managed identity"
  type        = string

  validation {
    condition = (
      can(regex(
        "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.ManagedIdentity/userAssignedIdentities/[^/]+$",
        var.managed_identity_id
      ))
    )

    error_message = "Provide the complete resource ID of the trainer-provided user-assigned managed identity."
  }
}


# ------------------------------------------------------------
# Resource Tags
# ------------------------------------------------------------

variable "resource_tags" {
  description = "Approved tags for RoomWise resources"
  type        = map(string)

  default = {
    Project       = "RoomWise"
    ParticipantID = "33"
    ManagedBy     = "Terraform"
  }
}