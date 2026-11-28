# Gold Tyrant (暴君 / 黄金)

Tema preto e dourado para **CachyOS + KDE Plasma 6.8 (Wayland)**: terminal Kitty, painel Fastfetch, estilo Kvantum, decoração de janelas e painel do Plasma com os kanjis **暴君** (tirano) e **黄金** (dourado).

Feito para combinar com um wallpaper escuro com detalhes em dourado envelhecido: fundo semitransparente, texto creme e acentos dourados.

## O que tem no repositório

```
Gold-Tyrant/
├── kitty/
│   ├── kitty.conf
│   └── current-theme.conf
├── fastfetch/
│   └── config.jsonc
├── kvantum/
│   ├── kvantum.kvconfig
│   └── GoldTyrant/
├── plasma/
│   ├── BlackTyrant.colors
│   ├── GoldTyrant.colors
│   ├── aurorae/
│   │   └── NordicGold/         # decoração de janelas (derivada do Nordic)
│   ├── plasma-org.kde.plasma.desktop-appletsrc
│   ├── plasmashellrc
│   ├── kdeglobals
│   ├── kwinrc
│   └── widgets-instalados.txt
├── scripts/
│   └── salvar-tema.sh          # cria o backup de referência
├── .gitignore
└── README.md
```

**Não estão no repositório** (traga os seus): wallpapers, o `logo.png` do fastfetch, fontes e o código dos widgets de terceiros. Imagens e fontes ficam de fora porque são de terceiros e pessoais.

## Antes de instalar: proteja o que você já tem

A instalação **sobrescreve** as suas configurações de Kitty, Kvantum e Plasma. Crie antes um backup. O `-n` não sobrescreve um backup que já exista:

```bash
mkdir -p ~/backup-antes-do-tema
cp -an ~/.config/kitty ~/.config/fastfetch ~/.config/Kvantum ~/backup-antes-do-tema/
cp -an ~/.config/kdeglobals ~/.config/kwinrc ~/.config/plasmashellrc \
   ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/backup-antes-do-tema/
```

Se aparecer "No such file or directory", esse item não existe no seu sistema. Mensagens "not replacing" indicam que a cópia já existia.

Se você já usa o `scripts/salvar-tema.sh`, o backup dele (ver "Backup e restauração") é mais completo.

## Instalação

Os comandos funcionam em bash e em fish. Rode a partir da pasta do repositório (`cd ~/Gold-Tyrant`).

### 1. Pacotes

```bash
sudo pacman -S --needed git kitty fastfetch fish kvantum \
  ttf-jetbrains-mono-nerd noto-fonts-cjk
```

`noto-fonts-cjk` é necessário para os kanjis aparecerem.

### 2. Kitty

Copie os dois arquivos pelo nome (não use `kitty/*`, que pode tentar copiar o mesmo arquivo duas vezes):

```bash
mkdir -p ~/.config/kitty
cp kitty/kitty.conf ~/.config/kitty/kitty.conf
cp kitty/current-theme.conf ~/.config/kitty/current-theme.conf
```

Feche e abra o Kitty. A transparência é `background_opacity 0.50` sobre fundo `#000000`.

**Não use `background_blur`.** No KDE com Wayland ele deixou o fundo quase todo preto. O efeito de desfoque do próprio KWin (*Efeitos da área de trabalho → Desfoque*) é a opção segura.

### 3. Fastfetch

```bash
mkdir -p ~/.config/fastfetch
cp fastfetch/config.jsonc ~/.config/fastfetch/config.jsonc
```

O logo é uma imagem sua em `~/.config/fastfetch/logo.png`, que não vem no repositório. A configuração usa estes valores:

```json
"logo": {
  "type": "kitty-direct",
  "source": "~/.config/fastfetch/logo.png",
  "width": 33,
  "height": 26,
  "padding": { "top": 4, "left": 2, "right": 4 }
}
```

Use uma imagem em retrato, de proporção parecida com 540 x 840. Com outra proporção, ajuste `width` e `height`. Sem logo, apague o bloco `"logo"`. O `kitty-direct` só funciona dentro do Kitty.

### 4. Kvantum

```bash
mkdir -p ~/.config/Kvantum
cp -r kvantum/GoldTyrant ~/.config/Kvantum/
cp kvantum/kvantum.kvconfig ~/.config/Kvantum/kvantum.kvconfig
kvantummanager --set GoldTyrant
kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle kvantum
```

A translucidez das janelas é `reduce_window_opacity=20`, e a lista do Dolphin usa `transparent_dolphin_view=true`. Feche o Dolphin por completo antes de abri-lo de novo.

### 5. Esquemas de cores

```bash
mkdir -p ~/.local/share/color-schemes
cp plasma/*.colors ~/.local/share/color-schemes/
plasma-apply-colorscheme BlackTyrant
plasma-apply-colorscheme --accent-color "#c9a961"
```

O `plasma-apply-colorscheme --list-schemes` mostra os esquemas disponíveis. Para voltar ao anterior, aplique o nome dele.

### 6. Decoração das janelas (Aurorae NordicGold)

```bash
mkdir -p ~/.local/share/aurorae/themes
cp -r plasma/aurorae/NordicGold ~/.local/share/aurorae/themes/
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme __aurorae__svg__NordicGold
```

Saia e entre na sessão para a barra de título recarregar. Para voltar ao tema original, troque `__aurorae__svg__NordicGold` por `__aurorae__svg__Nordic`, se ele estiver instalado.

### 7. Painel do Plasma

Os widgets precisam estar instalados **antes** de restaurar o layout, senão o painel mostra "widget não instalado". A lista está em `plasma/widgets-instalados.txt`. Os principais são **Command Output** (os dois kanjis), **KVitals**, **Panel Colorizer** e **Nothing Dynamic Island**. Instale pela loja: *modo de edição do painel → Adicionar widgets → Obter novos widgets*.

Rode a partir da raiz do repositório (`cd ~/Gold-Tyrant`). Antes de mexer no Plasma, confirme que os quatro arquivos existem e prepare a cópia do layout com o seu usuário no lugar de `/home/USUARIO`:

```bash
ls plasma/plasma-org.kde.plasma.desktop-appletsrc plasma/plasmashellrc plasma/kdeglobals plasma/kwinrc
sed "s|/home/USUARIO|$HOME|g" plasma/plasma-org.kde.plasma.desktop-appletsrc > ~/.cache/gold-tyrant-appletsrc
grep -c USUARIO ~/.cache/gold-tyrant-appletsrc
```

Se o `ls` reclamar de algum arquivo, ou se o `grep` não mostrar `0`, **pare aqui**: nada foi alterado.

Com tudo certo, feche o Plasma, copie e reinicie. Os `&&` fazem a sequência parar na primeira falha, e o Plasma só inicia se todas as cópias deram certo:

```bash
kquitapp6 plasmashell
cp ~/.cache/gold-tyrant-appletsrc ~/.config/plasma-org.kde.plasma.desktop-appletsrc && cp plasma/plasmashellrc plasma/kdeglobals plasma/kwinrc ~/.config/ && kstart plasmashell
```

Saia e entre na sessão depois.

**Se algum `cp` falhou**, o Plasma ficou fechado e a configuração pode estar pela metade. Volte ao que você tinha (cópia feita em "Antes de instalar") e reinicie:

```bash
cp ~/backup-antes-do-tema/plasma-org.kde.plasma.desktop-appletsrc ~/backup-antes-do-tema/plasmashellrc ~/backup-antes-do-tema/kdeglobals ~/backup-antes-do-tema/kwinrc ~/.config/
kstart plasmashell
```

Se a pasta `~/backup-antes-do-tema` não existir, rode só `kstart plasmashell` e investigue a mensagem de erro do `cp` antes de tentar de novo.

### 8. Wallpaper

Copie a sua imagem para o disco do Linux (evite uma partição NTFS, que pode não estar montada no login) e aplique:

```bash
mkdir -p ~/.local/share/wallpapers
cp /caminho/da/imagem.png ~/.local/share/wallpapers/gold-tyrant.png
plasma-apply-wallpaperimage ~/.local/share/wallpapers/gold-tyrant.png
```

## Atalhos do KDE

Os atalhos ficam em `~/.config/kglobalshortcutsrc`, que **não** faz parte do repositório. Configure em *Configurações do sistema → Teclado → Atalhos*:

| Atalho | Ação |
|---|---|
| `Meta + 1` a `Meta + 5` | Alternar para a área de trabalho virtual 1 a 5 |
| `Ctrl + Tab` | Minimizar as janelas e mostrar a visualização das áreas de trabalho (o cubo) |

Detalhes que evitam conflitos:

- Por padrão, `Meta + 1` a `5` ativam as entradas do gerenciador de tarefas do painel. Remova esses atalhos de "Ativar entrada do gerenciador de tarefas" antes de usá-los para as áreas de trabalho.
- Procure por "Mudar para a área de trabalho" (em inglês, *Switch to Desktop*) para cada uma das cinco áreas.
- O KDE só relê atalhos gravados direto no arquivo depois de sair e entrar na sessão. Gravar pela tela de atalhos vale na hora.
- O efeito de cubo é configurado em *Efeitos da área de trabalho → Gerenciamento de janelas → Cube*.

## Os kanjis da barra (Command Output)

Dois widgets **Command Output**, um por texto. Se o layout foi restaurado no passo 7, eles já voltam configurados. Para recriar à mão:

| Widget | Command | Run Command Every |
|---|---|---|
| 暴君 | `echo "暴君"` | `3600000` ms |
| 黄金 | `echo "黄金"` | `3600000` ms |

Cor e fonte ficam na aba de aparência do widget (fonte Noto Sans CJK JP em negrito).

## Paleta

| Uso | Cor |
|---|---|
| Fundo (Kitty) | `#000000` com opacidade 0.50 |
| Fundo (Kvantum e esquema) | `#1d1b1a` |
| Texto | creme `#e8dfc8` |
| Dourado principal | `#c9a961` |
| Dourado claro | `#f0d080` |
| Dourado escuro | `#8a7340` |

Os valores exatos estão em `kitty/kitty.conf` (bloco "Preto e dourado"), em `fastfetch/config.jsonc` (formato RGB `38;2;R;G;B`) e em `kvantum/GoldTyrant/GoldTyrant.kvconfig`.

## Backup e restauração

O `scripts/salvar-tema.sh` cria um backup de referência com Kitty, Kvantum, Plasma, widgets, fontes locais, wallpapers e o logo atual. Ele grava uma lista de verificação (`SHA256SUMS`) e um `RESTAURAR.sh` dentro do backup:

```bash
bash scripts/salvar-tema.sh ~/Backup-Tema-AAAA-MM-DD
bash ~/Backup-Tema-AAAA-MM-DD/RESTAURAR.sh
```

Cuidados:

- Se o destino já existir, o script recusa e não altera nada. Backups anteriores não são sobrescritos.
- O restaurador confere a lista de verificação antes de copiar e **sobrescreve** as configurações atuais. Ele guarda uma cópia do estado atual antes, mas confirme onde ela fica na saída do script.
- Backups contêm dados pessoais (caminhos, fontes, wallpapers). Mantenha-os fora do Git.
- Guarde uma cópia fora da partição raiz, por exemplo `tar czf /data1/Backup-Tema.tar.gz -C ~ Backup-Tema-AAAA-MM-DD`.

## Solução de problemas

- **Fundo do Kitty todo preto:** procure `background_blur` no `kitty.conf` e apague a linha (`sed -i '/^background_blur/d' ~/.config/kitty/kitty.conf`). Feche e abra o Kitty.
- **Kanjis como quadrados:** instale `noto-fonts-cjk` e rode `fc-cache -fv`.
- **Widget "não instalado":** instale pelo passo 7 e reinicie com `kquitapp6 plasmashell; kstart plasmashell`.
- **Fastfetch sem imagem:** confira `~/.config/fastfetch/logo.png` e rode dentro do Kitty.
- **Painel voltou ao anterior:** o Plasma estava aberto ao copiar. Feche com `kquitapp6 plasmashell`, copie de novo e inicie com `kstart plasmashell`.
- **Alt + Tab sem seleção por mouse ou sem o botão X:** desative scripts de KWin de terceiros em *Gerenciamento de janelas → Scripts do KWin*. Um script que movia janelas entre áreas de trabalho causou esse problema.
- **Wallpaper some depois de reiniciar:** ele estava numa partição NTFS que ainda não tinha sido montada. Use a cópia em `~/.local/share/wallpapers`.

## Créditos e licenças

- **NordicGold** é uma versão do tema Aurorae **Nordic**, de eliverlara, com as cores trocadas por preto e dourado. O arquivo `metadata.desktop` do tema indica a licença GPLv3. Mantenha o crédito do autor original e a licença dessa pasta. Se este repositório for publicado, inclua o texto da GPLv3 junto com `plasma/aurorae/NordicGold`.
- O restante do repositório são arquivos de configuração pessoais, sem licença definida.
- O wallpaper e a imagem do logo pertencem aos seus autores e não fazem parte deste repositório.
