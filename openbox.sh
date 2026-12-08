#!/usr/bin/env bash
set -e

# Pasta de imagens para o plano de fundo (altere se preferir outro caminho)
WALLPAPER_DIR="$HOME/Imagens/Wallpapers"
mkdir -p "$WALLPAPER_DIR"
mkdir -p "$HOME/.config/openbox" "$HOME/.config/tint2" "$HOME/.local/bin"

# 1. Atualiza a lista de pacotes do Debian 13 e instala os componentes do ambiente
# openbox: gerenciador de janelas leve
# tint2: painéis superior e inferior configuráveis
# feh: define e alterna imagens de fundo via linha de comando
# pcmanfm: gerenciador de arquivos e ícones na área de trabalho
# rofi: menu rápido de execução ("Run")
# lxterminal e mousepad: terminal e editor de texto leves
# pavucontrol: controle de áudio
# bc, procps, iproute2: cálculos e leitura de CPU, memória e IP
sudo apt update
sudo apt install -y \
  openbox \
  tint2 \
  feh \
  pcmanfm \
  rofi \
  lxterminal \
  mousepad \
  pavucontrol \
  bc \
  procps \
  iproute2

# 2. Cria script de telemetria para a barra superior (usuário, CPU, RAM, HD e rede/IP)
cat <<'EOF' > "$HOME/.local/bin/status-top.sh"
#!/usr/bin/env bash

USER_NAME="$(whoami)"

# Calcula uso aproximado de CPU a partir de /proc/stat
read -r _ u1 n1 s1 i1 w1 irq1 sirq1 st1 _ < /proc/stat
sleep 0.2
read -r _ u2 n2 s2 i2 w2 irq2 sirq2 st2 _ < /proc/stat
IDLE1=$((i1 + w1))
IDLE2=$((i2 + w2))
NONIDLE1=$((u1 + n1 + s1 + irq1 + sirq1 + st1))
NONIDLE2=$((u2 + n2 + s2 + irq2 + sirq2 + st2))
TOTAL1=$((IDLE1 + NONIDLE1))
TOTAL2=$((IDLE2 + NONIDLE2))
DIFF_TOTAL=$((TOTAL2 - TOTAL1))
DIFF_IDLE=$((IDLE2 - IDLE1))
if [ "$DIFF_TOTAL" -gt 0 ]; then
  CPU_PCT=$(awk "BEGIN {printf \"%.0f\", (($DIFF_TOTAL - $DIFF_IDLE) / $DIFF_TOTAL) * 100}")
else
  CPU_PCT=0
fi

# Lê RAM usada e total em GB
RAM_INFO=$(free -m | awk '/^Mem:/ {printf "%.1f/%.1fGB", $3/1024, $2/1024}')

# Lê espaço livre e total do sistema de arquivos raiz (/)
HD_INFO=$(df -h / | awk 'NR==2 {gsub(/G/,"",$4); gsub(/G/,"",$2); printf "%s/%sGB livre", $4, $2}')

# Detecta IPv4 ativo e testa conectividade de rede
IP_ADDR=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if ($i=="src") {print $(i+1); exit}}')
if [ -n "$IP_ADDR" ] && ping -c 1 -W 1 1.1.1.1 >/dev/null 2>&1; then
  NET_STATUS="Online ($IP_ADDR)"
else
  NET_STATUS="Offline"
fi

printf "User: %s | CPU: %s%% | RAM: %s | HD: %s | %s\n" \
  "$USER_NAME" "$CPU_PCT" "$RAM_INFO" "$HD_INFO" "$NET_STATUS"
EOF
chmod +x "$HOME/.local/bin/status-top.sh"

# 3. Cria loop de papel de parede que troca a imagem da pasta a cada 10 segundos
cat <<EOF > "$HOME/.local/bin/wallpaper-loop.sh"
#!/usr/bin/env bash
WALL_DIR="$WALLPAPER_DIR"

while true; do
  mapfile -t FILES < <(find "\$WALL_DIR" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) | sort)
  if [ "\${#FILES[@]}" -gt 0 ]; then
    for img in "\${FILES[@]}"; do
      feh --bg-scale "\$img"
      sleep 10
    done
  else
    sleep 10
  fi
done
EOF
chmod +x "$HOME/.local/bin/wallpaper-loop.sh"

# 4. Configura o painel superior (atalhos rápidos + telemetria à direita)
cat <<'EOF' > "$HOME/.config/tint2/top.tint2rc"
panel_items = LTS
panel_position = top center horizontal
panel_size = 100% 30
panel_margin = 0 0
panel_padding = 8 0 12
font_shadow = 0
panel_background_id = 1

rounded = 0
border_width = 0
background_color = #0b1922 90
border_color = #0b1922 90

launcher_item_app = /usr/share/applications/rofi.desktop
launcher_item_app = /usr/share/applications/lxterminal.desktop
launcher_item_app = /usr/share/applications/pcmanfm.desktop
launcher_item_app = /usr/share/applications/mousepad.desktop
launcher_icon_theme = Papirus
launcher_icon_theme_override = 0
startup_notifications = 1

execp = new
execp_command = ~/.local/bin/status-top.sh
execp_interval = 3
execp_continuous = 0
execp_has_icon = 0
execp_lclick_command = lxterminal
execp_font = Sans 9
execp_font_color = #e6f1f5 100
execp_padding = 6 0
EOF

# 5. Configura o painel inferior (áreas de trabalho, bandeja do sistema e relógio)
cat <<'EOF' > "$HOME/.config/tint2/bottom.tint2rc"
panel_items = TSC
panel_position = bottom center horizontal
panel_size = 100% 26
panel_margin = 0 0
panel_padding = 8 0 8
panel_background_id = 1

rounded = 0
border_width = 0
background_color = #05080b 95
border_color = #05080b 95

taskbar_mode = multi_desktop
taskbar_padding = 6 2 8
taskbar_name_active_font_color = #ffffff 100
taskbar_name_inactive_font_color = #6b7780 100
taskbar_name_font = Sans Bold 9

systray = 1
systray_padding = 4 2 6
systray_icon_size = 16

time1_format = %H:%M
time1_font = Sans Bold 9
time1_font_color = #e6f1f5 100
clock_padding = 6 0
EOF

# 6. Configura a inicialização automática do Openbox
cat <<'EOF' > "$HOME/.config/openbox/autostart"
# Inicia os painéis superior e inferior
tint2 -c "$HOME/.config/tint2/top.tint2rc" &
tint2 -c "$HOME/.config/tint2/bottom.tint2rc" &

# Exibe ícones de pastas e lixeira na área de trabalho
pcmanfm --desktop &

# Inicia a rotação de papel de parede a cada 10 segundos
"$HOME/.local/bin/wallpaper-loop.sh" &
EOF
chmod +x "$HOME/.config/openbox/autostart"

echo "Configuração concluída. Coloque suas imagens em: $WALLPAPER_DIR"
echo "Faça logout e entre novamente na sessão Openbox para aplicar tudo."
EOF
