// Marca o estado do agente na janela do tmux (opção @agent_state), igual aos
// hooks do Claude Code em ~/.claude-work/hooks/tmux-state.sh:
//   working = rodando | waiting = pedindo permissão/resposta | done = terminou
import { execFile, execFileSync } from "node:child_process"

const pane = process.env.TMUX_PANE

function tmux(args) {
  return new Promise((resolve) =>
    execFile("tmux", args, (err, stdout) => resolve(err ? "" : stdout.trim())),
  )
}

async function setState(state) {
  if (!pane) return
  const win = await tmux(["display", "-p", "-t", pane, "#{window_id}"])
  if (!win) return
  if (state === "done") {
    // se você já está olhando para essa janela, não precisa avisar
    const seen = await tmux(["display", "-p", "-t", pane, "#{&&:#{window_active},#{session_attached}}"])
    if (seen === "1") state = "clear"
  }
  if (state === "clear") await tmux(["set", "-wu", "-t", win, "@agent_state"])
  else await tmux(["set", "-w", "-t", win, "@agent_state", state])
}

export const TmuxState = async () => {
  if (!pane) return {}
  const busy = new Set() // sessões (incluindo subagentes) rodando agora
  const asking = new Set() // permissões/perguntas sem resposta
  let last = "clear"

  const refresh = () => {
    const next = asking.size ? "waiting" : busy.size ? "working" : last === "clear" ? "clear" : "done"
    if (next === last) return
    last = next
    setState(next)
  }

  process.on("exit", () => {
    // síncrono: o processo está saindo
    try {
      execFileSync("tmux", ["set", "-wu", "-t", pane, "@agent_state"])
    } catch {}
  })

  return {
    event: async ({ event }) => {
      const p = event.properties ?? {}
      switch (event.type) {
        case "session.status":
          if (p.status?.type === "idle") busy.delete(p.sessionID)
          else busy.add(p.sessionID)
          break
        case "session.idle":
        case "session.error":
        case "session.deleted":
          busy.delete(p.sessionID)
          break
        case "permission.asked":
        case "permission.updated":
        case "question.asked":
          asking.add(p.id)
          break
        case "permission.replied":
        case "question.replied":
        case "question.rejected":
          asking.delete(p.requestID ?? p.permissionID)
          break
        default:
          return
      }
      refresh()
    },
  }
}
