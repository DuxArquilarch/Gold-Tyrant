#!/usr/bin/env bash
# restaurar-gold-tyrant.sh — restaura o desktop Gold Tyrant a partir do repositório.
# Padrão: --plan (NADA é escrito). --apply: plano + confirmação literal RESTORE + snapshot + cópia verificada.
# rc: 0 ok · 1 falha na aplicação · 2 uso · 3 recusado (integridade/plano/confirmação)
set -u; set -o pipefail; shopt -u patsub_replacement 2>/dev/null
VERSAO="1.6"
SELF="$(realpath -- "$0")"; REPO="$(dirname -- "$SELF")"; [[ -d "$REPO/plasma" ]] || REPO="$(dirname -- "$REPO")"
MANWARN=""; LICOK=0; GENTSV=0; GITONLY=0; MODE=plan; ONLY=""; PKGS=0; WALL=""; STRICT=0; ROLLBACK=""; GENMAN=0; NOMAN=0; NOPLASMA=0
MODS=(pacotes fontes tema lnf plasmoides plasma)
usage() { cat <<U
uso: $0 [--plan|--apply] [--repo DIR] [--so mod[,mod]] [--pacotes] [--wallpaper ARQ] [--estrito]
        [--sem-manifesto] [--sem-plasma] [--sem-licenca] [--so-git] | --gerar-manifesto | --gerar-plasmoides-tsv | --rollback SNAPSHOT_DIR | --lista
módulos: ${MODS[*]}
U
}
while (( $# )); do case "$1" in
  --plan) MODE=plan ;; --apply) MODE=apply ;; --repo) REPO="${2:?}"; shift ;; --so) ONLY="${2:?}"; shift ;;
  --pacotes) PKGS=1 ;; --wallpaper) WALL="${2:?}"; shift ;; --estrito) STRICT=1 ;; --sem-manifesto) NOMAN=1 ;;
  --sem-plasma) NOPLASMA=1 ;; --sem-licenca) LICOK=1 ;; --so-git) GITONLY=1 ;; --gerar-plasmoides-tsv) GENTSV=1 ;; --gerar-manifesto) GENMAN=1 ;; --rollback) ROLLBACK="${2:?}"; shift ;;
  --lista) printf '%s\n' "${MODS[@]}"; exit 0 ;; -h|--help) usage; exit 0 ;; *) echo "arg inválido: $1" >&2; usage >&2; exit 2 ;; esac; shift; done

die() { local rc="$1"; shift; echo "❌ $*" >&2; exit "$rc"; }
[[ -n "${HOME:-}" && "$HOME" != / && -d "$HOME" ]] || die 2 "HOME inválido."
(( EUID != 0 )) || [[ "${GT_ALLOW_ROOT:-}" == 1 ]] || die 2 "não rode como root (escreveria em /root)."
REPO="$(realpath -- "$REPO" 2>/dev/null)" || die 2 "repo inválido."
[[ -d "$REPO/plasma" ]] || die 2 "repo sem plasma/: $REPO"
TMPD="$(mktemp -d "${TMPDIR:-/tmp}/gt-restore.XXXXXX")" || die 2 "mktemp falhou."
STOPPED=0; SNAP=""
restart_plasma() { (( STOPPED )) || return 0; STOPPED=0
  if command -v kstart >/dev/null 2>&1; then (setsid kstart plasmashell >/dev/null 2>&1 &)
  elif command -v plasmashell >/dev/null 2>&1; then (setsid plasmashell --replace >/dev/null 2>&1 &)
  else echo "⚠ plasmashell parado e sem kstart/plasmashell: inicie manualmente." >&2; fi; }
cleanup() { restart_plasma; rm -rf -- "$TMPD"; }
trap cleanup EXIT; trap 'exit 130' INT TERM HUP

DRY=1; FAILS=(); PEND=(); WARNS=(); N_NOVO=0; N_SUBST=0; N_IGUAL=0; N_PULADO=0
fail() { FAILS+=("$*"); }; warn() { WARNS+=("$*"); }; pend() { PEND+=("$*"); }
want() { [[ -z "$ONLY" ]] || [[ ",$ONLY," == *",$1,"* ]]; }
H="$(realpath -- "$HOME" 2>/dev/null)" || die 2 "não normalizei HOME."

# ---- validação de caminho SEM seguir symlinks e SEM componentes . ou .. (CRÍTICO) ----
safe_path() {
  local p="$1" cur rel comp norm
  [[ "$p" == "$H" || "$p" == "$H"/* ]] || { fail "caminho fora do HOME: $p"; return 1; }
  [[ ! -L "$H" ]] || { fail "HOME é symlink: $H"; return 1; }
  rel="${p#"$H"}"; cur="$H"
  while [[ -n "$rel" ]]; do
    rel="${rel#/}"; [[ -n "$rel" ]] || break
    comp="${rel%%/*}"
    if [[ "$comp" == "." || "$comp" == ".." ]]; then
      fail "componente proibido ($comp) no caminho: $p"; return 1
    fi
    [[ -n "$comp" ]] || { fail "componente vazio no caminho: $p"; return 1; }
    cur="$cur/$comp"
    if [[ -L "$cur" ]]; then fail "symlink no caminho: $cur"; return 1; fi
    [[ "$rel" == */* ]] && rel="${rel#*/}" || rel=""
  done
  norm="$(realpath -m -- "$p" 2>/dev/null)" || { fail "realpath falhou: $p"; return 1; }
  [[ "$norm" == "$p" ]] || { fail "caminho não normalizado ($p → $norm)"; return 1; }
  [[ "$norm" == "$H" || "$norm" == "$H"/* ]] || { fail "normalização saiu do HOME: $norm"; return 1; }
  return 0
}

# ---- validação do --wallpaper: sem . / .. / symlink / não-normalizado ----
# Pode estar FORA do HOME (wallpaper do usuário), mas precisa ser caminho limpo.
wall_err() { echo "$*"; }

    safe_wall() {
      local p="$1" norm comp
      local -a parts=()
      [[ "$p" == /* ]] || { fail "--wallpaper não é absoluto: $p"; return 1; }
      IFS="/" read -r -a parts <<< "$p"
      for comp in "${parts[@]}"; do
        [[ -z "$comp" ]] && continue
        if [[ "$comp" == "." || "$comp" == ".." ]]; then
          fail "--wallpaper tem componente proibido ($comp): $p"; return 1
        fi
      done
      [[ ! -L "$p" ]] || { fail "--wallpaper é symlink: $p"; return 1; }
      norm="$(realpath -m -- "$p" 2>/dev/null)" || { fail "--wallpaper realpath falhou: $p"; return 1; }
      [[ "$norm" == "$p" ]] || { fail "--wallpaper não normalizado ($p → $norm)"; return 1; }
      return 0
    }


# ---- validação ANTECIPADA do --wallpaper (antes de qualquer módulo) ----
# Se inválido, registra falha e o --apply aborta no plano (rc 3) sem tocar em nada.
if [[ -n "$WALL" ]]; then safe_wall "$WALL" || true; fi

snap_save() { local d="$1" rel
  safe_path "$d" || return 1
  rel="${d#"$H"/}"; mkdir -p -- "$(dirname -- "$SNAP/files/$rel")" && cp -p -- "$d" "$SNAP/files/$rel" && cmp -s -- "$d" "$SNAP/files/$rel" \
    || { fail "snapshot falhou: $d"; return 1; }
  printf '%s\n' "$d" >> "$SNAP/sobrescritos.lst"; }
inst_file() { local s="$1" d="$2" t anc
  safe_path "$d" || return 1
  if [[ -e "$d" || -L "$d" ]]; then
    [[ -f "$d" && ! -L "$d" ]] || { fail "destino não é arquivo regular: $d"; return 1; }
    if cmp -s -- "$s" "$d"; then N_IGUAL=$((N_IGUAL+1)); return 0; fi
    if (( DRY )); then N_SUBST=$((N_SUBST+1)); return 0; fi
    snap_save "$d" || return 1; N_SUBST=$((N_SUBST+1))
  else
    anc="$(dirname -- "$d")"
    while [[ ! -e "$anc" && ! -L "$anc" && "$anc" != "$H" && "$anc" != / ]]; do anc="$(dirname -- "$anc")"; done
    safe_path "$anc" >/dev/null 2>&1 || { fail "ancestral inseguro: $anc"; return 1; }
    [[ -d "$anc" && ! -L "$anc" && -w "$anc" ]] || { fail "sem como criar (ancestral não é diretório gravável: $anc): $d"; return 1; }
    if (( DRY )); then N_NOVO=$((N_NOVO+1)); return 0; fi
    printf '%s\n' "$d" >> "$SNAP/criados.lst"; N_NOVO=$((N_NOVO+1))
  fi
  safe_path "$d" || return 1
  mkdir -p -- "$(dirname -- "$d")" 2>/dev/null || { fail "mkdir falhou: $(dirname -- "$d")"; return 1; }
  safe_path "$d" || return 1
  t="$(mktemp "$d.gt-tmp.XXXXXX" 2>/dev/null)" || { fail "sem escrita em: $d"; return 1; }
  if cp -p -- "$s" "$t" && mv -f -- "$t" "$d"; then :; else rm -f -- "$t"; fail "cópia falhou: $d"; return 1; fi
  cmp -s -- "$s" "$d" || { fail "verificação pós-cópia DIFERE: $d"; return 1; }; }
tree_install() { local src="$1" dst="$2" f rel nm bad
  [[ -d "$src" ]] || { warn "ausente no repo: ${src#"$REPO"/}"; return 0; }
  bad="$(find "$src" -type l -print -quit)"; [[ -z "$bad" ]] || { fail "symlink no repo (recusado): ${bad#"$REPO"/}"; return 1; }
  while IFS= read -r -d '' f; do rel="${f#"$src"/}"; nm="${rel##*/}"
    case "${nm,,}" in times*.ttf|timesnewroman*|*.gt-tmp.*) warn "ignorado (proprietário/temporário): $rel"; N_PULADO=$((N_PULADO+1)); continue ;; esac
    inst_file "$f" "$dst/$rel" || true
  done < <(find "$src" -type f -print0 | sort -z); }
has_license() { find "$1" -maxdepth 2 -type f \( -iname 'LICENSE*' -o -iname 'COPYING*' -o -iname 'OFL*' -o -iname 'LICEN[CS]A*' \) -print -quit | grep -q .; }

lista_base() { ( cd "$REPO" || exit 1
  { { find plasma/fonts plasma/look-and-feel plasma/plasmoids plasma/aurorae kvantum kitty fastfetch -type f -print0 2>/dev/null; true; }
    for f in plasma/*.colors plasma/kdeglobals plasma/kwinrc plasma/plasmashellrc plasma/plasma-org.kde.plasma.desktop-appletsrc plasma/plasmoides.tsv packages.txt; do [[ -f "$f" ]] && printf '%s\0' "$f"; done; true; } | LC_ALL=C sort -zu ); }
lista_restauravel() { if (( GITONLY )); then LC_ALL=C comm -z -12 <(lista_base) <(git -C "$REPO" ls-files -z | LC_ALL=C sort -z); else lista_base; fi; }
verifica_manifesto() { local m="$REPO/MANIFESTO.sha256" a b
  if [[ ! -f "$m" ]]; then (( NOMAN )) && { MANWARN="SEM manifesto (--sem-manifesto): integridade do repo NÃO verificada."; return 0; }; return 1; fi
  ( cd "$REPO" && sha256sum -c --quiet MANIFESTO.sha256 ) >"$TMPD/man.out" 2>&1 || { head -5 "$TMPD/man.out" >&2; return 2; }
  lista_restauravel | tr '\0' '\n' | LC_ALL=C sort > "$TMPD/m.a"; sed -E 's/^[0-9a-f]{64} [ *]//' "$m" | LC_ALL=C sort > "$TMPD/m.b"
  a="$(LC_ALL=C comm -23 "$TMPD/m.a" "$TMPD/m.b")"; b="$(LC_ALL=C comm -13 "$TMPD/m.a" "$TMPD/m.b")"
  [[ -z "$a" && -z "$b" ]] || { echo "manifesto x repo divergem. Fora do manifesto: ${a:-nenhum} · Só no manifesto: ${b:-nenhum}" >&2; return 2; }; return 0; }

mod_pacotes() { local f="$REPO/packages.txt" line k n missing_o=() missing_a=()
  [[ -f "$f" ]] || { warn "packages.txt ausente"; return 0; }
  while IFS= read -r line; do line="${line%%#*}"; line="${line//[[:space:]]/}"; [[ -n "$line" ]] || continue
    k="${line%%:*}"; n="${line#*:}"
    [[ "$k" =~ ^(pacman|aur)$ && "$n" =~ ^[a-z0-9@._+-]+$ ]] || { fail "packages.txt linha inválida: $line"; continue; }
    if command -v pacman >/dev/null 2>&1 && pacman -Qq -- "$n" >/dev/null 2>&1; then N_IGUAL=$((N_IGUAL+1)); continue; fi
    [[ "$k" == pacman ]] && missing_o+=("$n") || missing_a+=("$n")
  done < "$f"
  if (( ${#missing_o[@]} )); then
    if (( PKGS && ! DRY )); then local SUDO=(); [[ -n "${GT_SUDO-sudo}" ]] && read -r -a SUDO <<< "${GT_SUDO-sudo}"
      "${SUDO[@]}" pacman -S --needed -- "${missing_o[@]}" || fail "pacman -S falhou: ${missing_o[*]}"
    else pend "pacotes oficiais faltando (use --pacotes): ${missing_o[*]}"; fi; fi
  (( ${#missing_a[@]} == 0 )) || pend "pacotes AUR faltando (instale com paru/yay): ${missing_a[*]}"; }
# Pasta de fonte em que TODO item é ignorável (proprietário/temporário): dispensa has_license.
# Pasta vazia NÃO é dispensada (cai na checagem normal de licença).
so_ignoraveis() { local f nm n=0
  while IFS= read -r -d '' f; do nm="${f##*/}"; n=$((n+1))
    case "${nm,,}" in times*.ttf|timesnewroman*|*.gt-tmp.*|.uuid) ;; *) return 1 ;; esac
  done < <(find "$1" ! -type d -print0); (( n > 0 )); }
mod_fontes() { local d any=0
  [[ -d "$REPO/plasma/fonts" ]] || { warn "plasma/fonts ausente no repo"; return 0; }
  for d in "$REPO"/plasma/fonts/*/; do [[ -d "$d" ]] || continue; d="${d%/}"; any=1
    so_ignoraveis "$d" && { warn "fonte só com itens ignorados (proprietário/temporário), sem checagem de licença: ${d#"$REPO"/}"; continue; }
    if ! has_license "$d"; then if (( LICOK )); then warn "fonte SEM licença no repo (liberada por --sem-licenca; NÃO publique): ${d#"$REPO"/}"; else fail "fonte SEM texto de licença no repo (recusada; use --sem-licenca só p/ restaurar cópia privada): ${d#"$REPO"/}"; continue; fi; fi
    tree_install "$d" "$H/.local/share/fonts/GoldTyrant/${d##*/}"; done
  (( any )) || warn "nenhuma fonte em plasma/fonts/*/"
  if (( ! DRY && any )) && command -v fc-cache >/dev/null 2>&1; then fc-cache -f "$H/.local/share/fonts/GoldTyrant" >/dev/null 2>&1 || warn "fc-cache falhou"; fi; }
mod_tema() { local f
  for f in "$REPO"/plasma/*.colors; do [[ -f "$f" ]] && inst_file "$f" "$H/.local/share/color-schemes/${f##*/}"; done
  tree_install "$REPO/plasma/aurorae/NordicGold" "$H/.local/share/aurorae/themes/NordicGold"
  [[ -f "$REPO/kvantum/kvantum.kvconfig" ]] && inst_file "$REPO/kvantum/kvantum.kvconfig" "$H/.config/Kvantum/kvantum.kvconfig"
  tree_install "$REPO/kvantum/GoldTyrant" "$H/.config/Kvantum/GoldTyrant"
  tree_install "$REPO/kitty" "$H/.config/kitty"; tree_install "$REPO/fastfetch" "$H/.config/fastfetch"
  [[ -f "$REPO/fastfetch/logo.png" ]] || pend "fastfetch/logo.png ausente no repo (sem licença confirmada?): forneça o logo à mão."; }
mod_lnf() { local d
  for d in "$REPO"/plasma/look-and-feel/*/; do [[ -d "$d" ]] || continue; d="${d%/}"
    [[ -f "$d/metadata.json" || -f "$d/metadata.desktop" ]] || { fail "Look-and-Feel sem metadata: ${d#"$REPO"/}"; continue; }
    tree_install "$d" "$H/.local/share/plasma/look-and-feel/${d##*/}"; done; }
mod_plasmoides() { local d id ver src ref inrepo t="$REPO/plasma/plasmoides.tsv" ids=" "
  for d in "$REPO"/plasma/plasmoids/*/; do [[ -d "$d" ]] || continue; d="${d%/}"
    [[ -f "$d/metadata.json" ]] || { fail "plasmoid sem metadata.json: ${d#"$REPO"/}"; continue; }
    if ! has_license "$d"; then if (( LICOK )); then warn "plasmoid SEM licença no repo (liberado por --sem-licenca; NÃO publique): ${d#"$REPO"/}"; else fail "plasmoid SEM texto de licença no repo (recusado; use --sem-licenca só p/ restaurar cópia privada): ${d#"$REPO"/}"; continue; fi; fi
    tree_install "$d" "$H/.local/share/plasma/plasmoids/${d##*/}"; done
  [[ -f "$t" ]] || { warn "plasma/plasmoides.tsv ausente: plasmoids externos NÃO verificados."; return 0; }
  while IFS=$'\t' read -r id ver src ref _ inrepo; do
    [[ -n "$id" && "$id" != \#* && "$id" != id ]] || continue; ids+="$id "
    [[ "$id" =~ ^[A-Za-z0-9._-]+$ && -n "${inrepo:-}" ]] || { fail "plasmoides.tsv linha inválida (6 colunas, '-' p/ vazio): $id"; continue; }
    if [[ "$inrepo" == sim ]]; then [[ -d "$REPO/plasma/plasmoids/$id" ]] || fail "plasmoides.tsv diz no_repo=sim mas falta plasma/plasmoids/$id"; continue; fi
    [[ -d "$H/.local/share/plasma/plasmoids/$id" || -d "/usr/share/plasma/plasmoids/$id" ]] && continue
    case "$src" in aur) pend "plasmoid $id v$ver: AUR → paru -S $ref" ;; store) pend "plasmoid $id v$ver: KDE Store → $ref (Descobrir/Adicionar widgets)" ;;
      git) pend "plasmoid $id v$ver: git → $ref + kpackagetool6 -t Plasma/Applet -i <dir>" ;; *) pend "plasmoid $id v$ver: manual → $ref" ;; esac
  done < "$t"
  for d in "$REPO"/plasma/plasmoids/*/; do [[ -d "$d" ]] || continue; d="${d%/}"; [[ "$ids" == *" ${d##*/} "* ]] || warn "plasmoid no repo fora de plasmoides.tsv: ${d##*/}"; done; }
stop_plasma() { (( NOPLASMA || DRY )) && return 0
  command -v pgrep >/dev/null 2>&1 && pgrep -x plasmashell >/dev/null 2>&1 || return 0
  command -v kquitapp6 >/dev/null 2>&1 || { fail "plasmashell ativo e sem kquitapp6: feche-o manualmente."; return 1; }
  STOPPED=1; kquitapp6 plasmashell >/dev/null 2>&1; local _i; for _i in $(seq 1 20); do pgrep -x plasmashell >/dev/null 2>&1 || return 0; sleep 0.5; done
  fail "plasmashell não encerrou em 10 s."; return 1; }
mod_plasma() { local f c url
  for f in kdeglobals kwinrc plasmashellrc; do [[ -f "$REPO/plasma/$f" ]] || { warn "plasma/$f ausente"; continue; }; stop_plasma || return 0
    inst_file "$REPO/plasma/$f" "$H/.config/$f"; done
  f="$REPO/plasma/plasma-org.kde.plasma.desktop-appletsrc"
  if [[ -f "$f" ]]; then stop_plasma || return 0
    c="$(cat -- "$f"; printf x)"; c="${c%x}"; c="${c//\/home\/USUARIO/$H}"
    if [[ -n "$WALL" ]]; then
      safe_wall "$WALL" || return 0
      [[ -f "$WALL" ]] || { fail "--wallpaper não é arquivo: $WALL"; return 0; }
      url="$(python3 -c 'import sys; from urllib.parse import quote; print(quote(sys.argv[1], safe="/"))' "$WALL")" || { fail "falha ao codificar URI do wallpaper"; return 0; }
      marker="file:///CAMINHO/DO/SEU/WALLPAPER"; c="${c//"$marker"/file://$url}"
    fi
    [[ "$c" != *CAMINHO/DO/SEU/WALLPAPER* ]] || pend "wallpaper: appletsrc tem marcador; use --wallpaper ARQ ou escolha no KDE."
    printf '%s' "$c" > "$TMPD/appletsrc"; inst_file "$TMPD/appletsrc" "$H/.config/plasma-org.kde.plasma.desktop-appletsrc"
  else warn "appletsrc ausente no repo"; fi
  if (( ! DRY )) && command -v qdbus6 >/dev/null 2>&1; then qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || warn "kwin reconfigure falhou (não crítico)"; fi; }

passada() { N_NOVO=0; N_SUBST=0; N_IGUAL=0; N_PULADO=0; FAILS=(); PEND=(); WARNS=(); [[ -z "$MANWARN" ]] || warn "$MANWARN"; local m; (( ! GITONLY )) || warn "--so-git: arquivos NÃO rastreados pelo Git não são verificados pelo manifesto."; for m in "${MODS[@]}"; do want "$m" && "mod_$m"; done; }
relatorio() { local x
  echo "== Gold Tyrant restore v$VERSAO · modo=$MODE · repo=$REPO"
  echo "novos=$N_NOVO substituídos=$N_SUBST iguais=$N_IGUAL pulados=$N_PULADO · falhas=${#FAILS[@]} pendências=${#PEND[@]} avisos=${#WARNS[@]}"
  for x in "${FAILS[@]}"; do echo "FALHA   $x"; done; for x in "${PEND[@]}"; do echo "PENDENTE $x"; done; for x in "${WARNS[@]}"; do echo "AVISO   $x"; done; }

# ---- rollback (valida TUDO antes de executar; falha em qualquer entrada inválida) ----
if [[ -n "$ROLLBACK" ]]; then
  ROLLBACK="$(realpath -e -- "$ROLLBACK" 2>/dev/null)" || die 2 "snapshot não encontrado."
  safe_path "$ROLLBACK" >/dev/null 2>&1 || die 2 "snapshot inseguro: $ROLLBACK"
  [[ "$ROLLBACK" == "$H"/* ]] || die 2 "snapshot fora do HOME: recusado."
  [[ -d "$ROLLBACK/files" && ! -L "$ROLLBACK/files" ]] || die 2 "snapshot/files inválido: $ROLLBACK"
  safe_path "$ROLLBACK/files" >/dev/null 2>&1 || die 2 "snapshot/files inseguro: $ROLLBACK/files"
  [[ -f "$ROLLBACK/sobrescritos.lst" && ! -L "$ROLLBACK/sobrescritos.lst" ]] || die 2 "snapshot/sobrescritos.lst inválido: $ROLLBACK"
  safe_path "$ROLLBACK/sobrescritos.lst" >/dev/null 2>&1 || die 2 "sobrescritos.lst inseguro"
  [[ -f "$ROLLBACK/criados.lst" && ! -L "$ROLLBACK/criados.lst" ]] || die 2 "snapshot/criados.lst inválido: $ROLLBACK"
  safe_path "$ROLLBACK/criados.lst" >/dev/null 2>&1 || die 2 "criados.lst inseguro"
  ROLL_FILES=(); ROLL_DEL=(); RC_PRE=0
  while IFS= read -r d; do [[ -n "$d" ]] || continue
    if ! safe_path "$d" >/dev/null 2>&1; then echo "FALHA entrada inválida em sobrescritos.lst: $d" >&2; RC_PRE=1; continue; fi
    rel="${d#"$H"/}"
    [[ -f "$ROLLBACK/files/$rel" && ! -L "$ROLLBACK/files/$rel" ]] || { echo "FALHA falta snapshot de: $d" >&2; RC_PRE=1; continue; }
    ROLL_FILES+=("$d"); done < "$ROLLBACK/sobrescritos.lst"
  while IFS= read -r d; do [[ -n "$d" ]] || continue
    if ! safe_path "$d" >/dev/null 2>&1; then echo "FALHA entrada inválida em criados.lst: $d" >&2; RC_PRE=1; continue; fi
    ROLL_DEL+=("$d"); done < "$ROLLBACK/criados.lst"
  (( RC_PRE == 0 )) || die 1 "rollback recusado: entradas inválidas (nada foi alterado)."
  echo "rollback: restaura ${#ROLL_FILES[@]} arquivo(s) e remove ${#ROLL_DEL[@]} criado(s)."
  printf 'Digite ROLLBACK para continuar: '; read -r ans; [[ "${ans:-}" == ROLLBACK ]] || die 3 "confirmação não recebida."
  rc=0
  for d in "${ROLL_FILES[@]}"; do
    safe_path "$d" >/dev/null 2>&1 || { echo "FALHA destino symlink/inseguro: $d" >&2; rc=1; continue; }
    [[ -f "$d" && ! -L "$d" ]] || { echo "FALHA destino não regular: $d" >&2; rc=1; continue; }
    rel="${d#"$H"/}"
    cp -p -- "$ROLLBACK/files/$rel" "$d" && cmp -s -- "$ROLLBACK/files/$rel" "$d" || { echo "FALHA restaurar: $d" >&2; rc=1; }
  done
  for d in "${ROLL_DEL[@]}"; do
    safe_path "$d" >/dev/null 2>&1 || { echo "FALHA destino symlink/inseguro: $d" >&2; rc=1; continue; }
    rm -f -- "$d" || { echo "FALHA remover criado: $d" >&2; rc=1; }
  done
  (( rc == 0 )) && echo "rollback concluído." || echo "rollback com falhas." >&2; exit "$rc"
fi
if (( GENMAN )); then lista_restauravel | ( cd "$REPO" && xargs -0 -r sha256sum -- ) > "$TMPD/man" || die 1 "falha ao gerar manifesto."
  [[ -s "$TMPD/man" ]] || die 1 "nada para listar."; mv -f -- "$TMPD/man" "$REPO/MANIFESTO.sha256"; echo "MANIFESTO.sha256: $(wc -l < "$REPO/MANIFESTO.sha256") arquivos (revise e commite)."; exit 0; fi
if (( GENTSV )); then out="$REPO/plasma/plasmoides.tsv"; [[ ! -e "$out" ]] || die 2 "já existe: $out (apague ou edite à mão)."
  PYTHON=""
  for py in python3 python; do
    if command -v "$py" >/dev/null 2>&1 && "$py" -c 'import sys; raise SystemExit(sys.version_info.major != 3)' >/dev/null 2>&1; then PYTHON="$py"; break; fi
  done
  [[ -n "$PYTHON" ]] || die 2 "Python 3 ausente."
  "$PYTHON" - "$REPO/plasma/plasmoids" "$TMPD/tsv" <<'PY' || die 1 "falha ao gerar tsv."
import json, os, sys
root, out = sys.argv[1:3]
def S(x):
    x = "" if x is None else str(x)
    return x.replace("\t", " ").replace("\r", " ").replace("\n", " ").strip() or "-"
rows = []
for d in sorted(os.listdir(root)) if os.path.isdir(root) else []:
    p = os.path.join(root, d)
    if not os.path.isdir(p): continue
    k = {}
    try: k = json.load(open(os.path.join(p, "metadata.json"), encoding="utf-8")).get("KPlugin", {})
    except Exception: pass
    rows.append("\t".join([S(d), S(k.get("Version")), "manual", "-", S(k.get("License")), "sim"]))
open(out, "w", encoding="utf-8").write("# id\tversao\tfonte(aur|store|git|manual)\tref\tlicenca\tno_repo(sim|nao)\nid\tversao\tfonte\tref\tlicenca\tno_repo\n" + "\n".join(rows) + "\n")
print(len(rows), "plasmoids")
PY
  mv -f -- "$TMPD/tsv" "$out"; echo "gerado: $out — edite fonte/ref/no_repo (nao) dos que NÃO vão no Git."; exit 0; fi
nl="$(find "$REPO" -path "$REPO/.git" -prune -o -name $'*\n*' -print -quit)"; [[ -z "$nl" ]] || die 3 "nome de arquivo com newline no repo: recusado."

verifica_manifesto; rcm=$?
if (( rcm == 1 )); then [[ "$MODE" == plan ]] && MANWARN="MANIFESTO.sha256 ausente (gere com --gerar-manifesto): integridade NÃO verificada." || die 3 "MANIFESTO.sha256 ausente: gere com --gerar-manifesto ou use --sem-manifesto."
elif (( rcm == 2 )); then die 3 "INTEGRIDADE do repo falhou (manifesto): nada foi alterado."; fi

DRY=1; passada; relatorio
if [[ "$MODE" == plan ]]; then echo "(plano: nada foi escrito. Para aplicar: --apply)"; (( ${#FAILS[@]} == 0 )) || exit 3; (( STRICT && ${#PEND[@]} )) && exit 3; exit 0; fi
(( ${#FAILS[@]} == 0 )) || die 3 "plano tem falhas: nada foi alterado."
(( ! STRICT || ${#PEND[@]} == 0 )) || die 3 "--estrito: há pendências: nada foi alterado."
printf '\nDigite RESTORE para aplicar: '; read -r ans; [[ "${ans:-}" == RESTORE ]] || die 3 "confirmação não recebida: nada foi alterado."
SNAP="${GT_SNAP_DIR:-$H/Gold-Tyrant-snapshot-restore-$(date +%Y%m%d-%H%M%S)}"
SNAP="$(realpath -m -- "$SNAP" 2>/dev/null)" || die 2 "caminho de snapshot inválido."
safe_path "$SNAP" >/dev/null 2>&1 || die 2 "snapshot inseguro: $SNAP"
[[ "$SNAP" == "$H"/* ]] || die 2 "snapshot fora do HOME: recusado."
case "$SNAP/" in "$REPO"/*) die 2 "snapshot dentro do repo." ;; esac
[[ "$REPO" == "$SNAP/"* ]] && die 2 "snapshot não pode conter o repositório."
[[ ! -e "$SNAP" ]] || die 2 "snapshot já existe: $SNAP"
mkdir -p -- "$SNAP/files" && chmod 700 "$SNAP" && : > "$SNAP/criados.lst" && : > "$SNAP/sobrescritos.lst" || die 1 "não criei snapshot."
safe_path "$SNAP" >/dev/null 2>&1 || die 1 "snapshot inseguro após criação: $SNAP"
DRY=0; passada; restart_plasma
if [[ "$MODE" == apply && -n "$WALL" && -f "$WALL" ]] && (( ! NOPLASMA && ${#FAILS[@]} == 0 )) && command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
  wdst="$H/.local/share/wallpapers/${WALL##*/}"
  mkdir -p -- "${wdst%/*}"; [[ -e "$wdst" || -L "$wdst" ]] || cp -- "$WALL" "$wdst"
  cmp -s -- "$WALL" "$wdst" || wdst="$WALL"
  for _i in {1..20}; do pgrep -x plasmashell >/dev/null 2>&1 && break; sleep 0.5; done
  sleep 5
  plasma-apply-wallpaperimage "$wdst" || echo "AVISO   wallpaper não aplicado: escolha $wdst no KDE."
fi
echo; { relatorio; echo "snapshot: $SNAP"; echo "desfazer: bash $SELF --rollback '$SNAP'"; } | tee "$SNAP/RELATORIO.txt"
(( ${#FAILS[@]} == 0 )) || exit 1; exit 0
