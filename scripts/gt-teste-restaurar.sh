#!/usr/bin/env bash
# Testa restaurar-gold-tyrant.sh em sandbox sintética (HOME e repo falsos, comandos do sistema simulados).
# Uso: bash gt-teste-restaurar.sh [--keep] /caminho/restaurar-gold-tyrant.sh
set -u; exec </dev/null
KEEP=0; SRC=""; for a in "$@"; do case "$a" in --keep) KEEP=1 ;; *) SRC="$a" ;; esac; done
[[ -f "$SRC" ]] || { echo "uso: $0 [--keep] SCRIPT" >&2; exit 2; }; SRC="$(realpath -- "$SRC")"
SB="$(mktemp -d "${TMPDIR:-/tmp}/gt rest.XXXXXX")"; P=0; F=0
fim() { if (( F>0 || KEEP )); then echo "sandbox preservada: $SB"; else rm -rf -- "$SB"; fi; }; trap fim EXIT
ok() { local n="$1"; shift; if "$@"; then P=$((P+1)); echo "PASS $n"; else F=$((F+1)); echo "FAIL $n"; fi; }
MK="$SB/mock"; mkdir -p "$MK"
cat > "$MK/pgrep" <<EOF
#!/usr/bin/env bash
[[ -e "$MK/stopped" ]] && exit 1 || exit 0
EOF
printf '#!/usr/bin/env bash\necho kquitapp6 >> "%s/calls"; touch "%s/stopped"\n' "$MK" "$MK" > "$MK/kquitapp6"
printf '#!/usr/bin/env bash\necho kstart >> "%s/calls"; rm -f "%s/stopped"\n' "$MK" "$MK" > "$MK/kstart"
printf '#!/usr/bin/env bash\nexec "$@"\n' > "$MK/setsid"
printf '#!/usr/bin/env bash\necho fc-cache >> "%s/calls"\n' "$MK" > "$MK/fc-cache"
printf '#!/usr/bin/env bash\necho "pacman $*" >> "%s/calls"\ncase "$1" in -Qq) [[ "$2" == -- ]] && n="$3" || n="$2"; [[ "$n" == kitty ]] ;; -S) [[ -n "${MOCK_PACMAN_FAIL:-}" ]] && exit 1; exit 0 ;; *) exit 1 ;; esac\n' "$MK" > "$MK/pacman"
REAL_COMM="$(command -v comm)"
printf '#!/usr/bin/env bash\n[[ "${LC_ALL:-}" == C ]] || { echo "comm: entrada fora de ordem (locale ${LANG:-?})" >&2; exit 1; }\nexec "%s" "$@"\n' "$REAL_COMM" > "$MK/comm"
chmod +x "$MK"/*
gman() { LANG=pt_BR.UTF-8 PATH="$MK:$PATH" HOME="$H" GT_ALLOW_ROOT=1 bash "$SRC" --repo "$R" --gerar-manifesto >/dev/null 2>&1; }
mk_world() { # NOME → H, R
  local b="$SB/$1"; H="$b/home dir"; R="$b/Gold Tyrant repo"; mkdir -p "$H" "$R"/{scripts,kitty,fastfetch,kvantum/GoldTyrant,plasma/aurorae/NordicGold,plasma/look-and-feel/org.gt/contents,plasma/plasmoids/com.gpl/contents,plasma/fonts/JB}
  echo "kitty-conf" > "$R/kitty/kitty.conf"; echo th > "$R/kitty/current-theme.conf"; echo '{}' > "$R/fastfetch/config.jsonc"; echo png > "$R/fastfetch/logo.png"
  echo kv > "$R/kvantum/kvantum.kvconfig"; echo kv2 > "$R/kvantum/GoldTyrant/GoldTyrant.kvconfig"; echo svg > "$R/kvantum/GoldTyrant/GoldTyrant.svg"
  echo gold > "$R/plasma/GoldTyrant.colors"; echo black > "$R/plasma/BlackTyrant.colors"; echo d > "$R/plasma/aurorae/NordicGold/decoration.svg"; echo m > "$R/plasma/aurorae/NordicGold/metadata.desktop"
  echo '{"KPlugin":{"Id":"org.gt"}}' > "$R/plasma/look-and-feel/org.gt/metadata.json"; echo 'var p;' > "$R/plasma/look-and-feel/org.gt/contents/layout.js"
  echo '{"KPlugin":{"Id":"com.gpl"}}' > "$R/plasma/plasmoids/com.gpl/metadata.json"; echo qml > "$R/plasma/plasmoids/com.gpl/contents/main.qml"; echo GPL > "$R/plasma/plasmoids/com.gpl/LICENSE"
  echo ttf1 > "$R/plasma/fonts/JB/JetBrainsMonoNL-Regular.ttf"; echo OFL > "$R/plasma/fonts/JB/OFL.txt"; echo prop > "$R/plasma/fonts/JB/times.ttf"
  echo '[General]' > "$R/plasma/kdeglobals"; echo kw > "$R/plasma/kwinrc"; echo ps > "$R/plasma/plasmashellrc"
  printf 'lastPreset=/home/USUARIO/.local/share/plasma/x\nImage=file:///CAMINHO/DO/SEU/WALLPAPER\n' > "$R/plasma/plasma-org.kde.plasma.desktop-appletsrc"
  printf '# id\tversao\tfonte\tref\tlicenca\tno_repo\nid\tversao\tfonte\tref\tlicenca\tno_repo\ncom.gpl\t1.0\tmanual\t-\tGPL\tsim\norg.ext.kvitals\t2.1\taur\tplasma6-applets-kvitals\tGPL\tnao\n' > "$R/plasma/plasmoides.tsv"
  printf '# pacotes\npacman:kitty\npacman:fastfetch\naur:kvantum-git\n' > "$R/packages.txt"
  mkdir -p "$H/.config"; echo "kdeglobals-ANTIGO" > "$H/.config/kdeglobals"; echo "kitty-antigo" > "$H/.config/kitty.keep"
  gman
}
RUNR() { local inp="$1"; shift; printf '%s\n' "$inp" | LANG=pt_BR.UTF-8 HOME="$H" PATH="$MK:$PATH" GT_ALLOW_ROOT=1 GT_SUDO="" GT_SNAP_DIR="${SNAPD:-$H/snap-1}" bash "$SRC" --repo "$R" "$@"; }
hh() { { find "$H" -mindepth 1 -printf 'E %y %m %s %p\n'; find "$H" -type f -print0 | xargs -0 -r sha256sum; } | sort | sha256sum | cut -c1-64; }
: > "$MK/calls"

echo "== lint"; ok bash-n bash -n "$SRC"; if command -v shellcheck >/dev/null; then ok shellcheck shellcheck -S warning "$SRC"; else echo "SKIP shellcheck"; fi
mk_world a; S0="$(hh)"
echo "== plan"
RUNR "" --plan >"$SB/plan.out" 2>&1; RC=$?
ok plan-rc0 test $RC = 0
ok plan-nada-escrito test "$S0" = "$(hh)"
ok plan-lista-novos grep -qE 'novos=[1-9]' "$SB/plan.out"
ok plan-pendencia-aur grep -q 'PENDENTE plasmoid org.ext.kvitals' "$SB/plan.out"
ok plan-pendencia-wallpaper grep -q 'PENDENTE wallpaper' "$SB/plan.out"
ok plan-times-ignorado grep -q 'ignorado.*times.ttf' "$SB/plan.out"
ok plan-nao-chama-plasma bash -c '! grep -q kquitapp6 "$1/calls"' _ "$MK"
echo "== confirmação"
RUNR "nao" --apply >/dev/null 2>&1; ok apply-sem-RESTORE-rc3 test $? = 3; ok apply-recusado-nada-escrito test "$S0" = "$(hh)"
RUNR "restore" --apply >/dev/null 2>&1; ok apply-minusculo-recusado test $? = 3
RUNR "RESTORE" --apply --sem-manifesto --wallpaper /nao/existe >/dev/null 2>&1; ok wallpaper-inexistente-recusa test $? = 3
ok sem-estado-parcial test "$S0" = "$(hh)"
echo "== apply"
echo "wall" > "$H/meu wall.jpg"; S0="$(hh)"
RUNR "RESTORE" --apply --pacotes --wallpaper "$H/meu wall.jpg" >"$SB/apply.out" 2>&1; RC=$?
ok apply-rc0 test $RC = 0
ok kitty-instalado cmp -s "$R/kitty/kitty.conf" "$H/.config/kitty/kitty.conf"
ok fonte-instalada cmp -s "$R/plasma/fonts/JB/JetBrainsMonoNL-Regular.ttf" "$H/.local/share/fonts/GoldTyrant/JB/JetBrainsMonoNL-Regular.ttf"
ok times-NAO-instalada test ! -e "$H/.local/share/fonts/GoldTyrant/JB/times.ttf"
ok lnf-instalado cmp -s "$R/plasma/look-and-feel/org.gt/contents/layout.js" "$H/.local/share/plasma/look-and-feel/org.gt/contents/layout.js"
ok plasmoid-instalado cmp -s "$R/plasma/plasmoids/com.gpl/contents/main.qml" "$H/.local/share/plasma/plasmoids/com.gpl/contents/main.qml"
ok kvantum-e-colors bash -c 'cmp -s "$1/kvantum/GoldTyrant/GoldTyrant.svg" "$2/.config/Kvantum/GoldTyrant/GoldTyrant.svg" && cmp -s "$1/plasma/GoldTyrant.colors" "$2/.local/share/color-schemes/GoldTyrant.colors" && cmp -s "$1/plasma/aurorae/NordicGold/decoration.svg" "$2/.local/share/aurorae/themes/NordicGold/decoration.svg"' _ "$R" "$H"
ok appletsrc-HOME-trocado bash -c 'grep -qF "lastPreset=$1/.local/share/plasma/x" "$1/.config/plasma-org.kde.plasma.desktop-appletsrc" && ! grep -q USUARIO "$1/.config/plasma-org.kde.plasma.desktop-appletsrc"' _ "$H"
ok wallpaper-url-encoded grep -qF "Image=file://${H// /%20}/meu%20wall.jpg" "$H/.config/plasma-org.kde.plasma.desktop-appletsrc"
ok kdeglobals-substituido cmp -s "$R/plasma/kdeglobals" "$H/.config/kdeglobals"
ok snapshot-guardou-antigo grep -qx "kdeglobals-ANTIGO" "$H/snap-1/files/.config/kdeglobals"
ok snapshot-lista-criados bash -c '[[ $(wc -l < "$1/snap-1/criados.lst") -ge 10 ]]' _ "$H"
ok arquivo-alheio-intocado grep -qx kitty-antigo "$H/.config/kitty.keep"
ok plasma-parado-e-reiniciado bash -c 'grep -q kquitapp6 "$1/calls" && grep -q kstart "$1/calls" && [[ ! -e "$1/stopped" ]]' _ "$MK"
ok fc-cache-e-pacman bash -c 'grep -q fc-cache "$1/calls" && grep -q "pacman -S --needed -- fastfetch" "$1/calls"' _ "$MK"
ok pendencia-aur-no-relatorio grep -q 'PENDENTE pacotes AUR faltando.*kvantum-git' "$H/snap-1/RELATORIO.txt"
ok sem-tmp-residual bash -c '! find "$1" -name "*.gt-tmp.*" | grep -q .' _ "$H"
echo "== idempotência"
SNAPD="$H/snap-2" RUNR "RESTORE" --apply --wallpaper "$H/meu wall.jpg" >"$SB/apply2.out" 2>&1; ok idempotente-rc0 test $? = 0
ok idempotente-zero-mudancas grep -q 'novos=0 substituídos=0' "$SB/apply2.out"
echo "== rollback"
SNAPD="$H/snap-1" RUNR "ROLLBACK" --rollback "$H/snap-1" >"$SB/rb.out" 2>&1; ok rollback-rc0 test $? = 0
ok rollback-restaura-antigo grep -qx "kdeglobals-ANTIGO" "$H/.config/kdeglobals"
ok rollback-remove-criados bash -c '[[ ! -e "$1/.config/kitty/kitty.conf" && ! -e "$1/.local/share/fonts/GoldTyrant/JB/JetBrainsMonoNL-Regular.ttf" ]]' _ "$H"
ok rollback-recusa-sem-confirmar bash -c 'printf "x\n" | HOME="$1" GT_ALLOW_ROOT=1 bash "$2" --repo "$3" --rollback "$1/snap-1" >/dev/null 2>&1; [[ $? == 3 ]]' _ "$H" "$SRC" "$R"
echo "== integridade do repo"
mk_world b; S0="$(hh)"; echo adulterado >> "$R/kitty/kitty.conf"
RUNR "RESTORE" --apply >/dev/null 2>&1; ok manifesto-adulterado-rc3 test $? = 3; ok manifesto-adulterado-nada-escrito test "$S0" = "$(hh)"
mk_world c; echo extra > "$R/kitty/extra.conf"; RUNR "RESTORE" --apply >/dev/null 2>&1; ok arquivo-fora-do-manifesto-rc3 test $? = 3
mk_world d; rm "$R/MANIFESTO.sha256"; RUNR "RESTORE" --apply >/dev/null 2>&1; ok sem-manifesto-recusa test $? = 3
RUNR "RESTORE" --apply --sem-manifesto >/dev/null 2>&1; ok sem-manifesto-flag-aplica test $? = 0
mk_world e
if ln -s /etc/passwd "$R/kitty/link" 2>/dev/null && [[ -L "$R/kitty/link" ]]; then gman; RUNR "RESTORE" --apply >/dev/null 2>&1; ok symlink-no-repo-recusa test $? = 3
else echo "SKIP symlink-no-repo-recusa (ambiente não permite criar symlink)"; fi
mk_world f; rm "$R/plasma/plasmoids/com.gpl/LICENSE"; gman; RUNR "RESTORE" --apply >/dev/null 2>&1; ok plasmoid-sem-licenca-recusa test $? = 3
mk_world g; rm "$R/plasma/fonts/JB/OFL.txt"; gman; RUNR "RESTORE" --apply >/dev/null 2>&1; ok fonte-sem-licenca-recusa test $? = 3
mk_world h; ok estrito-recusa-pendencias bash -c 'RUNR() { :; }; printf "RESTORE\n" | HOME="$1" PATH="$2:$PATH" GT_ALLOW_ROOT=1 bash "$3" --repo "$4" --apply --estrito >/dev/null 2>&1; [[ $? == 3 ]]' _ "$H" "$MK" "$SRC" "$R"
echo "== falha no meio: Plasma tem de voltar + rollback total"
mk_world i; rm -f "$MK/stopped"; : > "$MK/calls"; echo "eu sou arquivo" > "$H/.config/kitty"; S0="$(hh)"
SNAPD="$H/snap-f" RUNR "RESTORE" --apply >"$SB/f.out" 2>&1; ok falha-rc3-no-plano test $? = 3
hf() { find "$H" -type f -not -path "$H/snap-*" -print0 | xargs -0 -r sha256sum | sort | sha256sum | cut -c1-64; }
mk_world j; rm -f "$MK/stopped"; : > "$MK/calls"; echo "wall" > "$H/w.jpg"; HF0="$(hf)"
MOCK_PACMAN_FAIL=1 SNAPD="$H/snap-g" RUNR "RESTORE" --apply --pacotes --wallpaper "$H/w.jpg" >"$SB/g.out" 2>&1; ok falha-apply-rc1 test $? = 1
ok falha-reportada grep -q 'FALHA   pacman -S falhou' "$SB/g.out"
ok falha-plasma-reiniciado bash -c 'grep -q kquitapp6 "$1/calls" && grep -q kstart "$1/calls" && [[ ! -e "$1/stopped" ]]' _ "$MK"
ok falha-restante-aplicado test -f "$H/.config/kitty/kitty.conf"
RUNR "ROLLBACK" --rollback "$H/snap-g" >/dev/null 2>&1; ok falha-rollback-rc0 test $? = 0
ok falha-rollback-estado-identico test "$HF0" = "$(hf)"
chmod -R u+w "$H" 2>/dev/null
echo "== regressões do uso real"
mk_world k; rm -rf "$R/plasma/look-and-feel" "$R/plasma/aurorae" "$R/plasma/fonts" "$R/kvantum"; rm -f "$R/MANIFESTO.sha256"; rm -f "$R/packages.txt" "$R/plasma/plasmoides.tsv"
LANG=pt_BR.UTF-8 PATH="$MK:$PATH" HOME="$H" GT_ALLOW_ROOT=1 bash "$SRC" --repo "$R" --gerar-manifesto >/dev/null 2>&1; ok manifesto-com-pastas-opcionais-ausentes test $? = 0
mk_world l; rm "$R/plasma/plasmoids/com.gpl/LICENSE" "$R/plasma/fonts/JB/OFL.txt"; gman
RUNR "RESTORE" --apply --sem-licenca >"$SB/l.out" 2>&1; ok sem-licenca-aplica-rc0 test $? = 0
ok sem-licenca-instalou test -f "$H/.local/share/plasma/plasmoids/com.gpl/contents/main.qml"
ok sem-licenca-avisa grep -q 'NÃO publique' "$SB/l.out"
mk_world m; rm "$R/plasma/plasmoides.tsv"; HOME="$H" GT_ALLOW_ROOT=1 bash "$SRC" --repo "$R" --gerar-plasmoides-tsv >/dev/null 2>&1; ok gerar-tsv-rc0 test $? = 0
ok gerar-tsv-conteudo grep -qP '^com\.gpl\t-\tmanual\t-\t-\tsim$' "$R/plasma/plasmoides.tsv"
HOME="$H" GT_ALLOW_ROOT=1 bash "$SRC" --repo "$R" --gerar-plasmoides-tsv >/dev/null 2>&1; ok gerar-tsv-nao-sobrescreve test $? = 2
echo "== --so-git (manifesto só dos rastreados; extras locais não quebram)"
mk_world n; rm -f "$R/MANIFESTO.sha256"; git -C "$R" init -q -b main . ; echo '*.ttf' > "$R/.gitignore"
git -C "$R" add kitty kvantum fastfetch plasma/GoldTyrant.colors plasma/BlackTyrant.colors plasma/kdeglobals plasma/kwinrc plasma/plasmashellrc plasma/plasma-org.kde.plasma.desktop-appletsrc plasma/aurorae plasma/look-and-feel .gitignore
echo extra-local > "$R/kitty/privado-nao-versionado.conf"
LANG=pt_BR.UTF-8 PATH="$MK:$PATH" HOME="$H" GT_ALLOW_ROOT=1 bash "$SRC" --repo "$R" --so-git --gerar-manifesto >/dev/null 2>&1; ok sogit-gera-rc0 test $? = 0
ok sogit-manifesto-sem-extras bash -c '! grep -q "privado-nao-versionado" "$1/MANIFESTO.sha256" && ! grep -q "plasmoids/" "$1/MANIFESTO.sha256" && grep -q "kitty/kitty.conf" "$1/MANIFESTO.sha256"' _ "$R"
RUNR "RESTORE" --apply --so-git --sem-licenca >"$SB/n.out" 2>&1; ok sogit-apply-rc0 test $? = 0
ok sogit-avisa grep -q 'NÃO rastreados' "$SB/n.out"
RUNR "" --plan >/dev/null 2>&1; ok sem-sogit-extra-recusa test $? = 3
echo "== plan sem manifesto avisa"
mk_world o; rm -f "$R/MANIFESTO.sha256"; RUNR "" --plan >"$SB/o.out" 2>&1; ok plan-sem-manifesto-rc0 test $? = 0
ok plan-sem-manifesto-avisa grep -q 'AVISO   MANIFESTO.sha256 ausente' "$SB/o.out"
echo "== proteção de caminhos HOME/snapshot"
mk_world p; OUT="$SB/outside-home"; mkdir -p "$OUT"
rm -rf -- "$H/.config"
if ln -s "$OUT" "$H/.config" 2>/dev/null && [[ -L "$H/.config" ]]; then
  S0="$(hh)"
  RUNR "RESTORE" --apply --sem-manifesto >"$SB/p.out" 2>&1; RC=$?
  ok symlink-ancestral-recusa test "$RC" = 3
  ok symlink-ancestral-sem-escrita test "$(find "$OUT" -type f | wc -l)" = 0
  ok symlink-ancestral-home-intacto test "$S0" = "$(hh)"
else echo "SKIP symlink-ancestral-protecao (ambiente não permite criar symlink)"; fi
echo "== rollback path traversal (ambas as listas)"
mk_world q; OUT="$SB/outside-rollback"; mkdir -p "$OUT" "$H/snap-evil/files"; echo preservar > "$OUT/keep"
: > "$H/snap-evil/sobrescritos.lst"; printf '%s\n' "$OUT/keep" > "$H/snap-evil/criados.lst"
RUNR "ROLLBACK" --rollback "$H/snap-evil" >"$SB/q.out" 2>&1; RC=$?
ok rollback-path-traversal-criados-rc1 test "$RC" = 1
ok rollback-path-traversal-criados-preserva-fora grep -qx preservar "$OUT/keep"
mk_world q2; OUT="$SB/outside-rollback2"; mkdir -p "$OUT" "$H/snap-evil2/files"; echo preservar > "$OUT/keep"
printf '%s\n' "$OUT/keep" > "$H/snap-evil2/sobrescritos.lst"; : > "$H/snap-evil2/criados.lst"
RUNR "ROLLBACK" --rollback "$H/snap-evil2" >"$SB/q2.out" 2>&1; RC=$?
ok rollback-path-traversal-sobrescritos-rc1 test "$RC" = 1
ok rollback-path-traversal-sobrescritos-preserva-fora grep -qx preservar "$OUT/keep"
echo "== v1.3: rejeição de componentes . e .. no safe_path"
mk_world r
WALL_EVIL="$H/subdir/../w.jpg"
mkdir -p "$H/subdir"; echo "wall-ev" > "$H/w.jpg"
S0="$(hh)"
RUNR "RESTORE" --apply --sem-manifesto --wallpaper "$WALL_EVIL" >"$SB/r1.out" 2>&1; RC=$?
ok v13-wallpaper-dotdot-recusa test "$RC" = 3
ok v13-wallpaper-dotdot-home-intacto test "$S0" = "$(hh)"
mk_world r2; OUT="$SB/outside-r2"; mkdir -p "$OUT" "$H/snap-ev/files"; echo preservar > "$OUT/keep"
: > "$H/snap-ev/sobrescritos.lst"
printf '%s\n' "$H/../outside-r2/keep" > "$H/snap-ev/criados.lst"
RUNR "ROLLBACK" --rollback "$H/snap-ev" >"$SB/r2.out" 2>&1; RC=$?
ok v13-criados-dotdot-rc1 test "$RC" = 1
ok v13-criados-dotdot-preserva-fora grep -qx preservar "$OUT/keep"
ok v13-criados-dotdot-home-intacto test -d "$H/snap-ev"
mk_world r3; OUT="$SB/outside-r3"; mkdir -p "$OUT" "$H/snap-ev3/files"; echo preservar > "$OUT/keep"
printf '%s\n' "$H/../outside-r3/keep" > "$H/snap-ev3/sobrescritos.lst"
: > "$H/snap-ev3/criados.lst"
RUNR "ROLLBACK" --rollback "$H/snap-ev3" >"$SB/r3.out" 2>&1; RC=$?
ok v13-sobrescritos-dotdot-rc1 test "$RC" = 1
ok v13-sobrescritos-dotdot-preserva-fora grep -qx preservar "$OUT/keep"
mk_world r4; OUT="$SB/outside-r4"; mkdir -p "$OUT" "$H/snap-ev4/files"; echo preservar > "$OUT/keep"
printf '%s\n' "$H/./keep" > "$H/snap-ev4/criados.lst"
: > "$H/snap-ev4/sobrescritos.lst"
RUNR "ROLLBACK" --rollback "$H/snap-ev4" >"$SB/r4.out" 2>&1; RC=$?
ok v13-criados-dot-rc1 test "$RC" = 1
ok v13-criados-dot-preserva-fora grep -qx preservar "$OUT/keep"
ok v13-sandbox-externa-intacta bash -c '
  total=0
  for d in "$1/outside-rollback" "$1/outside-rollback2" "$1/outside-r2" "$1/outside-r3" "$1/outside-r4"; do
    n=$(find "$d" -type f | wc -l); [[ "$n" == 1 ]] || exit 1
    grep -qx preservar "$d/keep" || exit 1
    total=$((total+n))
  done
  [[ "$total" == 5 ]]
' _ "$SB"
ok v13-outside-home-vazio test "$(find "$SB/outside-home" -type f | wc -l)" = 0
echo "== resumo: PASS=$P FAIL=$F"; [[ $F -eq 0 ]]