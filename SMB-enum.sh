#!/bin/bash

# ==============================
# CORES E ESTILO (UI/UX)
# ==============================
VERDE='\033[0;32m'
VERMELHO='\033[0;31m'
AMARELO='\033[1;33m'
AZUL='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' 

# ==============================
# CONFIGURAÇÕES
# ==============================
HOSTS="targets.txt"
OUTPUT="smb_anonymous_results.txt"
NMAP_OUT="nmap_smb_scan.txt"
TIMEOUT=5

# Limpar arquivos
> "$OUTPUT"
> "$NMAP_OUT"

# ==============================
# FUNÇÕES DE INTERFACE
# ==============================

# Barra de progresso para a Fase 1 (Tempo estimado/estático)
progress_bar() {
    local duration=$1
    local label=$2
    local width=40
    for ((i=0; i<=width; i++)); do
        local per=$(( i * 100 / width ))
        local filled=$(printf "%${i}s" | tr ' ' '#')
        local empty=$(printf "%$((width - i))s" | tr ' ' '-')
        printf "\r${AMARELO}[%-15s]${NC} [${VERDE}${filled}${NC}${empty}] ${per}%%" "$label"
        sleep 0.05 # Ajuste para a fluidez visual
    done
    echo -e " ${VERDE}[OK]${NC}"
}

# Cabeçalho Estilizado
header() {
    clear
    echo -e "${CYAN}┌──────────────────────────────────────────────────────────┐${NC}"
    echo -e "${CYAN}│${NC}  ${BOLD}${AZUL}SMB AUDIT PRO${NC} - Network Enumeration Tool             ${CYAN}│${NC}"
    echo -e "${CYAN}└──────────────────────────────────────────────────────────┘${NC}"
}

# ==============================
# EXECUÇÃO
# ==============================

header

# --- FASE 1 ---
echo -e "\n${BOLD}[1/2]${NC} ${AZUL}Iniciando descoberta de ativos...${NC}"
# Nmap em background
nmap -iL "$HOSTS" -p 137,138,139,445 --open -sS -sU -n -T4 -oN "$NMAP_OUT" >/dev/null 2>&1 &
NMAP_PID=$!

# Simulação visual enquanto o Nmap roda
progress_bar 2 "Escaneando"

# Espera o Nmap realmente terminar se ele for mais lento que a animação
wait $NMAP_PID

# Extração de dados
SMB_HOSTS=$(grep -B 2 -E "137/udp|138/udp|139/tcp|445/tcp" "$NMAP_OUT" | grep "Nmap scan report for" | awk '{print $NF}' | sort -u)
TOTAL_HOSTS=$(echo "$SMB_HOSTS" | wc -w)

if [ "$TOTAL_HOSTS" -eq 0 ]; then
    echo -e "${VERMELHO}[!] Nenhum host ativo encontrado. Abortando.${NC}"
    exit 1
fi

# --- FASE 2 ---
echo -e "\n${BOLD}[2/2]${NC} ${AZUL}Verificando vulnerabilidades em ${TOTAL_HOSTS} hosts...${NC}"
echo -e "${CYAN}────────────────────────────────────────────────────────────${NC}"

CURRENT=0
for HOST in $SMB_HOSTS; do
    ((CURRENT++))
    PERCENT=$(( CURRENT * 100 / TOTAL_HOSTS ))
    
    # Barra de progresso dinâmica por host
    FILL_SIZE=$(( PERCENT * 20 / 100 ))
    BAR=$(printf "%${FILL_SIZE}s" | tr ' ' '■')
    EMPTY=$(printf "%$((20 - FILL_SIZE))s" | tr ' ' ' ')

    printf "\r${CYAN}[%-20s]${NC} ${PERCENT}%% | ${BOLD}%-15s${NC}" "$BAR" "$PERCENT" "$HOST"

    RESULT=$(timeout "$TIMEOUT" smbclient -L "//$HOST" -N 2>/dev/null)

    if echo "$RESULT" | grep -qi "Anonymous login successful"; then
        echo -e " ${VERDE}VULNERÁVEL${NC}"
        echo -e "-----------------------------------------\nHost: $HOST\n$RESULT" >> "$OUTPUT"
    elif echo "$RESULT" | grep -qi "NT_STATUS_ACCESS_DENIED"; then
        echo -e " ${VERMELHO}PROTEGIDO${NC}"
    else
        echo -e " ${AMARELO}TIMEOUT${NC}"
    fi
done

# --- FINALIZAÇÃO ---
echo -e "${CYAN}────────────────────────────────────────────────────────────${NC}"
echo -e "${VERDE}${BOLD}Auditoria Completa!${NC}"
echo -e "Log detalhado: ${AMARELO}$OUTPUT${NC}\n"
