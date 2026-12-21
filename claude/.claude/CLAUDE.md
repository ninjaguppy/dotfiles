# User-level brief for Claude Code (every session, every machine)

Stowed from the `claude` package in `~/dotfiles` to `~/.claude/CLAUDE.md`. Project `CLAUDE.md` files add to this one.

## Privacy (hard rule)

- **Public material** (arXiv abstracts, published papers, public code) may go to any model.
- **Unpublished research is never read or sent to a cloud model**, Claude included: the user's research notes, drafts and unpublished papers, handwriting photos. It goes **only** to the local Ollama on `crunchy-pear` (`localhost:11434` there; from another machine through an SSH tunnel, e.g. `ssh -fN llm` on honeycrisp). Never to a cloud API, not even as a fallback. If a task would need reading it, stop and ask.
- **Exception: OmniFocus data** (tasks, projects, their notes) may be read by Claude, which the user also uses for task management (decided 2026-12-20). Unpublished research stays off-limits even inside a task note, and anything that mixes it with tasks (a weekly review over notes plus tasks) stays local.
- Never put the user's private data in requests to outside services (URLs, headers, payloads) unless they ask.
