# Terraform Outputs

# ============================================================================
# NLB OUTPUTS
# ============================================================================

output "nlb_dns_name" {
  description = "DNS name of the Network Load Balancer"
  value       = aws_lb.vault.dns_name
}

output "vault_address" {
  description = "Vault address to use with VAULT_ADDR"
  value       = "https://${aws_lb.vault.dns_name}:8200"
}

output "nlb_zone_id" {
  description = "Zone ID of the NLB (for Route53)"
  value       = aws_lb.vault.zone_id
}

# ============================================================================
# USAGE INSTRUCTIONS
# ============================================================================

output "next_steps" {
  description = "Next steps after terraform apply"
  value = <<-EOT

================================================================================
VAULT CLUSTER ALTYAPISI OLUŞTURULDU!
================================================================================

1. ANSIBLE INVENTORY GÜNCELLE:
   Aşağıdaki içeriği inventory.yaml dosyasına kopyala:
   
   terraform output -raw ansible_inventory_content > ../inventory.yaml

2. ANSIBLE PLAYBOOK ÇALIŞTIR:
   cd ..
   ansible-playbook -i inventory.yaml playbook.yml

3. VAULT'A ERİŞ:
   export VAULT_ADDR='https://${aws_lb.vault.dns_name}:8200'
   export VAULT_SKIP_VERIFY=true
   vault status

================================================================================
EOT
}
