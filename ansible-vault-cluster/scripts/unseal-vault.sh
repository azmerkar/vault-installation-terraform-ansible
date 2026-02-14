#!/bin/bash
# Vault Unseal Script
# Bu script tüm vault node'larını unseal etmek için kullanılır

set -e

# Renkler
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Kullanım
usage() {
    echo "Usage: $0 -k <keys-file> -n <node-ips>"
    echo "  -k: vault-init-keys.json dosya yolu"
    echo "  -n: Node IP'leri (virgülle ayrılmış, örn: 10.0.1.10,10.0.1.11,10.0.1.12)"
    exit 1
}

# Parametreleri oku
while getopts "k:n:h" opt; do
    case $opt in
        k) KEYS_FILE="$OPTARG" ;;
        n) NODE_IPS="$OPTARG" ;;
        h) usage ;;
        *) usage ;;
    esac
done

# Kontroller
if [[ -z "$KEYS_FILE" ]] || [[ -z "$NODE_IPS" ]]; then
    usage
fi

if [[ ! -f "$KEYS_FILE" ]]; then
    echo -e "${RED}Hata: $KEYS_FILE bulunamadı!${NC}"
    exit 1
fi

# Unseal key'leri oku
UNSEAL_KEYS=($(jq -r '.unseal_keys_b64[]' "$KEYS_FILE" | head -3))

if [[ ${#UNSEAL_KEYS[@]} -lt 3 ]]; then
    echo -e "${RED}Hata: En az 3 unseal key gerekli!${NC}"
    exit 1
fi

echo -e "${GREEN}Vault Unseal İşlemi Başlatılıyor...${NC}\n"

# Her node için unseal işlemi
IFS=',' read -ra NODES <<< "$NODE_IPS"
for NODE_IP in "${NODES[@]}"; do
    echo -e "${YELLOW}Node: $NODE_IP unseal ediliyor...${NC}"
    
    export VAULT_ADDR="https://$NODE_IP:8200"
    export VAULT_SKIP_VERIFY=true
    
    # Seal durumunu kontrol et
    SEAL_STATUS=$(vault status -format=json 2>/dev/null | jq -r '.sealed' || echo "true")
    
    if [[ "$SEAL_STATUS" == "false" ]]; then
        echo -e "${GREEN}✓ Node zaten unseal edilmiş${NC}\n"
        continue
    fi
    
    # Unseal işlemi
    for i in {0..2}; do
        echo "  Unseal key ${i+1}/3 uygulanıyor..."
        vault operator unseal "${UNSEAL_KEYS[$i]}" >/dev/null 2>&1 || true
    done
    
    # Durumu tekrar kontrol et
    sleep 2
    SEAL_STATUS=$(vault status -format=json 2>/dev/null | jq -r '.sealed' || echo "true")
    
    if [[ "$SEAL_STATUS" == "false" ]]; then
        echo -e "${GREEN}✓ Node başarıyla unseal edildi${NC}\n"
    else
        echo -e "${RED}✗ Node unseal edilemedi!${NC}\n"
    fi
done

echo -e "${GREEN}Unseal işlemi tamamlandı!${NC}"
echo -e "${YELLOW}Cluster durumunu kontrol etmek için:${NC}"
echo "  vault operator raft list-peers"
echo "  vault status"
