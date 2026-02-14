# HashiCorp Vault Cluster Ansible Role

Bu Ansible role, AWS ortamında Load Balancer arkasında çalışan 3 EC2 instance üzerinde HashiCorp Vault HA (High Availability) cluster kurmak için hazırlanmıştır.

## Özellikler

- ✅ HashiCorp Vault en son sürümü
- ✅ 3 node'lu HA cluster (Raft Integrated Storage)
- ✅ TLS/SSL şifreleme desteği
- ✅ Otomatik self-signed sertifika oluşturma
- ✅ AWS KMS Auto-Unseal desteği (opsiyonel)
- ✅ Systemd servis yönetimi
- ✅ Load Balancer entegrasyonu
- ✅ Vault UI desteği
- ✅ Log yönetimi

## Gereksinimler

### Kontrol Makinesi (Ansible çalıştırılan makine)
- Ansible 2.9+
- Python 3.6+
- boto3 (AWS entegrasyonu için)

### Hedef EC2 Instance'lar
- Ubuntu 20.04/22.04 veya RHEL/CentOS 7/8
- En az 2 GB RAM
- En az 10 GB disk alanı
- Python 3.6+
- SSH erişimi
- Security Group'ta açık portlar:
  - 8200 (API/UI - Load Balancer'dan)
  - 8201 (Cluster iletişimi - diğer node'lardan)
  - 22 (SSH - yönetim için)

## Dizin Yapısı

```
vault-cluster-role/
├── defaults/
│   └── main.yml              # Varsayılan değişkenler
├── tasks/
│   ├── main.yml              # Ana task dosyası
│   ├── prerequisites.yml     # Sistem gereksinimleri
│   ├── user.yml              # Kullanıcı oluşturma
│   ├── install.yml           # Vault kurulumu
│   ├── tls.yml               # TLS yapılandırması
│   ├── configure.yml         # Vault yapılandırması
│   ├── service.yml           # Systemd servisi
│   └── cluster.yml           # Cluster başlatma
├── templates/
│   ├── vault.hcl.j2          # Vault yapılandırma template'i
│   ├── vault.service.j2      # Systemd servis template'i
│   └── vault.env.j2          # Environment değişkenleri
├── handlers/
│   └── main.yml              # Servis restart handler'ları
├── inventory.ini             # Örnek inventory
├── playbook.yml              # Örnek playbook
└── README.md                 # Bu dosya
```

## Kurulum

### 1. Role'u İndirin

```bash
git clone <repo-url>
cd vault-cluster-role
```

### 2. Inventory Dosyasını Düzenleyin

`inventory.ini` dosyasını kendi EC2 instance'larınıza göre düzenleyin:

```ini
[vault_cluster]
vault-node-1 ansible_host=10.0.1.10 vault_raft_node_id=vault-node-1
vault-node-2 ansible_host=10.0.1.11 vault_raft_node_id=vault-node-2
vault-node-3 ansible_host=10.0.1.12 vault_raft_node_id=vault-node-3

[vault_cluster:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/vault-key.pem
vault_lb_address=vault-lb.example.com
```

### 3. Değişkenleri Özelleştirin

`defaults/main.yml` veya `playbook.yml` içindeki değişkenleri ihtiyacınıza göre düzenleyin:

```yaml
vault_version: "1.15.4"
vault_cluster_name: "production-vault"
vault_ui_enabled: true
vault_tls_disable: false
vault_lb_address: "vault-lb.example.com"

# AWS KMS Auto Unseal (opsiyonel)
vault_awskms_unseal_enabled: true
vault_awskms_region: "eu-central-1"
vault_awskms_kms_key_id: "arn:aws:kms:..."
```

### 4. Playbook'u Çalıştırın

```bash
ansible-playbook -i inventory.ini playbook.yml
```

## Kurulum Sonrası Adımlar

### 1. Vault'u Başlatın (Initialize)

İlk node'da (sadece bir kez):

```bash
export VAULT_ADDR='https://<node-1-ip>:8200'
export VAULT_SKIP_VERIFY=true

vault operator init -format=json > vault-init.json
```

**ÖNEMLİ:** `vault-init.json` dosyasını güvenli bir yerde saklayın! Bu dosya:
- 5 unseal key içerir (3 tanesi unseal için gerekli)
- Root token içerir (ilk admin erişimi için)

### 2. Vault'u Unseal Edin

Her node için unseal işlemi yapın (3 farklı key ile):

```bash
vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

### 3. Root Token ile Giriş Yapın

```bash
vault login <root-token>
```

### 4. Cluster Durumunu Kontrol Edin

```bash
# Raft cluster üyelerini listele
vault operator raft list-peers

# Vault durumunu kontrol et
vault status

# Health check
curl -k https://<node-ip>:8200/v1/sys/health
```

## Load Balancer Yapılandırması

### AWS Application Load Balancer (ALB)

1. **Target Group Oluşturun:**
   - Protocol: HTTPS
   - Port: 8200
   - Health Check Path: `/v1/sys/health`
   - Health Check Interval: 30 saniye
   - Healthy Threshold: 2
   - Unhealthy Threshold: 3

2. **Listener Kuralları:**
   - Protocol: HTTPS
   - Port: 443
   - SSL Certificate: ACM sertifikası
   - Target Group: Vault nodes

3. **Sticky Sessions:**
   - Enable: Yes (Web UI için önerilen)
   - Duration: 300 saniye

### Security Group Kuralları

**EC2 Instances için:**
```
Inbound:
- 8200/tcp from Load Balancer Security Group
- 8201/tcp from Vault Cluster Security Group
- 22/tcp from Management IP
```

**Load Balancer için:**
```
Inbound:
- 443/tcp from 0.0.0.0/0 (veya belirli IP'ler)
```

## AWS KMS Auto-Unseal Kullanımı

Manuel unseal yerine AWS KMS kullanmak için:

### 1. KMS Key Oluşturun

```bash
aws kms create-key --description "Vault Auto-Unseal Key"
```

### 2. IAM Policy Oluşturun

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:DescribeKey"
      ],
      "Resource": "arn:aws:kms:REGION:ACCOUNT:key/KEY-ID"
    }
  ]
}
```

### 3. EC2 Instance Role'e Policy Ekleyin

### 4. Playbook'ta Etkinleştirin

```yaml
vault_awskms_unseal_enabled: true
vault_awskms_region: "eu-central-1"
vault_awskms_kms_key_id: "arn:aws:kms:..."
```

## Vault UI Erişimi

Vault UI'a Load Balancer üzerinden erişebilirsiniz:

```
https://vault-lb.example.com
```

## Yedekleme ve Disaster Recovery

### Raft Snapshot Alma

```bash
vault operator raft snapshot save backup.snap
```

### Snapshot Geri Yükleme

```bash
vault operator raft snapshot restore backup.snap
```

### Otomatik Yedekleme (Crontab)

```bash
0 2 * * * /usr/local/bin/vault operator raft snapshot save /backup/vault-$(date +\%Y\%m\%d).snap
```

## Güvenlik Önerileri

1. **Root Token'ı Güvenli Saklayın:** Root token'ı kullandıktan sonra revoke edin ve acil durum için güvenli bir yerde saklayın.

2. **Unseal Key'leri Dağıtın:** 5 unseal key'i farklı kişilere/sistemlere dağıtın.

3. **TLS Kullanın:** Production ortamında mutlaka TLS kullanın.

4. **Audit Log'ları Aktifleştirin:**
   ```bash
   vault audit enable file file_path=/var/log/vault/audit.log
   ```

5. **Firewall Kuralları:** Sadece gerekli portları açın.

6. **Regular Backups:** Düzenli snapshot alın.

7. **Monitoring:** Prometheus/Grafana ile monitoring kurun.

## Sorun Giderme

### Vault Başlamıyor

```bash
# Log'ları kontrol edin
journalctl -u vault -f

# Yapılandırmayı test edin
vault server -config=/etc/vault.d/vault.hcl -test
```

### Cluster Join Olmuyor

```bash
# Node'lar arası bağlantıyı test edin
telnet <other-node-ip> 8201

# Raft durumunu kontrol edin
vault operator raft list-peers
```

### TLS Sertifika Hataları

```bash
# Sertifikaları kontrol edin
openssl x509 -in /opt/vault/tls/vault-cert.pem -text -noout

# CA sertifikasını test edin
openssl verify -CAfile /opt/vault/tls/ca-cert.pem /opt/vault/tls/vault-cert.pem
```

## Değişken Listesi

| Değişken | Varsayılan | Açıklama |
|----------|-----------|----------|
| `vault_version` | 1.15.4 | Vault versiyonu |
| `vault_cluster_name` | vault-cluster | Cluster adı |
| `vault_ui_enabled` | true | UI aktif mi |
| `vault_tls_disable` | false | TLS kapalı mı |
| `vault_lb_address` | "" | Load Balancer adresi |
| `vault_awskms_unseal_enabled` | false | AWS KMS Auto-Unseal |
| `vault_log_level` | info | Log seviyesi |

Tam liste için `defaults/main.yml` dosyasına bakın.

## Lisans

MIT

## Destek

Sorularınız için issue açabilirsiniz.

## Kaynaklar

- [Vault Documentation](https://www.vaultproject.io/docs)
- [Vault Production Hardening](https://learn.hashicorp.com/tutorials/vault/production-hardening)
- [Vault on AWS](https://learn.hashicorp.com/collections/vault/cloud)
