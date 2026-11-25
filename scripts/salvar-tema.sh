#!/usr/bin/env bash
# Cria o backup de referência do tema (Kitty + Kvantum + Plasma).
# Uso:  bash salvar-tema.sh                         -> cria ~/Backup-Tema
#       bash salvar-tema.sh ~/Backup-Tema-2026-11-21 -> cria nesse destino
#       bash salvar-tema.sh DESTINO --substituir     -> substitui um backup existente de propósito
# Se o destino já existir, o script recusa e não mexe em nada.
set -u
set -o pipefail

DEST="$HOME/Backup-Tema"
FORCE=0
CHECK=0
for a in "$@"; do
  case "$a" in
    --substituir) FORCE=1 ;;
    --check-destino) CHECK=1 ;;
    *) DEST="$a" ;;
  esac
done
DEST="${DEST/#\~/$HOME}"

# Protege os backups preservados contra substituição ou sobreposição.
DEST_CANON="$(realpath -m -- "$DEST")" || exit 1
for PROTEGIDO in "$HOME/Backup-Tema" "$HOME/Backup-Tema-2026-11-21"; do
  PROTEGIDO_CANON="$(realpath -m -- "$PROTEGIDO")" || exit 1
  if [[ "$DEST_CANON" == "$PROTEGIDO_CANON" ||
        "$DEST_CANON" == "$PROTEGIDO_CANON/"* ||
        "$PROTEGIDO_CANON" == "$DEST_CANON/"* ]]; then
    echo "ERRO: destino protegido ou sobreposto a um backup preservado: $PROTEGIDO"
    exit 1
  fi
done

# Nunca gravar na raiz, na pasta pessoal, no repositório ou numa pasta que o contenha.
REPO_CANON="$(realpath -m -- "$(dirname -- "${BASH_SOURCE[0]}")/..")" || exit 1
HOME_CANON="$(realpath -m -- "$HOME")" || exit 1
if [[ "$DEST_CANON" == "/" ||
      "$DEST_CANON" == "$HOME_CANON" ||
      "$DEST_CANON" == "$REPO_CANON" ||
      "$DEST_CANON" == "$REPO_CANON/"* ||
      "$REPO_CANON" == "$DEST_CANON/"* ]]; then
  echo "ERRO: destino inseguro (raiz, pasta pessoal ou repositório): $DEST_CANON"
  exit 1
fi

# --check-destino só valida o destino e sai, sem criar nada.
if [ "$CHECK" -eq 1 ]; then
  echo "destino ok: $DEST_CANON"
  exit 0
fi

TMP=""

RC="kdeglobals kwinrc plasmashellrc plasmarc plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc breezerc kwinrulesrc"

if [ -e "$DEST" ] && [ "$FORCE" -ne 1 ]; then
  echo "Já existe $DEST."
  echo "Ele é o backup de referência e não é sobrescrito sem você pedir."
  echo "Para substituir de propósito: bash $0 \"$DEST\" --substituir"
  exit 1
fi

kr() { if command -v kreadconfig6 >/dev/null 2>&1; then kreadconfig6 "$@" 2>/dev/null; else echo "?"; fi; }

# --- aviso: opção do Kitty que deixa o fundo preto no KDE/Wayland
KITTY_CONF="$HOME/.config/kitty/kitty.conf"
if [ -f "$KITTY_CONF" ] && grep -qE '^\s*background_blur\s+[1-9]' "$KITTY_CONF"; then
  echo "ATENÇÃO: o kitty.conf tem 'background_blur' ativo."
  echo "No KDE/Wayland ele pode deixar o fundo quase preto."
  echo "Para remover antes de salvar:  sed -i '/^background_blur/d' $KITTY_CONF"
  if [ -t 0 ]; then
    read -r -p "Salvar assim mesmo? [s/N] " r
    [ "$r" = "s" ] || exit 1
  fi
fi

mkdir -p "$(dirname "$DEST")" || exit 1
TMP="$(mktemp -d "$(dirname "$DEST")/.$(basename "$DEST").novo.XXXXXX")" || {
  echo "Não foi possível criar o diretório temporário."
  exit 1
}
trap 'rm -rf -- "$TMP"' EXIT

mkdir -p "$TMP"/{kitty,kvantum,fastfetch,plasma/color-schemes,plasma/aurorae,wallpaper,sistema,extras} || {
echo "Falha ao preparar a estrutura do backup."
exit 1
}

FALTAM=()
ERROS=()
copiar() {
  if [ -e "$1" ]; then
    if cp -a "$1" "$2"; then
      echo "ok     $1"
    else
      echo "ERRO   falha ao copiar: $1"
      ERROS+=("$1")
      return 1
    fi
  else
    echo "falta  $1"
    FALTAM+=("$1")
  fi
}

echo "== Kitty"
copiar "$HOME/.config/kitty/kitty.conf" "$TMP/kitty/"
copiar "$HOME/.config/kitty/current-theme.conf" "$TMP/kitty/"

echo "== Kvantum"
if [ -d "$HOME/.config/Kvantum" ]; then
  if cp -a "$HOME/.config/Kvantum/." "$TMP/kvantum/"; then
    if find "$TMP/kvantum" -name "*.bak*" -delete; then
      echo "ok     $HOME/.config/Kvantum"
    else
      echo "ERRO   falha ao limpar arquivos .bak do Kvantum"
      ERROS+=("limpeza Kvantum")
    fi
  else
    echo "ERRO   falha ao copiar Kvantum"
    ERROS+=("$HOME/.config/Kvantum")
  fi
else
  echo "falta  $HOME/.config/Kvantum"; FALTAM+=("$HOME/.config/Kvantum")
fi

echo "== Plasma (configurações)"
for f in $RC; do
  [ -e "$HOME/.config/$f" ] && copiar "$HOME/.config/$f" "$TMP/plasma/"
done

echo "== Esquemas de cores e decoração de janelas"
if [ -d "$HOME/.local/share/color-schemes" ]; then
  if cp -a "$HOME/.local/share/color-schemes/." "$TMP/plasma/color-schemes/"; then echo "ok     color-schemes"; else echo "ERRO   falha ao copiar color-schemes"; ERROS+=("color-schemes"); fi
fi
if [ -d "$HOME/.local/share/aurorae/themes" ]; then
  if cp -a "$HOME/.local/share/aurorae/themes/." "$TMP/plasma/aurorae/"; then echo "ok     aurorae"; else echo "ERRO   falha ao copiar aurorae"; ERROS+=("aurorae"); fi
fi

echo "== Widgets e dados do Plasma"
if [ -d "$HOME/.local/share/plasma" ]; then
  if tar czf "$TMP/plasma/local-share-plasma.tar.gz" -C "$HOME/.local/share" plasma; then echo "ok     ~/.local/share/plasma"; else echo "ERRO   falha ao compactar dados do Plasma"; ERROS+=("dados do Plasma"); fi
  ls "$HOME/.local/share/plasma/plasmoids" > "$TMP/plasma/widgets-instalados.txt" 2>/dev/null
fi

echo "== Fontes locais"
if [ -d "$HOME/.local/share/fonts" ]; then
  if tar czf "$TMP/plasma/fonts.tar.gz" -C "$HOME/.local/share" fonts; then echo "ok     ~/.local/share/fonts"; else echo "ERRO   falha ao compactar fontes"; ERROS+=("fontes locais"); fi
fi

echo "== Wallpaper"
APPLETS="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
IMG=""
if [ -f "$APPLETS" ]; then
  IMG=$(grep -m1 '^Image=' "$APPLETS" | sed 's/^Image=//; s#^file://##')
  IMG=$(printf '%b' "${IMG//%/\\x}")
fi
if ! printf "%s
" "$IMG" > "$TMP/wallpaper/caminho-original.txt"; then echo "ERRO   falha ao salvar caminho do wallpaper"; ERROS+=("caminho do wallpaper"); fi
if [ -n "$IMG" ] && [ -f "$IMG" ]; then
  if cp -a "$IMG" "$TMP/wallpaper/original-$(basename "$IMG")"; then echo "ok     $IMG"; else echo "ERRO   falha ao copiar wallpaper original"; ERROS+=("wallpaper original"); fi
else
  echo "aviso  wallpaper do appletsrc não encontrado: ${IMG:-vazio}"
fi
if [ -d "$HOME/.local/share/wallpapers" ]; then
  if ! find "$HOME/.local/share/wallpapers" -maxdepth 1 -type f -exec cp -a {} "$TMP/wallpaper/" \;; then echo "ERRO   falha ao copiar wallpapers adicionais"; ERROS+=("wallpapers adicionais"); fi
fi

echo "== Fastfetch"
copiar "$HOME/.config/fastfetch/config.jsonc" "$TMP/fastfetch/"
copiar "$HOME/.config/fastfetch/logo.png" "$TMP/fastfetch/"

echo "== Extras (gif etc.)"
if [ -d "$HOME/Gold-Tyrant-extras" ]; then
  if cp -a "$HOME/Gold-Tyrant-extras/." "$TMP/extras/"; then echo "ok     Gold-Tyrant-extras"; else echo "ERRO   falha ao copiar Gold-Tyrant-extras"; ERROS+=("Gold-Tyrant-extras"); fi
fi

echo "== Estado do sistema"
{
  echo "data: $(date '+%F %H:%M')"
  echo "usuario: ${USER:-?}"
  echo "home: $HOME"
  echo "plasma: $(plasmashell --version 2>/dev/null)"
  echo "kitty: $(kitty --version 2>/dev/null)"
  echo "kvantum: $(pacman -Q kvantum 2>/dev/null)"
  echo "esquema_de_cores: $(kr --file kdeglobals --group General --key ColorScheme)"
  echo "estilo_dos_apps: $(kr --file kdeglobals --group KDE --key widgetStyle)"
  echo "decoracao: $(kr --file kwinrc --group org.kde.kdecoration2 --key theme)"
  echo "fonte_geral: $(kr --file kdeglobals --group General --key font)"
  echo "kvantum_tema: $(grep -m1 '^theme=' "$HOME/.config/Kvantum/kvantum.kvconfig" 2>/dev/null)"
  echo "kvantum_opacidade: $(grep -m1 '^reduce_window_opacity=' "$HOME/.config/Kvantum/GoldTyrant/GoldTyrant.kvconfig" 2>/dev/null)"
  echo "kitty_opacidade: $(grep -E '^background_opacity' "$KITTY_CONF" 2>/dev/null | tail -1)"
  echo "kitty_fundo: $(grep -E '^background ' "$KITTY_CONF" 2>/dev/null | tail -1)"
  echo "kitty_blur_ativo: $(grep -cE '^\s*background_blur\s+[1-9]' "$KITTY_CONF" 2>/dev/null)"
} > "$TMP/sistema/estado.txt" || { echo "ERRO   falha ao gravar estado do sistema"; exit 1; }
if ! pacman -Qqe > "$TMP/sistema/pacotes.txt" 2>/dev/null; then echo "ERRO   falha ao gerar lista de pacotes"; exit 1; fi
if ! pacman -Qqem > "$TMP/sistema/pacotes-aur.txt" 2>/dev/null; then echo "ERRO   falha ao gerar lista de pacotes AUR"; exit 1; fi
cat "$TMP/sistema/estado.txt"

if [ "${#ERROS[@]}" -gt 0 ]; then
  echo
  echo "Falhas durante a criação do backup. Operação cancelada:"
  printf "  - %s
" "${ERROS[@]}"
  exit 1
fi

echo "== Restaurador"
cat > "$TMP/RESTAURAR.sh" <<'RESTORE_EOF'
#!/usr/bin/env bash
# Restaura o tema (Kitty + Kvantum + Plasma) a partir deste backup.
# Uso:  bash RESTAURAR.sh        (pergunta antes)
#       bash RESTAURAR.sh --sim  (sem perguntar)
set -u
B="$(cd "$(dirname "$0")" && pwd)"
RC="kdeglobals kwinrc plasmashellrc plasmarc plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc breezerc kwinrulesrc"
say() { printf '\n== %s\n' "$*"; }
restaurar_copia() {
  mkdir -p "$2" && cp -a "$1/." "$2/" || {
    echo "ERRO: falha ao restaurar $1"
    echo "Cópia de segurança preservada em: $S"
    exit 1
  }
}

[ -f "$B/SHA256SUMS" ] || { echo "SHA256SUMS ausente. Abortando."; exit 1; }
say "Verificando integridade do backup"
( cd "$B" && sha256sum -c --quiet SHA256SUMS ) || { echo "Backup alterado ou corrompido. Abortando."; exit 1; }
echo "ok"

echo
echo "Isto sobrescreve a configuração atual de Kitty, Kvantum e Plasma."
if [ "${1:-}" != "--sim" ]; then
  read -r -p "Continuar? [s/N] " r
  [ "$r" = "s" ] || { echo "Cancelado."; exit 0; }
fi

S="$HOME/Backup-antes-restauracao-$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$S/config" "$S/local-share" || {
  echo "Não foi possível criar a pasta de segurança. Restauração cancelada."
  exit 1
}

preservar() {
  [ -e "$1" ] || return 0
  mkdir -p "$2" && cp -a "$1" "$2/"
}

preservar "$HOME/.config/kitty" "$S/config" &&
preservar "$HOME/.config/Kvantum" "$S/config" &&
preservar "$HOME/.config/fastfetch" "$S/config" &&
preservar "$HOME/.local/share/color-schemes" "$S/local-share" &&
preservar "$HOME/.local/share/aurorae/themes" "$S/local-share/aurorae" &&
preservar "$HOME/.local/share/fonts" "$S/local-share" &&
preservar "$HOME/.local/share/plasma" "$S/local-share" &&
preservar "$HOME/.local/share/wallpapers" "$S/local-share" &&
preservar "$HOME/Gold-Tyrant-extras" "$S" || {
  echo "Falha na cópia de segurança. Restauração cancelada."
  echo "Confira o conteúdo em: $S"
  exit 1
}

for f in $RC; do
  preservar "$HOME/.config/$f" "$S/config" || {
    echo "Falha ao preservar $f. Restauração cancelada."
    exit 1
  }
done

echo "Cópia de segurança persistente criada em: $S"

say "Kitty"
restaurar_copia "$B/kitty" "$HOME/.config/kitty"

say "Kvantum"
restaurar_copia "$B/kvantum" "$HOME/.config/Kvantum"

say "Fastfetch"
restaurar_copia "$B/fastfetch" "$HOME/.config/fastfetch"

say "Esquemas de cores e decoração de janelas"
restaurar_copia "$B/plasma/color-schemes" "$HOME/.local/share/color-schemes"
restaurar_copia "$B/plasma/aurorae" "$HOME/.local/share/aurorae/themes"

say "Fontes locais e widgets"
if [ -f "$B/plasma/fonts.tar.gz" ]; then
  mkdir -p "$HOME/.local/share" && tar xzf "$B/plasma/fonts.tar.gz" -C "$HOME/.local/share" || { echo "ERRO: falha ao restaurar fontes. Cópia preservada em: $S"; exit 1; }
  command -v fc-cache >/dev/null && fc-cache -f
fi
if [ -f "$B/plasma/local-share-plasma.tar.gz" ]; then
  mkdir -p "$HOME/.local/share" && tar xzf "$B/plasma/local-share-plasma.tar.gz" -C "$HOME/.local/share" || { echo "ERRO: falha ao restaurar dados do Plasma. Cópia preservada em: $S"; exit 1; }
fi

say "Wallpapers e extras"
mkdir -p "$HOME/.local/share/wallpapers" || { echo "ERRO: falha ao preparar wallpapers."; exit 1; }
find "$B/wallpaper" -maxdepth 1 -type f ! -name 'caminho-original.txt' -exec cp -a {} "$HOME/.local/share/wallpapers/" \; || { echo "ERRO: falha ao restaurar wallpapers. Cópia preservada em: $S"; exit 1; }
if [ -n "$(ls -A "$B/extras" 2>/dev/null)" ]; then
  restaurar_copia "$B/extras" "$HOME/Gold-Tyrant-extras"
fi

say "Plasma"
if command -v kquitapp6 >/dev/null 2>&1; then kquitapp6 plasmashell 2>/dev/null; sleep 2; fi
for f in $RC; do
  if [ -f "$B/plasma/$f" ]; then
    cp -a "$B/plasma/$f" "$HOME/.config/$f" || {
      echo "ERRO: falha ao restaurar $f. Cópia preservada em: $S"
      exit 1
    }
  fi
done
ORIG_HOME=$(grep '^home:' "$B/sistema/estado.txt" | cut -d' ' -f2-)
if [ -n "$ORIG_HOME" ] && [ "$ORIG_HOME" != "$HOME" ]; then
  for f in plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc plasmarc; do
    [ -f "$HOME/.config/$f" ] && sed -i "s|$ORIG_HOME|$HOME|g" "$HOME/.config/$f"
  done
  echo "Caminhos ajustados de $ORIG_HOME para $HOME"
fi
if command -v kstart >/dev/null 2>&1; then
  nohup kstart plasmashell >/dev/null 2>&1 &
  sleep 5
fi

# Devolve permissão de escrita ao proprietário nos arquivos restaurados.
for caminho in "$HOME/.config/kitty" "$HOME/.config/Kvantum" "$HOME/.config/fastfetch" "$HOME/.local/share/color-schemes" "$HOME/.local/share/aurorae/themes" "$HOME/.local/share/wallpapers" "$HOME/Gold-Tyrant-extras"; do
  if [ -e "$caminho" ]; then
    chmod -R u+w "$caminho" || { echo "ERRO: falha ao ajustar permissões: $caminho"; exit 1; }
  fi
done
for f in $RC; do
  if [ -f "$HOME/.config/$f" ]; then
    chmod u+w "$HOME/.config/$f" || { echo "ERRO: falha ao ajustar permissões: $f"; exit 1; }
  fi
done

say "Reaplicando cores, wallpaper e janelas"
ESQ=$(grep '^esquema_de_cores:' "$B/sistema/estado.txt" | cut -d' ' -f2-)
if command -v plasma-apply-colorscheme >/dev/null 2>&1 && [ -n "$ESQ" ] && [ "$ESQ" != "?" ]; then
  plasma-apply-colorscheme BreezeDark >/dev/null 2>&1
  plasma-apply-colorscheme "$ESQ"
fi
WALLPAPER_RESTAURAR=""
ORIG_IMG=""
if [ -f "$B/wallpaper/caminho-original.txt" ]; then
  IFS= read -r ORIG_IMG < "$B/wallpaper/caminho-original.txt"
fi
if [ -n "$ORIG_IMG" ]; then
  CANDIDATO="$HOME/.local/share/wallpapers/original-$(basename -- "$ORIG_IMG")"
  [ -f "$CANDIDATO" ] && WALLPAPER_RESTAURAR="$CANDIDATO"
fi
if [ -z "$WALLPAPER_RESTAURAR" ] && [ -f "$HOME/.local/share/wallpapers/gold-tyrant.png" ]; then
  WALLPAPER_RESTAURAR="$HOME/.local/share/wallpapers/gold-tyrant.png"
fi
if command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && [ -n "$WALLPAPER_RESTAURAR" ]; then
  plasma-apply-wallpaperimage "$WALLPAPER_RESTAURAR"
fi
command -v dbus-send >/dev/null 2>&1 && dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure

say "Pronto"
echo "1. Feche e abra o Kitty e o Dolphin."
echo "2. Saia e entre na sessão para a barra de título (decoração) recarregar."
echo "3. Pacotes (opcional): sudo pacman -S --needed - < \"$B/sistema/pacotes.txt\""
echo "   Os pacotes do AUR estão em sistema/pacotes-aur.txt (instale com paru/yay)."
RESTORE_EOF
chmod +x "$TMP/RESTAURAR.sh" || { echo "ERRO: falha ao tornar RESTAURAR.sh executável."; exit 1; }

{
  echo "BACKUP DE REFERÊNCIA DO TEMA (Kitty + Kvantum + Plasma)"
  echo
  echo "Restaurar:   bash $DEST/RESTAURAR.sh"
  echo "Conferir:    cd $DEST && sha256sum -c --quiet SHA256SUMS"
  echo "Substituir:  bash salvar-tema.sh $DEST --substituir   (só quando o novo visual for o aprovado)"
  echo
  echo "O estado salvo está em sistema/estado.txt."
} > "$TMP/LEIA-ME.txt"

echo "== Verificando"
if ! ( cd "$TMP" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS ); then
  echo "Falha ao gerar SHA256SUMS. Backup NÃO criado."
  exit 1
fi
( cd "$TMP" && sha256sum -c --quiet SHA256SUMS ) || { echo "Falha na verificação. Backup NÃO criado."; exit 1; }

OLD_BACKUP=""
if [ -e "$DEST" ]; then
  OLD_BACKUP="${DEST}.anterior-$(date +%Y%m%d-%H%M%S)-$$"
  if [ -e "$OLD_BACKUP" ]; then
    echo "Destino temporário já existe: $OLD_BACKUP"
    exit 1
  fi
  mv "$DEST" "$OLD_BACKUP" || {
    echo "Não foi possível preservar o backup anterior."
    exit 1
  }
fi

if ! mv "$TMP" "$DEST"; then
  echo "Falha ao colocar o novo backup no destino."
  if [ -n "$OLD_BACKUP" ]; then
    mv "$OLD_BACKUP" "$DEST" || echo "ATENÇÃO: backup anterior preservado em $OLD_BACKUP"
  fi
  exit 1
fi

if ! chmod -R a-w "$DEST"; then
  echo "ATENÇÃO: não foi possível proteger todo o backup contra gravação."
  echo "O backup foi criado em: $DEST"
  exit 1
fi

if [ -n "$OLD_BACKUP" ]; then
  if chmod -R u+w "$OLD_BACKUP" 2>/dev/null; then
    rm -rf -- "$OLD_BACKUP"
  else
    echo "Backup anterior preservado em $OLD_BACKUP"
  fi
fi

echo
echo "Backup criado em $DEST ($(du -sh "$DEST" | cut -f1)), protegido contra gravação."
if [ "${#FALTAM[@]}" -gt 0 ]; then
  echo "Não encontrados (não entraram no backup):"
  printf '  - %s\n' "${FALTAM[@]}"
fi
echo "Restaurar quando precisar:  bash \"$DEST/RESTAURAR.sh\""
