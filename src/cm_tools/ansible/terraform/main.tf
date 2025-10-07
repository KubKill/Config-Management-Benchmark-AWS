# ==============================================================================
# Terraform Configuration for the Ansible Test Environment
# ==============================================================================
#
# This file defines the AWS infrastructure required to run the performance
# and scalability benchmarks for Ansible. It creates the network resources,
# the IAM role for the controller, the controller instance itself,
# and the managed node instances.
#

provider "aws" {
  region = var.aws_region
}

# ==============================================================================
# NETWORK RESOURCES
# ==============================================================================

# Data source to find the existing Internet Gateway for the specified VPC.
data "aws_internet_gateway" "existing_igw" {
  filter {
    name   = "attachment.vpc-id"
    values = [var.vpc_id]
  }
}

# --- Public Subnet ---
# This subnet is for resources that need direct internet access,
# such as the Ansible Controller and the NAT Gateway.
resource "aws_subnet" "public_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.public_subnet_cidr_a
  availability_zone       = var.public_subnet_az_a
  map_public_ip_on_launch = true
  tags                    = { Name = "Benchmark-PublicSubnet-Ansible" }
}

resource "aws_route_table" "public_rt" {
  vpc_id = var.vpc_id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = data.aws_internet_gateway.existing_igw.id
  }
  tags = { Name = "Benchmark-PublicRouteTable-Ansible" }
}

resource "aws_route_table_association" "public_subnet_a_assoc" {
  subnet_id      = aws_subnet.public_subnet_a.id
  route_table_id = aws_route_table.public_rt.id
}

# --- NAT Gateway ---
# The NAT Gateway allows instances in the private subnet to initiate outbound
# traffic to the internet (e.g., for package installation).
resource "aws_eip" "nat_eip_a" {
  domain = "vpc"
  tags   = { Name = "Benchmark-NAT-EIP-Ansible" }
}

resource "aws_nat_gateway" "nat_gw_a" {
  allocation_id = aws_eip.nat_eip_a.id
  subnet_id     = aws_subnet.public_subnet_a.id
  tags          = { Name = "Benchmark-NAT-Gateway-Ansible" }
}

# --- Private Subnet ---
# This subnet is for the managed nodes, which do not need public IP addresses.
resource "aws_subnet" "private_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.private_subnet_cidr_a
  availability_zone       = var.private_subnet_az_a
  map_public_ip_on_launch = false
  tags                    = { Name = "Benchmark-PrivateSubnet-Ansible" }
}

resource "aws_route_table" "private_rt_a" {
  vpc_id = var.vpc_id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_gw_a.id
  }
  tags = { Name = "Benchmark-PrivateRouteTable-Ansible" }
}

resource "aws_route_table_association" "private_subnet_a_assoc" {
  subnet_id      = aws_subnet.private_subnet_a.id
  route_table_id = aws_route_table.private_rt_a.id
}

# ==============================================================================
# IAM ROLES & POLICIES
# ==============================================================================

# 1. IAM Role definition for the Ansible Controller instance.
resource "aws_iam_role" "ansible_controller_role" {
  name = "AnsibleControllerEC2Role"
  # This trust policy allows the EC2 service to assume this role.
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [
      {
        Action    = "sts:AssumeRole",
        Effect    = "Allow",
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
  tags = { Name = "Role-AnsibleController" }
}

# 2. Attach the AWS-managed read-only policy to the role.
# This allows the Ansible dynamic inventory to query the AWS API.
resource "aws_iam_role_policy_attachment" "ansible_controller_read_only" {
  role       = aws_iam_role.ansible_controller_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess"
}

# 3. Create an Instance Profile to wrap the role, making it attachable to an EC2 instance.
resource "aws_iam_instance_profile" "ansible_controller_profile" {
  name = "AnsibleControllerEC2Profile"
  role = aws_iam_role.ansible_controller_role.name
}

# ==============================================================================
# EC2 INSTANCES
# ==============================================================================

# --- ANSIBLE CONTROLLER INSTANCE ---
resource "aws_instance" "ansible_controller" {
  launch_template {
    id = var.ansible_controller_launch_template_id
  }
  # Place the Ansible Controller in the public subnet to give it a public IP.
  subnet_id = aws_subnet.public_subnet_a.id

  # Assign the IAM role via the instance profile.
  # This overrides any role defined in the Launch Template.
  iam_instance_profile = aws_iam_instance_profile.ansible_controller_profile.name

  user_data = <<-EOF
              #!/bin/bash
              set -e
              
              # Add the public key from the monitoring machine to allow log collection via SCP/SSH.
              SSH_PUBLIC_KEY_CONTENT="${var.monitoring_ssh_public_key}"
              SSH_USER="ubuntu"
              SSH_USER_HOME="/home/$${SSH_USER}"
              SSH_DIR="$${SSH_USER_HOME}/.ssh"
              AUTH_KEYS_FILE="$${SSH_DIR}/authorized_keys"

              if id "$${SSH_USER}" &>/dev/null; then
                sudo mkdir -p "$${SSH_DIR}"
                sudo chmod 700 "$${SSH_DIR}"
                echo "$${SSH_PUBLIC_KEY_CONTENT}" | sudo tee -a "$${AUTH_KEYS_FILE}" > /dev/null
                sudo chmod 600 "$${AUTH_KEYS_FILE}"
                sudo chown -R $${SSH_USER}:$${SSH_USER} "$${SSH_DIR}"
                logger -s "USER_DATA: Monitoring machine's public key added for user $${SSH_USER}."
              fi
              EOF
  
  tags = {
    Name      = "Ansible Controller"
    role      = "master" # Using "master" for consistency across tools
    monitored = "yes"
    tool      = var.common_tags_tool_ansible
  }
}

# --- ANSIBLE MANAGED NODES (SLAVES) ---
# These instances are placed in the private subnet.

resource "aws_instance" "ansible_slave_b1" {
  count = var.slave_count_b1

  launch_template {
    id = var.ansible_slave_launch_template_id
  }
  subnet_id = aws_subnet.private_subnet_a.id

  # This user_data script standardizes the test environment by disabling
  # background services that could interfere with performance measurements.
  user_data = <<-EOF
              #!/bin/bash
              set -e
              echo "Disabling background services (apt-daily, unattended-upgrades, snapd)..."
              sudo systemctl stop unattended-upgrades.service || true
              sudo systemctl disable unattended-upgrades.service || true
              sudo systemctl stop apt-daily.timer || true
              sudo systemctl disable apt-daily.timer || true
              sudo systemctl stop apt-daily-upgrade.timer || true
              sudo systemctl disable apt-daily-upgrade.timer || true
              sudo systemctl mask unattended-upgrades.service || true
              sudo systemctl stop snapd.service || true
              sudo systemctl disable snapd.service || true
              sudo systemctl mask snapd.service || true
              EOF
  
  tags = {
    Name      = "Ansible Slave B1-${count.index + 1}"
    role      = "slave" # Or "managed_node"
    monitored = "yes"
    tool      = var.common_tags_tool_ansible
    batch     = "1"
  }
}

resource "aws_instance" "ansible_slave_b2" {
  count = var.slave_count_b2
  launch_template { id = var.ansible_slave_launch_template_id }
  subnet_id = aws_subnet.private_subnet_a.id
  user_data = <<-EOF
              #!/bin/bash
              set -e
              echo "Disabling background services (apt-daily, unattended-upgrades, snapd)..."
              sudo systemctl stop unattended-upgrades.service || true
              # ... (rest of the script is identical, so it's omitted for brevity)
              # In a real-world scenario, this would be a template file.
              sudo systemctl disable unattended-upgrades.service || true
              sudo systemctl stop apt-daily.timer || true
              sudo systemctl disable apt-daily.timer || true
              sudo systemctl stop apt-daily-upgrade.timer || true
              sudo systemctl disable apt-daily-upgrade.timer || true
              sudo systemctl mask unattended-upgrades.service || true
              sudo systemctl stop snapd.service || true
              sudo systemctl disable snapd.service || true
              sudo systemctl mask snapd.service || true
              EOF
  tags = {
    Name      = "Ansible Slave B2-${count.index + 1}"
    role      = "slave"
    monitored = "yes"
    tool      = var.common_tags_tool_ansible
    batch     = "2"
  }
}

resource "aws_instance" "ansible_slave_b3" {
  count = var.slave_count_b3
  launch_template { id = var.ansible_slave_launch_template_id }
  subnet_id = aws_subnet.private_subnet_a.id
  user_data = <<-EOF
              #!/bin/bash
              set -e
              echo "Disabling background services (apt-daily, unattended-upgrades, snapd)..."
              # ... (script is identical)
              sudo systemctl stop unattended-upgrades.service || true
              sudo systemctl disable unattended-upgrades.service || true
              sudo systemctl stop apt-daily.timer || true
              sudo systemctl disable apt-daily.timer || true
              sudo systemctl stop apt-daily-upgrade.timer || true
              sudo systemctl disable apt-daily-upgrade.timer || true
              sudo systemctl mask unattended-upgrades.service || true
              sudo systemctl stop snapd.service || true
              sudo systemctl disable snapd.service || true
              sudo systemctl mask snapd.service || true
              EOF
  tags = {
    Name      = "Ansible Slave B3-${count.index + 1}"
    role      = "slave"
    monitored = "no"
    tool      = var.common_tags_tool_ansible
    batch     = "3"
  }
}