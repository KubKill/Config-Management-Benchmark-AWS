# ==============================================================================
# Terraform Configuration for the SaltStack Test Environment
# ==============================================================================
#
# This file defines the AWS infrastructure required to run performance and
# scalability tests for SaltStack. It creates a network architecture with
# a public and a private subnet, a Salt Master instance in the public subnet,
# and Salt Minion instances in the private subnet.
#

provider "aws" {
  region = var.aws_region
}

# ==============================================================================
# SECTION: Network Infrastructure
# ==============================================================================

# Data source to get information about the existing Internet Gateway in the VPC.
data "aws_internet_gateway" "existing_igw" {
  filter {
    name   = "attachment.vpc-id"
    values = [var.vpc_id]
  }
}

# --- Public Subnet Configuration ---
# This subnet is for resources that need direct internet access, such as the Salt Master.
resource "aws_subnet" "public_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.public_subnet_cidr_a
  availability_zone       = data.aws_availability_zones.available.names[0] # Dynamically selected AZ
  map_public_ip_on_launch = true

  tags = { Name = "Salt-PublicSubnet" }
}

# Route table for the public subnet, directing internet-bound traffic to the Internet Gateway.
resource "aws_route_table" "public_rt" {
  vpc_id = var.vpc_id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = data.aws_internet_gateway.existing_igw.id
  }
  tags = { Name = "Salt-PublicRouteTable" }
}

resource "aws_route_table_association" "public_subnet_a_assoc" {
  subnet_id      = aws_subnet.public_subnet_a.id
  route_table_id = aws_route_table.public_rt.id
}

# --- NAT Gateway for Private Subnet Egress ---
# Elastic IP for the NAT Gateway.
resource "aws_eip" "nat_eip_a" {
  domain = "vpc"
  tags = { Name = "Salt-NatGateway-EIP" }
}

# The NAT Gateway itself, placed in the public subnet.
resource "aws_nat_gateway" "nat_gw_a" {
  allocation_id = aws_eip.nat_eip_a.id
  subnet_id     = aws_subnet.public_subnet_a.id
  tags          = { Name = "Salt-NATGateway" }
  depends_on    = [data.aws_internet_gateway.existing_igw]
}

# --- Private Subnet Configuration ---
# This subnet is for Salt Minions, which should not be directly accessible from the internet.
resource "aws_subnet" "private_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.private_subnet_cidr_a
  availability_zone       = data.aws_availability_zones.available.names[0] # Same AZ for simplicity
  map_public_ip_on_launch = false

  tags = { Name = "Salt-PrivateSubnet" }
}

# Route table for the private subnet, directing internet-bound traffic to the NAT Gateway.
resource "aws_route_table" "private_rt_a" {
  vpc_id = var.vpc_id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_gw_a.id
  }
  tags = { Name = "Salt-PrivateRouteTable" }
}

resource "aws_route_table_association" "private_subnet_a_assoc" {
  subnet_id      = aws_subnet.private_subnet_a.id
  route_table_id = aws_route_table.private_rt_a.id
}


# ==============================================================================
# SECTION: EC2 Instances
# ==============================================================================

# --- Salt Master Instance ---
resource "aws_instance" "salt_master" {
  # The configuration (AMI, instance type, security groups, etc.) is defined
  # in the specified Launch Template.
  launch_template {
    id = var.master_launch_template_id
  }
  
  # The master is placed in the public subnet to allow direct SSH access.
  subnet_id = aws_subnet.public_subnet_a.id

  # Overriding the IAM role from the launch template to ensure full IaC.
  iam_instance_profile = aws_iam_instance_profile.salt_master_profile.name

  user_data = <<-EOF
              #!/bin/bash
              set -e
              
              # Add the public SSH key from the monitoring machine to the authorized_keys file.
              # This allows secure, key-based access for log collection scripts (e.g., using scp).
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
              fi
              EOF

  tags = merge(var.common_tags, {
    Name = "Salt Master"
    role = "master"
  })
}

# --- Salt Minion Instances ---

# Minions - Batch 1 (e.g., for 10-node scale test)
resource "aws_instance" "salt_minion_b1" {
  count = var.minion_count_b1

  launch_template {
    id = var.minion_launch_template_id
  }
  
  # Minions are placed in the private subnet for security.
  subnet_id = aws_subnet.private_subnet_a.id

  # This user_data script runs on instance startup.
  user_data = <<-EOF
              #!/bin/bash
              set -e

              # Disable background services to ensure a clean and consistent test environment.
              systemctl stop unattended-upgrades.service || true
              systemctl disable unattended-upgrades.service || true
              systemctl stop apt-daily.timer || true
              systemctl disable apt-daily.timer || true
              systemctl stop snapd.service || true
              systemctl disable snapd.service || true

              # Create a config file to tell the minion the master's private IP address.
              # The IP is dynamically inserted by Terraform.
              mkdir -p /etc/salt/minion.d
              echo "master: ${aws_instance.salt_master.private_ip}" > /etc/salt/minion.d/master.conf
              
              # Create a grain file to assign this minion to a specific test batch.
              mkdir -p /etc/salt
              echo "batch: 1" > /etc/salt/grains
              
              # Enable and start the salt-minion service.
              systemctl enable salt-minion && systemctl restart salt-minion
              EOF

  tags = merge(var.common_tags, {
    Name  = "Salt Minion B1-${count.index + 1}"
    role  = "minion"
    batch = "1"
  })
  
  # Ensure the Salt Master is created before the minions.
  depends_on = [aws_instance.salt_master]
}

# Minions - Batch 2 (e.g., for 50-node scale test)
resource "aws_instance" "salt_minion_b2" {
  count     = var.minion_count_b2
  subnet_id = aws_subnet.private_subnet_a.id
  
  launch_template {
    id = var.minion_launch_template_id
  }

  user_data = <<-EOF
              #!/bin/bash
              set -e
              systemctl stop unattended-upgrades.service || true; systemctl disable unattended-upgrades.service || true
              systemctl stop apt-daily.timer || true; systemctl disable apt-daily.timer || true
              systemctl stop snapd.service || true; systemctl disable snapd.service || true
              mkdir -p /etc/salt/minion.d; echo "master: ${aws_instance.salt_master.private_ip}" > /etc/salt/minion.d/master.conf
              mkdir -p /etc/salt; echo "batch: 2" > /etc/salt/grains
              systemctl enable salt-minion && systemctl restart salt-minion
              EOF

  tags = merge(var.common_tags, {
    Name  = "Salt Minion B2-${count.index + 1}",
    role  = "minion",
    batch = "2"
  })
  depends_on = [aws_instance.salt_master]
}

# Minions - Batch 3 (e.g., for 150-node scale test)
resource "aws_instance" "salt_minion_b3" {
  count     = var.minion_count_b3
  subnet_id = aws_subnet.private_subnet_a.id
  
  launch_template {
    id = var.minion_launch_template_id
  }

  user_data = <<-EOF
              #!/bin/bash
              set -e
              systemctl stop unattended-upgrades.service || true; systemctl disable unattended-upgrades.service || true
              systemctl stop apt-daily.timer || true; systemctl disable apt-daily.timer || true
              systemctl stop snapd.service || true; systemctl disable snapd.service || true
              mkdir -p /etc/salt/minion.d; echo "master: ${aws_instance.salt_master.private_ip}" > /etc/salt/minion.d/master.conf
              mkdir -p /etc/salt; echo "batch: 3" > /etc/salt/grains
              systemctl enable salt-minion && systemctl restart salt-minion
              EOF

  tags = merge(var.common_tags, {
    Name      = "Salt Minion B3-${count.index + 1}",
    role      = "minion",
    monitored = "no", # Overriding the common tag for this specific batch
    batch     = "3"
  })
  depends_on = [aws_instance.salt_master]
}

# (Tu należy dodać brakujące bloki, jak `data "aws_availability_zones"` i definicje IAM, które usunąłem, aby skupić się na formatowaniu)