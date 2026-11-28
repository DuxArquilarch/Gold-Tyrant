# <div align="center">Gold Tyrant</div>
### <div align="center">Instruções</div>

---

## 暴君 — Estrutura

- `fastfetch/` — informações e apresentação do sistema.
- `kitty/` — configuração e aparência do terminal.
- `kvantum/` — tema visual das aplicações Qt.
- `plasma/` — configurações, cores, painéis, widgets e decoração de janelas.
- `scripts/` — scripts de manutenção e backup.

## 黄金 — Componentes

### Fastfetch
- `config.jsonc` — layout, módulos, cores e informações exibidas.
- `logo.png` — logo utilizado na apresentação.

### Kitty
- `kitty.conf` — configuração principal, fontes, atalhos e comportamento.
- `current-theme.conf` — esquema de cores do terminal.

### Kvantum
- `kvantum.kvconfig` — configuração e seleção do tema.
- `GoldTyrant.kvconfig` — parâmetros visuais.
- `GoldTyrant.svg` — elementos gráficos do tema.

### Plasma
- `kdeglobals` — configurações globais e aparência das aplicações KDE.
- `kwinrc` — comportamento e configurações do KWin.
- `plasmashellrc` — configurações do Plasma.
- `plasma-org.kde.plasma.desktop-appletsrc` — layout, painéis e widgets.
- `BlackTyrant.colors` — esquema de cores BlackTyrant.
- `GoldTyrant.colors` — esquema de cores GoldTyrant.
- `widgets-instalados.txt` — lista dos widgets utilizados.

### Aurorae — NordicGold
- `NordicGoldrc` — configurações da decoração.
- `metadata.desktop` — identificação do tema.
- `decoration.svg` — decoração das janelas.
- `close.svg` — botão fechar.
- `minimize.svg` — botão minimizar.
- `maximize.svg` — botão maximizar.
- `restore.svg` — botão restaurar.
- `keepabove.svg` — manter janela acima.
- `keepbelow.svg` — manter janela abaixo.
- `alldesktops.svg` — elemento de todas as áreas de trabalho.
- `.directory` — informações do diretório.

## 暴君 — Scripts

### `scripts/salvar-tema.sh`

Script utilizado para salvar as configurações do tema e reunir os arquivos selecionados em uma estrutura de backup.

- Realiza o salvamento dos componentes definidos pelo script.
- Mantém arquivos de configuração e recursos do tema.
- Possui opções de execução que devem ser verificadas antes de utilizar.
- Operações de substituição podem afetar arquivos existentes.

O script deve ser revisado antes da execução, especialmente quando utilizar opções de substituição. Os backups não devem ser apagados sem verificar seu conteúdo.

## 黄金 — Modificação

- Configurações podem ser editadas para ajustar aparência e comportamento.
- Cores, fontes, atalhos e textos podem ser modificados.
- SVGs podem ser alterados mantendo seus nomes e referências.
- Widgets podem ser substituídos, desde que suas dependências sejam preservadas.
- Scripts devem acompanhar mudanças na estrutura dos arquivos.

## 暴君 — Remoção

Podem ser removidos quando comprovadamente desnecessários:

- Arquivos temporários.
- Logs.
- Cópias duplicadas.
- Testes antigos.
- Recursos substituídos e sem referências.

Não remover configurações, imagens, SVGs ou arquivos utilizados pelos scripts sem verificar suas dependências.

## 黄金 — Preservação

- Fazer backup antes de alterar configurações importantes.
- Não substituir arquivos completos por versões padrão sem revisão.
- Preservar atalhos, layout, widgets, fontes e referências.
- Não apagar backups sem verificar seu conteúdo.
- Arquivos ignorados pelo Git não são necessariamente dispensáveis.
- Revisar scripts antes de executar operações de substituição.
- Testar alterações antes de aplicá-las definitivamente.

## 暴君 — Git

Verificar o estado do repositório e as alterações:

```fish
git status
git diff
git diff --check
```

Adicionar arquivos:

```fish
git add arquivo
```

Registrar alterações:

```fish
git commit -m "descrição da alteração"
```

Enviar para o GitHub:

```fish
git push
```

Descartar alterações locais não commitadas de um arquivo:

```fish
git restore arquivo
```

O `git restore` restaura o arquivo para o último commit e descarta suas modificações locais.

---

Preservar a estrutura, a identidade visual e o funcionamento do Gold Tyrant.

