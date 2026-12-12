# dotfiles

### installation:
this repository uses stow to manage dotfiles
`sudo pacman -S stow`

```
cd dotfiles
./install.sh
```

### tmux: estado dos agentes nas abas

As abas do tmux mostram o que cada agente (Claude Code, opencode, matryoshka) está fazendo:

| aba | significado |
|---|---|
| `+` amarelo | trabalhando |
| fundo vermelho | esperando você (permissão / pergunta) |
| fundo azul | terminou e você ainda não viu (some ao entrar na aba) |

Abas com agente mostram o nome do diretório; todas têm largura fixa (nome cortado com `~`).

Cada agente grava a opção de janela `@agent_state` (`working` / `waiting` / `done`), e o `tmux/.tmux.conf` desenha a aba a partir dela:

- **opencode**: plugin `opencode/.config/opencode/plugins/tmux-state.js` (carregado sozinho).
- **matryoshka**: embutido no próprio programa (`src/tmux.rs`).
- **Claude Code**: script `claude/.claude-work/hooks/tmux-state.sh`, usado pelas duas contas: `~/.claude-work` (`wclaude`) e `~/.claude` (`claude`; `claude/.claude/hooks/tmux-state.sh` é um link para o mesmo arquivo). Os hooks já estão nos `settings.json` versionados das duas contas (`Stop` e `StopFailure` marcam `done`; o `StopFailure` cobre a resposta que termina por erro da API).

## Claude Code: duas contas

`claude` usa a conta pessoal (`~/.claude`) e `wclaude` a da empresa (`~/.claude-work`, via `CLAUDE_CONFIG_DIR`). O pacote `claude/` guarda:

- `.claude/settings.json` e `.claude-work/settings.json`: modelo, esforço, tema, tela cheia (`"tui": "fullscreen"`), hooks e barra de status. O Claude Code reescreve esses arquivos quando você muda algo pelo `/config`. Se um deles deixar de ser link (`ls -l ~/.claude/settings.json`), copie a versão nova para o repo (`cp ~/.claude/settings.json claude/.claude/`), apague o arquivo da home e rode `stow --target="$HOME" claude`. O `./install.sh` não serve para isso: ele termina com `git restore` e descartaria a versão nova.
- `.claude/statusline-command.sh`: barra de status (`[me]` verde / `[work]` laranja, contexto e uso da sessão).
- `.claude/scripts/`: `claude-transfer.sh` (aliases `claude-to-work` e `wclaude-to-claude`: leva uma sessão para uma sessão nova na outra conta), `tmux-claude-save.sh` e `tmux-claude-restore.sh` (hooks do tmux-resurrect: cada pane volta na mesma sessão e conta) e `claude-to-matryoshka.sh`.
- `.claude/skills/codex-imagens`: skill própria (a conta work usa por link: `ln -s ~/.claude/skills/codex-imagens ~/.claude-work/skills/`).

Os aliases ficam em `bash/.bash_aliases`. Em máquina nova, depois do `./install.sh`: `/login` nas duas contas (`claude` e `wclaude`), clonar o TPM (`git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm`) e, no tmux, `prefix + I` para instalar os plugins.
