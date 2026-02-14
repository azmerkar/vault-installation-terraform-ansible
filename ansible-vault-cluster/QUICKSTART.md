# Hızlı Başlangıç Kılavuzu

Bu kılavuz, HashiCorp Vault cluster'ı en hızlı şekilde kurmak için gereken adımları içerir.

> [!NOTE]
> **Windows Kullanıcıları İçin:**
> Ansible, Windows üzerinde doğrudan çalıştırılamaz. Projeyi çalıştırmak için **WSL (Windows Subsystem for Linux)** kullanmanız gerekmektedir.
> 1. `wsl --install -d Ubuntu` ile Ubuntu'yu kurun.
> 2. `sudo apt install ansible` ile Ansible'ı yükleyin.
> 3. SSH anahtarınızı Windows'tan Linux ortamına (`~/.ssh/`) kopyalayın ve izinlerini (`chmod 400`) ayarlayın.

## Ön Hazırlık

### 1. EC2 Instance'larınızı Hazırlayın

AWS Console veya Terraform ile 3 EC2 instance oluşturun:
- RedHat / Amazon Linux 2 (Buna göre `ansible_user` değeri `ec2-user` olmalıdır)
- t3.medium veya daha büyük
- 20GB disk
- Aynı VPC içinde farklı Availability Zone'larda

### 2. Security Group'ları Yapılandırın

**Vault Nodes:**
- 8200/tcp: Load Balancer'dan
- 8201/tcp: Diğer vault node'lardan
- 22/tcp: Yönetim IP'nizden (Bastion veya WSL IP'si)

**Load Balancer:**
- 443/tcp: Internet'ten (veya VPN)

### 3. Load Balancer Oluşturun

Application Load Balancer:
- Target Port: 8200
- Health Check: /v1/sys/health
- Sticky Sessions: Enabled

## Ansible ile Kurulum

### 1. Inventory Dosyasını Kontrol Edin

Proje `inventory.yaml` dosyasını kullanmaktadır:

```bash
cat inventory.yaml
```

Örnek yapı:
```yaml
vault_cluster:
  hosts:
    vault-node-1:
      ansible_host: ec2-xx-xx-xx-xx.compute-1.amazonaws.com
      vault_raft_node_id: vault-node-1
    # ... diğer nodelar
  vars:
    ansible_user: ec2-user
    ansible_ssh_private_key_file: ~/.ssh/vault-key.pem 
    # Not: Bu anahtar WSL içinde ~/.ssh/ altında olmalıdır!
```

### 2. SSH Anahtarını Hazırlama (WSL İçin)

Windows dosya yolunu (`C:\Users\...`) doğrudan kullanamazsınız. Anahtarı WSL içine alın:

```bash
mkdir -p ~/.ssh
# Windows Downloads klasöründen kopyalama örneği:
cp /mnt/c/Users/mehme/Downloads/hashcicoprvaultkeypair.pem ~/.ssh/vault-key.pem
chmod 400 ~/.ssh/vault-key.pem
```

### 3. Bağlantıyı Test Edin

```bash
ansible -i inventory.yaml vault_cluster -m ping
```

### 4. Playbook'u Çalıştırın

```bash
ansible-playbook -i inventory.yaml playbook.yml
```

Kurulum ~5-10 dakika sürer.

## Vault'u Başlatın (Initialize)

### 1. İlk Node'a Bağlanın

```bash
ssh -i ~/.ssh/vault-key.pem ec2-user@<node-1-ip>
```

### 2. Environment'ı Ayarlayın

**NLB üzerinden (önerilen):**
```bash
export VAULT_ADDR='https://production-vault-nlb-ffb10662064341e4.elb.us-east-1.amazonaws.com:8200'
export VAULT_SKIP_VERIFY=true
vault status
```

**Lokal olarak (node üzerinde):**
```bash
export VAULT_ADDR='https://127.0.0.1:8200'
export VAULT_SKIP_VERIFY=true
```

### 3. Vault'u Initialize Edin

```bash
vault operator init -format=json > vault-init.json
```

**ÖNEMLİ:** Bu dosyayı güvenli bir yere kopyalayın ve saklamayın!

```bash
cat vault-init.json
```

Çıktıyı kaydedin:
- `unseal_keys_b64`: 5 adet unseal key
- `root_token`: Root erişim token'ı

### 4. vault-init.json'u İndirin (Opsiyonel)

```bash
# WSL terminalinizde
scp -i ~/.ssh/vault-key.pem ec2-user@<node-1-ip>:~/vault-init.json .
```

## Tüm Node'ları Unseal Edin

### Otomatik Yöntem (Script ile)

Eğer proje içinde bir unseal scripti varsa kullanabilirsiniz, yoksa manuel yöntemi izleyin.

### Manuel Yöntem

Her node için (SSH ile bağlanıp veya `VAULT_ADDR` değiştirerek):

```bash
export VAULT_ADDR='https://<node-ip>:8200'
export VAULT_SKIP_VERIFY=true

vault operator unseal <key-1>
vault operator unseal <key-2>
vault operator unseal <key-3>
```

(Toplamda 3 key girildiğinde node `Unsealed: true` durumuna geçer).

## Cluster'ı Doğrulayın

### 1. Root Token ile Login

```bash
export VAULT_ADDR='https://<lb-address>'
vault login <root-token>
```

### 2. Cluster Durumunu Kontrol Edin

```bash
# Raft peers
vault operator raft list-peers

# Her node'un durumu
vault status
```

### 3. Health Check

```bash
curl -k https://<lb-address>/v1/sys/health | jq
```

## Sorun Giderme

- **Ansible "Permission denied"**: SSH anahtarının izinlerini (`chmod 400`) ve doğru kullanıcıyı (`ec2-user`) kontrol edin.
- **WSL Dosya Erişimi**: `/mnt/c/` altından Windows dosyalarına erişebilirsiniz, ancak SSH anahtarlarını Linux dosya sistemine (`~/.ssh`) kopyalamak en sorunsuz yöntemdir.

## Tebrikler! 🎉

Vault HA Cluster'ınız hazır!
