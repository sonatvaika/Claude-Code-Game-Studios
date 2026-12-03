---
name: install
description: "Sets up Claude Code Game Studios in the current project: copies the agents, skills, hooks, rules, CLAUDE.md and project.yaml into it, never overwriting the user's files. Use when the user installed the game-studios plugin and wants the studio in this project, or asks to update the studio's framework files."
argument-hint: "[--update] [--dry-run]"
user-invocable: true
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/plugin/scripts/install-studio.sh*), Bash(git status*), Read
---

# Install Claude Code Game Studios into this project

The studio runs from the project, not from the plugin: every skill and hook
reads `.claude/…`, `project.yaml` and `CLAUDE.md` at the project root. This
skill copies those files in. It is the only thing the plugin does.

## Steps

1. **Preview.** Run the installer in dry-run mode, passing through `--update`
   if the user gave it:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/plugin/scripts/install-studio.sh" --dry-run $ARGUMENTS
   ```

   Show the user the summary it prints: how many files it would copy, and the
   files it would keep because they already exist with different content (most
   often `CLAUDE.md`, `.gitignore` or `project.yaml`).

2. **Ask once.** "May I copy these files into this project?" Without
   `--update`, nothing that already exists is overwritten, so say that. With
   `--update`, list the `.claude/` files it would replace and point to
   `UPGRADING.md` for keeping local edits. Wait for a yes. A skipped or
   dismissed question is not a yes.

3. **Install.** On a yes, run it for real:

   ```bash
   bash "${CLAUDE_PLUGIN_ROOT}/plugin/scripts/install-studio.sh" $ARGUMENTS
   ```

4. **Report and hand over.** Give the counts it printed, then tell the user:
   - **Start a new session** (or restart Claude Code) in the project root.
     The hooks, permission rules, agents and skills in `.claude/` load only at
     session start.
   - **Commit the new files** (`.claude/`, `CLAUDE.md`, `project.yaml`,
     `design/`, `docs/`, `production/`, `src/`, `.gitignore`) when they are
     happy with them. On Claude Code on the web, a cloud session starts from a
     fresh clone, so only committed files are there next time. Do not commit
     for them unless they ask.
   - If an existing `CLAUDE.md` was kept, the studio's own `CLAUDE.md` was not
     installed. Offer to merge its sections into theirs; the studio's rules
     (collaboration protocol, coordination rules, coding standards) live there.
   - Then: type `/start`, or `/prototype` with a game idea.

## Notes

- Never run the installer against the plugin's own folder; it refuses anyway.
- The script prints observations only. Do not reinterpret a "kept" file as an
  error: it is the user's file and was left alone on purpose.
