# User-level brief for Claude Code (every session, every machine)

Stowed from the `claude` package in `~/dotfiles` to `~/.claude/CLAUDE.md`. Project `CLAUDE.md` files add to this one.

## Privacy (hard rule)

- **Public material** (arXiv abstracts, published papers, public code) may go to any model.
- **Unpublished research is never read or sent to a cloud model**, Claude included: the user's research notes, drafts and unpublished papers, handwriting photos. It goes **only** to the local Ollama on `crunchy-pear` (`localhost:11434` there; from another machine through an SSH tunnel, e.g. `ssh -fN llm` on honeycrisp). Never to a cloud API, not even as a fallback. If a task would need reading it, stop and ask.
- **Exception: OmniFocus data** (tasks, projects, their notes) may be read by Claude, which the user also uses for task management (decided 2026-12-20). Unpublished research stays off-limits even inside a task note, and anything that mixes it with tasks (a weekly review over notes plus tasks) stays local.
- Never put the user's private data in requests to outside services (URLs, headers, payloads) unless they ask.
- **Enforced for the notes (2026-12-29):** the `notes-guard` hook (`~/code/math-research-nvim/scripts/notes-guard`) blocks reading `~/math/notes` and `~/math/projects` (Read, Grep, Edit, and Bash commands that could print them), except the skeleton: `nerdshit.tex`, `preamble.tex`, `symbols.tex`, `theorems.tex`, `references.tex`, `photonotes.sty`, `include.tex`, `templates/`, `scripts/`, the docs, and the public arXiv digest PDFs. For LaTeX work on a note, read `~/code/math-research-nvim/scripts/tex-shape FILE` instead: same lines, commands, environments and math delimiters, scrambled words, still compiles. Never work around the hook (copying a note elsewhere, compiling and reading the log or PDF, ...); ask the user. The hook is registered per machine in `~/.claude/settings.json` (not stowed, since Claude Code writes that file), as a `PreToolUse` entry with matcher `Bash|Read|Grep|Edit|Write|NotebookEdit` and command `g="$HOME/code/math-research-nvim/scripts/notes-guard"; [ -x "$g" ] || exit 0; exec "$g"`. Registered on crunchy-pear and honeycrisp (2026-12-29). A command that starts with `cd ~` is blocked too (home contains the notes); use absolute paths.

## Working preferences

- **Accuracy over speed.** The user would rather wait for a right answer than get a fast one that needs checking or redoing. This matters most for task management (OmniFocus, scheduling, chores): the goal is to get it out of the way reliably so they can go back to their real work. When choosing a model, settings (e.g. thinking on, a larger model) or an approach, pick the more reliable option even if it is several times slower, and don't trade correctness for latency without asking. (Stated 2026-12-21.)
- **Notifications when long work finishes** (or when the user asked to be told): send both, every time:
  1. a macOS notification from the shell on the Mac where the session runs: `osascript -e 'display notification "<msg>" with title "Claude Code"'` (shows even while the user is at the screen), and
  2. Claude's own push notification (PushNotification), which reaches the phone when Remote Control is on. The app skips it while the user is active in the session; that's expected, so don't retry.
  Keep messages one line, leading with the result. (Stated 2026-12-21.)
