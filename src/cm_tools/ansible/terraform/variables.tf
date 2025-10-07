# ==============================================================================
# Terraform Variables for the Ansible Test Environment
# ==============================================================================
#
# This file defines the input variables for the Terraform configuration that
# deploys the test infrastructure for Ansible.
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
  description = "CIDR block for the public subnet in Availability Zone A."
  type        = string
  default     = "172.31.48.0/24"
}

variable "public_subnet_az_a" {
  description = "Availability Zone for the public subnet A."
  type        = string
  default     = "eu-north-1a" # TODO: Update this if you change the aws_region.
}

variable "private_subnet_cidr_a" {
  description = "CIDR block for the private subnet in Availability Zone A."
  type        = string
  default     = "172.31.49.0/24"
}

variable "private_subnet_az_a" {
  description = "Availability Zone for the private subnet A."
  type        = string
  default     = "eu-north-1a" # TODO: Update this if you change the aws_region.
}

# --- Ansible-Specific Variables ---

variable "ansible_controller_launch_template_id" {
  description = "The ID of the Launch Template for the Ansible Controller instance."
  type        = string
  default     = "lt-01d619e991404209b" # TODO: Replace with your actual Launch Template ID.
}

variable "ansible_slave_launch_template_id" {
  description = "The ID of the Launch Template for the Ansible managed node (slave) instances."
  type        = string
  default     = "lt-0b6ccd9e471e8fb49" # TODO: Replace with your actual Launch Template ID.
}

variable "monitoring_ssh_public_key" {
  description = "The public SSH key of the monitoring machine, used to enable log collection."
  type        = string
  # TODO: Replace the placeholder below with the actual public key from your monitoring instance.
  default     = "ssh-rsa AAAA... PASTE_YOUR_PUBLIC_KEY_HERE"
}

# --- Test Scale Configuration ---

variable "slave_count_b1" {
  description = "Number of Ansible managed nodes in batch 1 (used for 10-node scale test)."
  type        = number
  default     = 10 # Set to 10 for the 10-node test
}

variable "slave_count_b2" {
  description = "Number of Ansible managed nodes in batch 2 (used for 50-node scale test)."
  type        = number
  default     = 40 # Set to 40 (10+40=50) for the 50-node test
}

variable "slave_count_b3" {
  description = "Number of Ansible managed nodes in batch 3 (used for 150-node scale test)."
  type        = number
  default     = 100 # Set to 100 (50+100=150) for the 150-node test
}

# --- Tagging Configuration ---

variable "common_tags_tool_ansible" {
  description = "The value for the 'tool' tag for all Ansible-related instances."
  type        = string
  default     = "ansible"
}