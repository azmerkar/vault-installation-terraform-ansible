# Vault Cluster Ansible Role - Kurulum Talimatları

## İçindekiler

Bu paket şunları içerir:

```
ansible-vault-cluster/
├── roles/
│   └── vault-cluster/          # Ana Ansible role
│       ├── defaults/           # Varsayılan değişkenler
│       ├── tasks/              # Task dosyaları
│       ├── templates/          # Jinja2 şablonları
│       ├── handlers/           # Handler'lar
│       ├── meta/               # Role metadata
│       ├── files/              # Static dosyalar
│       └── vars/               # Değişkenler
├── scripts/                    # Yardımcı scriptler
│   └── unseal-vault.sh        # Otomatik unseal scripti
├── playbook.yml               # Ana playbook
├── inventory.ini              # Örnek inventory
├── ansible.cfg                # Ansible yapılandırması
├── requirements.txt           # Python bağımlılıkları
├── requirements.yml           # Ansible Galaxy bağımlılıkları
├── terraform-example.tf       # AWS altyapı örneği
├── README.md                  # Detaylı dokümantasyon
├── QUICKSTART.md             # Hızlı başlangıç
└── INSTALLATION.md           # Bu dosya
```

## Kurulum Adımları

### 1. Paketi İndirin ve Çıkartın

```bash
unzip ansible-vault-cluster.zip
cd ansible-vault-cluster
```

### 2. Python Bağımlılıklarını Kurun

```bash
pip3 install -r requirements.txt
```

### 3. Ansible Galaxy Collection'larını Kurun

```bash
ansible-galaxy collection install -r requirements.yml
```

### 4. AWS Altyapısını Hazırlayın (Opsiyonel)

Eğer AWS altyapınız hazır değilse, Terraform ile oluşturabilirsiniz:

```bash
# Terraform ile altyapı oluştur
terraform init
terraform plan
terraform apply

# Inventory dosyasını oluştur
terraform output ansible_inventory > inventory.ini
```

### 5. Inventory Dosyasını Düzenleyin

```bash
nano inventory.ini
```

Kendi EC2 IP adreslerinizi girin:

```ini
[vault_cluster]
vault-node-1 ansible_host=10.0.1.10 vault_raft_node_id=vault-node-1
vault-node-2 ansible_host=10.0.1.11 vault_raft_node_id=vault-node-2
vault-node-3 ansible_host=10.0.1.12 vault_raft_node_id=vault-node-3

[vault_cluster:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/your-key.pem
vault_lb_address=your-lb-address.elb.amazonaws.com
```

### 6. Bağlantıyı Test Edin

```bash
ansible -i inventory.ini vault_cluster -m ping
```

Başarılı çıktı:
```
vault-node-1 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
...
```

### 7. Playbook'u Çalıştırın

```bash
ansible-playbook -i inventory.ini playbook.yml
```

Kurulum yaklaşık 5-10 dakika sürer.

### 8. Vault'u Başlatın

İlk node'a SSH ile bağlanın:

```bash
ssh -i ~/.ssh/your-key.pem ubuntu@<node-1-ip>
```

Vault'u initialize edin:

```bash
export VAULT_ADDR='https://127.0.0.1:8200'
export VAULT_SKIP_VERIFY=true

vault operator init -format=json > vault-init.json
cat vault-init.json
```

**ÖNEMLİ:** Bu dosyayı güvenli bir yere kopyalayın!

### 9. Node'ları Unseal Edin

Otomatik yöntem (önerilen):

```bash
# Yerel makinenizde
./scripts/unseal-vault.sh \
  -k vault-init.json \
  -n "10.0.1.10,10.0.1.11,10.0.1.12"
```

Manuel yöntem:

```bash
# Her node için
export VAULT_ADDR='https://<node-ip>:8200'
export VAULT_SKIP_VERIFY=true

vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

### 10. Kurulumu Doğrulayın

```bash
export VAULT_ADDR='https://<lb-address>'
vault login <root-token>

# Cluster durumunu kontrol et
vault operator raft list-peers
vault status
```

## Özelleştirme

### Vault Versiyonunu Değiştirme

`playbook.yml` veya `roles/vault-cluster/defaults/main.yml` içinde:

```yaml
vault_version: "1.15.4"  # İstediğiniz versiyonu yazın
```

### TLS Sertifikalarını Kullanma

Kendi sertifikalarınızı kullanmak için:

1. Sertifikaları `roles/vault-cluster/files/` dizinine kopyalayın
2. `playbook.yml` içinde:

```yaml
vault_tls_disable: false
vault_tls_cert_file: "/opt/vault/tls/your-cert.pem"
vault_tls_key_file: "/opt/vault/tls/your-key.pem"
vault_tls_ca_file: "/opt/vault/tls/your-ca.pem"
```

### AWS KMS Auto-Unseal Aktifleştirme

1. AWS KMS key oluşturun
2. EC2 IAM role'e KMS yetkisi verin
3. `playbook.yml` içinde:

```yaml
vault_awskms_unseal_enabled: true
vault_awskms_region: "eu-central-1"
vault_awskms_kms_key_id: "arn:aws:kms:..."
```

## Sorun Giderme

### "Permission denied" hatası

```bash
chmod 400 ~/.ssh/your-key.pem
```

### Ansible modülü bulunamıyor

```bash
ansible-galaxy collection install -r requirements.yml --force
```

### Python modülü eksik

```bash
pip3 install -r requirements.txt --user
```

### Vault başlamıyor

```bash
# Node'a SSH ile bağlanın
sudo journalctl -u vault -f
sudo systemctl status vault
```

## Sonraki Adımlar

Kurulum tamamlandıktan sonra:

1. **QUICKSTART.md** dosyasını okuyun
2. **README.md** dosyasında detaylı yapılandırma seçeneklerini inceleyin
3. Vault UI'a erişin: `https://<lb-address>`
4. Authentication method'ları yapılandırın
5. Secret engine'leri aktifleştirin
6. Audit log'ları etkinleştirin
7. Backup stratejisi oluşturun

## Destek

- Detaylı dokümantasyon: `README.md`
- Hızlı başlangıç: `QUICKSTART.md`
- HashiCorp Vault Docs: https://www.vaultproject.io/docs
- Vault Learn: https://learn.hashicorp.com/vault

## Lisans

MIT License

---

**Başarılı kurulumlar! 🚀**
