# AWS Network Load Balancer for HashiCorp Vault Cluster
# EC2'ler ec2.tf'de oluşturuluyor, bu dosya sadece NLB için

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# ============================================================================
# NETWORK LOAD BALANCER
# ============================================================================

resource "aws_lb" "vault" {
  name               = "${var.environment}-vault-nlb"
  internal           = var.internal_lb
  load_balancer_type = "network"
  
  # EC2'lerin bulunduğu subnet'leri kullan
  subnets = distinct([for instance in aws_instance.vault_nodes : instance.subnet_id])

  enable_cross_zone_load_balancing = true
  enable_deletion_protection       = var.enable_deletion_protection

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vault-nlb"
  })
}

# ============================================================================
# TARGET GROUPS
# ============================================================================

# Target Group - Vault API (8200)
resource "aws_lb_target_group" "vault_api" {
  name     = "${var.environment}-vault-api-tg"
  port     = 8200
  protocol = "TCP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    enabled             = true
    protocol            = "HTTPS"
    port                = "8200"
    path                = "/v1/sys/health"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
    matcher             = "200,429,473"
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vault-api-tg"
  })
}

# Target Group - Vault Cluster (8201)
resource "aws_lb_target_group" "vault_cluster" {
  name     = "${var.environment}-vault-cluster-tg"
  port     = 8201
  protocol = "TCP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    enabled             = true
    protocol            = "TCP"
    port                = "8201"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vault-cluster-tg"
  })
}

# ============================================================================
# LISTENERS
# ============================================================================

resource "aws_lb_listener" "vault_api" {
  load_balancer_arn = aws_lb.vault.arn
  port              = 8200
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vault_api.arn
  }
}

resource "aws_lb_listener" "vault_cluster" {
  count             = var.expose_cluster_port ? 1 : 0
  load_balancer_arn = aws_lb.vault.arn
  port              = 8201
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vault_cluster.arn
  }
}

# ============================================================================
# TARGET GROUP ATTACHMENTS
# ============================================================================

resource "aws_lb_target_group_attachment" "vault_api" {
  count            = var.vault_node_count
  target_group_arn = aws_lb_target_group.vault_api.arn
  target_id        = aws_instance.vault_nodes[count.index].id
  port             = 8200
}

resource "aws_lb_target_group_attachment" "vault_cluster" {
  count            = var.expose_cluster_port ? var.vault_node_count : 0
  target_group_arn = aws_lb_target_group.vault_cluster.arn
  target_id        = aws_instance.vault_nodes[count.index].id
  port             = 8201
}
