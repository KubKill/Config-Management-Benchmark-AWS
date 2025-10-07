# ==============================================================================
# Terraform Variables for the SaltStack Test Environment
# ==============================================================================
#
# This file defines the input variables for the Terraform configuration that
# deploys the test infrastructure for SaltStack.
#
# ACTION REQUIRED:
# Before running, review the default values and update the placeholders marked
# with "TODO" to match your AWS environment and SSH keys.
#

# --- General AWS Settings ---

variable "aws_region" {
  description = "The AWS region where resources will be deployed."
  type        = string
  default     = "eu-north-1" # TODO: Verify this is your target region.
}

variable "vpc_id" {
  description = "The ID of the existing VPC where resources will be created."
  type        = string
  default     = "vpc-0c0d9e35f7b400921" # TODO: Replace with your actual VPC ID.
}

# --- Network Configuration ---

variable "public_subnet_cidr_a" {
  description = "CIDR block for the public subnet."
  type        = string
  default     = "172.31.48.0/24"
}

variable "public_subnet_az_a" {
  description = "Availability Zone for the public subnet. Must exist in the selected aws_region."
  type        = string
  default     = "eu-north-1a" # TODO: Update this if you change the aws_region.
}

variable "private_subnet_cidr_a" {
  description = "CIDR block for the private subnet."
  type        = string
  default     = "172.31.49.0/24"
}

variable "private_subnet_az_a" {
  description = "Availability Zone for the private subnet. Must exist in the selected aws_region."
  type        = string
  default     = "eu-north-1a" # TODO: Update this if you change the aws_region.
}

# --- SaltStack-Specific Variables ---

variable "master_launch_template_id" {
  description = "The ID of the Launch Template for the Salt Master instance."
  type        = string
  default     = "lt-0029308ad2add55f2" # TODO: Replace with your actual Launch Template ID.
}

variable "minion_launch_template_id" {
  description = "The ID of the Launch Template for the Salt Minion instances."
  type        = string
  default     = "lt-01c1a0f5754814344" # TODO: Replace with your actual Launch Template ID.
}

# --- SSH Key Configuration ---

variable "monitoring_ssh_public_key" {
  description = "The public SSH key of the monitoring machine, used to enable log collection from the master."
  type        = string
  # TODO: Replace the placeholder below with the actual public key from your monitoring instance.
  default     = "ssh-rsa AAAA... PASTE_YOUR_PUBLIC_KEY_HERE"
}

# --- Test Scale Configuration ---

variable "minion_count_b1" {
  description = "Number of Salt minions in batch 1 (used for 10-node scale test)."
  type        = number
  default     = 10
}

variable "minion_count_b2" {
  description = "Number of Salt minions in batch 2 (used for 50-node scale test)."
  type        = number
  default     = 40
}

variable "minion_count_b3" {
  description = "Number of Salt minions in batch 3 (used for 150-node scale test)."
  type        = number
  default     = 100
}

# --- Tagging Configuration ---

variable "common_tags" {
  description = "A map of common tags to apply to all instances."
  type        = map(string)
  default = {
    "monitored" = "yes"
    "tool"      = "saltstack"
  }
}