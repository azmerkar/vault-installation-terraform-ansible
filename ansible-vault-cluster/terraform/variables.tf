# Terraform Variables for Vault Cluster
# EC2 + NLB için tüm değişkenler

variable "aws_region" {
  description = "AWS Region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (e.g., production, staging)"
  type        = string
  default     = "production"
}

# ============================================================================
# EC2 SETTINGS
# ============================================================================

variable "vault_node_count" {
  description = "Number of Vault nodes to create"
  type        = number
  default     = 3
}

variable "instance_type" {
  description = "EC2 instance type for Vault nodes"
  type        = string
  default     = "t3.large"
}

variable "key_name" {
  description = "SSH key pair name (must exist in AWS)"
  type        = string
  default     = "hashcicoprvaultkeypair"
}

variable "root_volume_size" {
  description = "Root volume size in GB"
  type        = number
  default     = 30
}

variable "ssh_allowed_cidrs" {
  description = "CIDR blocks allowed for SSH access"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Production'da kendi IP'nizi kullanın
}

# ============================================================================
# NLB SETTINGS
# ============================================================================

variable "internal_lb" {
  description = "Whether the NLB is internal (true) or internet-facing (false)"
  type        = bool
  default     = false
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection for the NLB"
  type        = bool
  default     = false
}

variable "expose_cluster_port" {
  description = "Whether to expose port 8201 (cluster communication) on NLB"
  type        = bool
  default     = false
}

# ============================================================================
# TAGS
# ============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project   = "vault-cluster"
    ManagedBy = "terraform"
  }
}
