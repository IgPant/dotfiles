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
- **Claude Code**: script `claude/.claude-work/hooks/tmux-state.sh` (o `CLAUDE_CONFIG_DIR` aponta para `~/.claude-work`). O `settings.json` não fica no repo (tem configurações pessoais), então adicione os hooks à mão:

```json
"hooks": {
  "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "bash ~/.claude-work/hooks/tmux-state.sh working" }] }],
  "PostToolUse":      [{ "hooks": [{ "type": "command", "command": "bash ~/.claude-work/hooks/tmux-state.sh working" }] }],
  "Stop":             [{ "hooks": [{ "type": "command", "command": "bash ~/.claude-work/hooks/tmux-state.sh done" }] }],
  "Notification":     [{ "matcher": "permission_prompt|elicitation_dialog",
                         "hooks": [{ "type": "command", "command": "bash ~/.claude-work/hooks/tmux-state.sh waiting" }] }],
  "SessionEnd":       [{ "hooks": [{ "type": "command", "command": "bash ~/.claude-work/hooks/tmux-state.sh clear" }] }]
}
```
