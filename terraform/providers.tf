# ============================================================
# RoomWise Azure Capstone
# Participant ID: 33
#
# File: providers.tf
# Purpose:
# Configure Terraform and the Microsoft Azure provider.
# ============================================================

terraform {

  # Minimum supported Terraform version.
  required_version = ">= 1.5.0"

  required_providers {

    azurerm = {
      source = "hashicorp/azurerm"

      # Use the AzureRM 4.x provider family.
      # The provider lock file will record the resolved version.
      version = "~> 4.0"
    }
  }
}


# ============================================================
# Azure Provider Configuration
# ============================================================

provider "azurerm" {

  features {}

  # Use the existing Azure subscription.
  subscription_id = var.subscription_id
}