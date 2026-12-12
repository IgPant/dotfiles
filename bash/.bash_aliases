#Aliases
alias py='python3'
alias clip='xclip -selection clipboard'
alias activate='source .venv/bin/activate'
alias gs='git status'
alias ga='git add'
gc() { git commit -m "$*"; }
alias gp='git push'
alias ta='tmux attach || tmux new'
alias tks='tmux kill-session'
alias nv='nvim .'
alias vim='nvim'
alias espv='. /home/igorantunes/repo/esp-idf/export.sh'
alias espv2='. /home/igorantunes/repo/esp-idf-v4.3-beta1/export.sh'
alias rosv='. /opt/ros/jazzy/setup.bash'
alias lock='loginctl lock-session'
alias xlock='systemd-inhibit --what=handle-lid-switch:sleep:idle \
  --mode=block \
  --why="Keep laptop awake for OpenClaw" \
  bash -c "loginctl lock-session; exec sleep infinity"'

alias gr='grip -b'
grpdf() { grip -b "$1" --export /tmp/output.html && google-chrome-stable --headless --no-sandbox --print-to-pdf="${1%.md}.pdf" /tmp/output.html; }

# Claude Code: duas contas (pessoal = claude, empresa = wclaude)
alias wclaude='CLAUDE_CONFIG_DIR=$HOME/.claude-work claude'
alias claude-to-work='bash $HOME/.claude/scripts/claude-transfer.sh to-work'
alias wclaude-to-claude='bash $HOME/.claude/scripts/claude-transfer.sh to-me'
alias claude-to-matryoshka='bash $HOME/.claude/scripts/claude-to-matryoshka.sh'
alias wclaude-to-matryoshka='CLAUDE_CONFIG_DIR=$HOME/.claude-work bash $HOME/.claude/scripts/claude-to-matryoshka.sh'
