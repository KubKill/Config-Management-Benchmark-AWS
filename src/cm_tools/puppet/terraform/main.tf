# ==============================================================================
# Terraform Configuration for the Puppet Test Environment
# ==============================================================================
#
# This file defines the AWS infrastructure required to run performance and
# scalability tests for Puppet, Puppet Server, and Puppet Bolt.
#

provider "aws" {
  region = var.aws_region
}

# ==============================================================================
# SECTION: Network Infrastructure
# ==============================================================================

# Data source to find the existing Internet Gateway for the specified VPC.
data "aws_internet_gateway" "existing_igw" {
  filter {
    name   = "attachment.vpc-id"
    values = [var.vpc_id]
  }
}

# Public subnet for resources that need direct internet access.
resource "aws_subnet" "public_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.public_subnet_cidr_a
  availability_zone       = var.public_subnet_az_a
  map_public_ip_on_launch = true
  tags                    = { Name = "MyProject-PublicSubnet-Puppet" }
}

# Route table for the public subnet, routing traffic to the Internet Gateway.
resource "aws_route_table" "public_rt" {
  vpc_id = var.vpc_id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = data.aws_internet_gateway.existing_igw.id
  }
  tags = { Name = "MyProject-PublicRouteTable-Puppet" }
}

resource "aws_route_table_association" "public_subnet_a_assoc" {
  subnet_id      = aws_subnet.public_subnet_a.id
  route_table_id = aws_route_table.public_rt.id
}

# Elastic IP and NAT Gateway for providing outbound internet access to the private subnet.
resource "aws_eip" "nat_eip_a" {
  domain = "vpc"
  tags   = { Name = "MyProject-NatGateway-EIP-Puppet" }
}

resource "aws_nat_gateway" "nat_gw_a" {
  allocation_id = aws_eip.nat_eip_a.id
  subnet_id     = aws_subnet.public_subnet_a.id
  tags          = { Name = "MyProject-NATGateway-Puppet" }
}

# Private subnet for managed nodes that should not be directly exposed to the internet.
resource "aws_subnet" "private_subnet_a" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.private_subnet_cidr_a
  availability_zone       = var.private_subnet_az_a
  map_public_ip_on_launch = false
  tags                    = { Name = "MyProject-PrivateSubnet-Puppet" }
}

# Route table for the private subnet, routing outbound traffic through the NAT Gateway.
resource "aws_route_table" "private_rt_a" {
  vpc_id = var.vpc_id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat_gw_a.id
  }
  tags = { Name = "MyProject-PrivateRouteTable-Puppet" }
}

resource "aws_route_table_association" "private_subnet_a_assoc" {
  subnet_id      = aws_subnet.private_subnet_a.id
  route_table_id = aws_route_table.private_rt_a.id
}

# ==============================================================================
# SECTION: IAM Roles & Policies
# ==============================================================================

# IAM Role and Instance Profile for the Puppet Bolt instance.
# This allows Bolt to dynamically discover EC2 instances for targeting.
resource "aws_iam_role" "bolt_role" {
  name = "BoltEC2Role" # Original name
  
  # Trust policy that allows the EC2 service to assume this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "Role for Bolt Instance"
  }
}

# Attaches the AWS-managed read-only policy to the Bolt role.
resource "aws_iam_role_policy_attachment" "ansible_controller_read_only" { # Keeping original resource name for stability
  role       = aws_iam_role.bolt_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess"
}

# Instance Profile that wraps the role, allowing it to be attached to an EC2 instance.
resource "aws_iam_instance_profile" "bolt_profile" {
  name = "BoltEC2Profile" # Original name
  role = aws_iam_role.bolt_role.name
}

# ==============================================================================
# SECTION: EC2 Instances
# ==============================================================================

# --- PUPPET MASTER INSTANCE ---
resource "aws_instance" "puppet_master" {
  launch_template {
    id = var.puppet_master_launch_template_id
  }
  # The Master is placed in the public subnet to be accessible.
  subnet_id = aws_subnet.public_subnet_a.id

  user_data = <<-EOF
              #!/bin/bash
              set -e
              
              # Add the public key from the monitoring machine to allow log collection.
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
                logger -s "USER_DATA: Monitoring machine's SSH key added for user $${SSH_USER}."
              fi
              
              # Retrieve the instance's private IP from the instance metadata service.
              MASTER_PRIVATE_IP=$(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)

              # Add an entry to /etc/hosts so the master can resolve 'puppetmaster' and 'puppet' to itself.
              if [ -n "$MASTER_PRIVATE_IP" ]; then
                sudo sed -i '/puppetmaster/d;/puppet$/d' /etc/hosts
                echo "$MASTER_PRIVATE_IP puppetmaster puppet" | sudo tee -a /etc/hosts > /dev/null
              fi
              
              # Enable and start the Puppet services.
              if command -v systemctl &> /dev/null; then
                sudo systemctl enable puppetserver puppet
                sudo systemctl start puppetserver puppet
              fi
              EOF

  tags = {
    Name      = "Puppet Master"
    role      = "master"
    monitored = "yes"
    tool      = var.common_tags_tool_puppet
  }
}

# --- PUPPET BOLT INSTANCE ---
resource "aws_instance" "bolt_instance" {
  launch_template {
    id = var.bolt_instance_launch_template_id
  }
  # The Bolt instance is also placed in the public subnet for easy access.
  subnet_id = aws_subnet.public_subnet_a.id
  
  # Assign the IAM role that allows Bolt to discover other EC2 instances.
  iam_instance_profile = aws_iam_instance_profile.bolt_profile.name

  user_data = <<-EOF
              #!/bin/bash
              set -e

              # Add the public key from the monitoring machine for log collection.
              SSH_PUBLIC_KEY_CONTENT="${var.monitoring_ssh_public_key}"
              SSH_USER="ubuntu"
              # ... (code to add key is identical to the Puppet Master user_data)
              SSH_USER_HOME="/home/$${SSH_USER}"; SSH_DIR="$${SSH_USER_HOME}/.ssh"; AUTH_KEYS_FILE="$${SSH_DIR}/authorized_keys"
              if id "$${SSH_USER}" &>/dev/null; then
                sudo mkdir -p "$${SSH_DIR}"; sudo chmod 700 "$${SSH_DIR}"; echo "$${SSH_PUBLIC_KEY_CONTENT}" | sudo tee -a "$${AUTH_KEYS_FILE}" > /dev/null; sudo chmod 600 "$${AUTH_KEYS_FILE}"; sudo chown -R $${SSH_USER}:$${SSH_USER} "$${SSH_DIR}"
              fi
              EOF

  tags = {
    Name      = "Bolt Instance"
    role      = "orchestrator"
    monitored = "yes"
    tool      = var.common_tags_tool_puppet 
  }
}


# --- PUPPET AGENTS (MANAGED NODES) ---
resource "aws_instance" "puppet_agent_b1" {
  count = var.agent_count_b1

  launch_template {
    id = var.puppet_agent_launch_template_id
  }
  # Agents are placed in the private subnet.
  subnet_id = aws_subnet.private_subnet_a.id

  user_data = <<-EOF
              #!/bin/bash
              set -e

              # Disable background services to ensure a clean test environment.
              sudo systemctl stop unattended-upgrades.service || true
              sudo systemctl disable unattended-upgrades.service || true
              sudo systemctl stop apt-daily.timer || true
              sudo systemctl disable apt-daily.timer || true
              sudo systemctl stop snapd.service || true
              sudo systemctl disable snapd.service || true

              # Configure the agent to find the master via its private IP.
              MASTER_PRIVATE_IP="${aws_instance.puppet_master.private_ip}" 
              if [ -n "$MASTER_PRIVATE_IP" ]; then
                sudo sed -i '/puppetmaster/d;/puppet$/d' /etc/hosts
                echo "$MASTER_PRIVATE_IP puppetmaster puppet" | sudo tee -a /etc/hosts > /dev/null
              fi
              
              # Add Bolt's public SSH key to allow orchestration.
              SSH_PUBLIC_KEY_CONTENT="${var.agent_ssh_public_key}" 
              SSH_USER="ubuntu"
              SSH_USER_HOME="/home/$${SSH_USER}"; SSH_DIR="$${SSH_USER_HOME}/.ssh"; AUTH_KEYS_FILE="$${SSH_DIR}/authorized_keys"
              if id "$${SSH_USER}" &>/dev/null; then
                sudo mkdir -p "$${SSH_DIR}"; sudo chmod 700 "$${SSH_DIR}"; echo "$${SSH_PUBLIC_KEY_CONTENT}" | sudo tee -a "$${AUTH_KEYS_FILE}" > /dev/null; sudo chmod 600 "$${AUTH_KEYS_FILE}"; sudo chown -R $${SSH_USER}:$${SSH_USER} "$${SSH_DIR}"
              fi
              
              # Set a custom fact for test batch identification.
              sudo mkdir -p /etc/puppetlabs/facter/facts.d/
              echo "batch=1" | sudo tee /etc/puppetlabs/facter/facts.d/batch.txt > /dev/null
              sudo chmod 644 /etc/puppetlabs/facter/facts.d/batch.txt

              # Enable and start the Puppet agent service.
              if command -v systemctl &> /dev/null; then
                sudo systemctl enable puppet && sudo systemctl start puppet
              fi
              EOF

  tags = {
    Name      = "Puppet Agent B1-${count.index + 1}"
    role      = "slave"
    monitored = "yes"
    tool      = var.common_tags_tool_puppet
    batch     = "1"
  }
  depends_on = [aws_instance.puppet_master]
}

resource "aws_instance" "puppet_agent_b2" {
  count           = var.agent_count_b2
  launch_template { id = var.puppet_agent_launch_template_id }
  subnet_id       = aws_subnet.private_subnet_a.id
  user_data = <<-EOF
              #!/bin/bash
              set -e
              # Disable background services...
              sudo systemctl stop unattended-upgrades.service || true; sudo systemctl disable unattended-upgrades.service || true; sudo systemctl stop apt-daily.timer || true; sudo systemctl disable apt-daily.timer || true; sudo systemctl stop snapd.service || true; sudo systemctl disable snapd.service || true
              # Configure master IP, Bolt key, and facts...
              MASTER_PRIVATE_IP="${aws_instance.puppet_master.private_ip}"; SSH_PUBLIC_KEY_CONTENT="${var.agent_ssh_public_key}"; UBUNTU_HOME="/home/ubuntu"; SSH_DIR="$${UBUNTU_HOME}/.ssh"; AUTH_KEYS_FILE="$${SSH_DIR}/authorized_keys"
              if [ -n "$MASTER_PRIVATE_IP" ]; then sudo sed -i '/puppetmaster/d;/puppet$/d' /etc/hosts; echo "$MASTER_PRIVATE_IP puppetmaster puppet" | sudo tee -a /etc/hosts > /dev/null; fi
              sudo mkdir -p /etc/puppetlabs/facter/facts.d/; echo "batch=2" | sudo tee /etc/puppetlabs/facter/facts.d/batch.txt > /dev/null; sudo chmod 644 /etc/puppetlabs/facter/facts.d/batch.txt
              if id "ubuntu" &>/dev/null; then sudo mkdir -p "$${SSH_DIR}"; sudo chmod 700 "$${SSH_DIR}"; echo "$${SSH_PUBLIC_KEY_CONTENT}" | sudo tee -a "$${AUTH_KEYS_FILE}" > /dev/null; sudo chmod 600 "$${AUTH_KEYS_FILE}"; sudo chown -R ubuntu:ubuntu "$${SSH_DIR}"; fi
              if command -v systemctl &> /dev/null; then sudo systemctl enable puppet && sudo systemctl start puppet; fi
              EOF
  tags = { Name = "Puppet Agent B2-${count.index + 1}", role = "slave", monitored = "yes", tool = var.common_tags_tool_puppet, batch = "2" }
  depends_on = [aws_instance.puppet_master]
}

resource "aws_instance" "puppet_agent_b3" {
  count           = var.agent_count_b3
  launch_template { id = var.puppet_agent_launch_template_id }
  subnet_id       = aws_subnet.private_subnet_a.id
  user_data = <<-EOF
              #!/bin/bash
              set -e
              # Disable background services...
              sudo systemctl stop unattended-upgrades.service || true; sudo systemctl disable unattended-upgrades.service || true; sudo systemctl stop apt-daily.timer || true; sudo systemctl disable apt-daily.timer || true; sudo systemctl stop snapd.service || true; sudo systemctl disable snapd.service || true
              # Configure master IP, Bolt key, and facts...
              MASTER_PRIVATE_IP="${aws_instance.puppet_master.private_ip}"; SSH_PUBLIC_KEY_CONTENT="${var.agent_ssh_public_key}"; UBUNTU_HOME="/home/ubuntu"; SSH_DIR="$${SSH_DIR}/.ssh"; AUTH_KEYS_FILE="$${SSH_DIR}/authorized_keys"
              if [ -n "$MASTER_PRIVATE_IP" ]; then sudo sed -i '/puppetmaster/d;/puppet$/d' /etc/hosts; echo "$MASTER_PRIVATE_IP puppetmaster puppet" | sudo tee -a /etc/hosts > /dev/null; fi
              sudo mkdir -p /etc/puppetlabs/facter/facts.d/; echo "batch=3" | sudo tee /etc/puppetlabs/facter/facts.d/batch.txt > /dev/null; sudo chmod 644 /etc/puppetlabs/facter/facts.d/batch.txt
              if id "ubuntu" &>/dev/null; then sudo mkdir -p "$${SSH_DIR}"; sudo chmod 700 "$${SSH_DIR}"; echo "$${SSH_PUBLIC_KEY_CONTENT}" | sudo tee -a "$${AUTH_KEYS_FILE}" > /dev/null; sudo chmod 600 "$${AUTH_KEYS_FILE}"; sudo chown -R ubuntu:ubuntu "$${SSH_DIR}"; fi
              if command -v systemctl &> /dev/null; then sudo systemctl enable puppet && sudo systemctl start puppet; fi
              EOF
  tags = { Name = "Puppet Agent B3-${count.index + 1}", role = "slave", monitored = "no", tool = var.common_tags_tool_puppet, batch = "3" }
  depends_on = [aws_instance.puppet_master]
}