# EC2 Instances for Vault Cluster
# 3 adet t3.large instance oluşturur

# ============================================================================
# DATA SOURCES
# ============================================================================

# Amazon Linux 2 AMI (en son sürüm)
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Mevcut VPC (default VPC kullanılacak)
data "aws_vpc" "default" {
  default = true
}

# Default VPC'deki subnet'ler
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# ============================================================================
# SECURITY GROUP
# ============================================================================

resource "aws_security_group" "vault_nodes" {
  name        = "${var.environment}-vault-nodes-sg"
  description = "Security group for Vault cluster nodes"
  vpc_id      = data.aws_vpc.default.id

  # SSH erişimi
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.ssh_allowed_cidrs
    description = "SSH access"
  }

  # Vault API (8200) - Her yerden
  ingress {
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Vault API"
  }

  # Vault Cluster (8201) - Sadece cluster içi
  ingress {
    from_port   = 8201
    to_port     = 8201
    protocol    = "tcp"
    self        = true
    description = "Vault cluster communication"
  }

  # Vault Cluster (8201) - VPC içinden
  ingress {
    from_port   = 8201
    to_port     = 8201
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.default.cidr_block]
    description = "Vault cluster from VPC"
  }

  # Outbound - Tüm trafik
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound"
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vault-nodes-sg"
  })
}

# ============================================================================
# IAM ROLE & INSTANCE PROFILE
# ============================================================================

resource "aws_iam_role" "vault_instance" {
  name = "${var.environment}-vault-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = var.common_tags
}

# SSM için policy (opsiyonel - Session Manager erişimi için)
resource "aws_iam_role_policy_attachment" "vault_ssm" {
  role       = aws_iam_role.vault_instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "vault" {
  name = "${var.environment}-vault-instance-profile"
  role = aws_iam_role.vault_instance.name
}

# ============================================================================
# EC2 INSTANCES - 3 adet Vault Node
# ============================================================================

resource "aws_instance" "vault_nodes" {
  count = var.vault_node_count

  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.vault_nodes.id]
  subnet_id              = element(data.aws_subnets.default.ids, count.index % length(data.aws_subnets.default.ids))
  iam_instance_profile   = aws_iam_instance_profile.vault.name

  root_block_device {
    volume_size           = var.root_volume_size
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(var.common_tags, {
    Name = "vault-node-${count.index + 1}"
    Role = "vault"
  })

  lifecycle {
    ignore_changes = [ami]  # AMI güncellemelerinde instance'ı rebuild etme
  }
}

# ============================================================================
# OUTPUTS
# ============================================================================

output "vault_instance_ids" {
  description = "Vault EC2 instance IDs"
  value       = aws_instance.vault_nodes[*].id
}

output "vault_private_ips" {
  description = "Vault EC2 private IPs"
  value       = aws_instance.vault_nodes[*].private_ip
}

output "vault_public_dns" {
  description = "Vault EC2 public DNS names"
  value       = aws_instance.vault_nodes[*].public_dns
}

output "ansible_inventory_content" {
  description = "Content for inventory.yaml"
  value = <<-EOT
vault_cluster:
  hosts:
%{for idx, instance in aws_instance.vault_nodes~}
    vault-node-${idx + 1}:
      ansible_host: ${instance.public_dns}
      vault_raft_node_id: vault-node-${idx + 1}
%{endfor~}
  vars:
    ansible_user: ec2-user
    ansible_ssh_private_key_file: ~/.ssh/${var.key_name}.pem
    ansible_python_interpreter: /usr/bin/python3
    
    vault_version: "1.15.4"
    vault_cluster_name: ${var.environment}-vault
    vault_ui_enabled: true
    vault_tls_disable: false
    
    vault_lb_address: ${var.environment}-vault-nlb
    vault_lb_port: 8200
EOT
}

output "security_group_id" {
  description = "Vault nodes security group ID"
  value       = aws_security_group.vault_nodes.id
}
