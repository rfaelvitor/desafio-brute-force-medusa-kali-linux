#!/usr/bin/env bash
# reconhecimento do alvo antes de qualquer ataque
# uso: ./01-reconhecimento.sh 192.168.56.101

set -euo pipefail

ALVO="${1:-192.168.56.101}"

echo "[*] testando se o alvo responde"
ping -c 2 "$ALVO"

echo "[*] varrendo portas e versao dos servicos"
# -sV detecta a versao, -p- varre todas as portas
nmap -sV -p- "$ALVO" -oN "recon-${ALVO}.txt"

echo "[*] resultado salvo em recon-${ALVO}.txt"
