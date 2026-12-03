#!/usr/bin/env bash
# install-studio.sh -- copy the Claude Code Game Studios framework into a project.
#
# The plugin ships the framework (agents, skills, hooks, rules, docs, config
# templates) but the framework itself runs from the project: every skill and
# hook reads `.claude/...`, `project.yaml` and `CLAUDE.md` relative to the
# project root. So the plugin's job is to put those files there, once.
#
# Usage:
#   install-studio.sh [--dry-run] [--update] [TARGET_DIR]
#
#   TARGET_DIR   project to install into. Default: $CLAUDE_PROJECT_DIR, else $PWD.
#   --dry-run    list what would be copied, write nothing.
#   --update     also replace framework-owned files that already exist
#                (`.claude/`, UPGRADING.md, CHANGELOG.md), as UPGRADING.md
#                Strategy A2 does. Never replaces CLAUDE.md, project.yaml, or
#                anything under design/, docs/, production/ or src/.
#
# Without --update, an existing file is never overwritten: it is listed as kept.
# Output is observations only (copied / kept / replaced counts and paths).

set -u

DRY_RUN=0
UPDATE=0
TARGET=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --update)  UPDATE=1 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    -*) echo "install-studio: unknown option $arg" >&2; exit 2 ;;
    *)  TARGET="$arg" ;;
  esac
done

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="${TARGET:-${CLAUDE_PROJECT_DIR:-$PWD}}"

if [ ! -d "$TARGET" ]; then
  echo "install-studio: target folder not found: $TARGET" >&2
  exit 2
fi
TARGET="$(cd "$TARGET" && pwd)"

if [ "$SRC" = "$TARGET" ]; then
  echo "install-studio: the target is the plugin's own folder ($SRC). Nothing to do."
  exit 0
fi
if [ ! -f "$SRC/.claude/settings.json" ] || [ ! -f "$SRC/CLAUDE.md" ]; then
  echo "install-studio: framework files not found under $SRC (incomplete plugin copy?)" >&2
  exit 1
fi

# Framework paths, relative to the repo root. README, LICENSE, CONTRIBUTING,
# SECURITY, .github/ and studio-tests/ belong to the framework's own repo, not
# to a game project, and the plugin's own files (.claude-plugin/, plugin/) are
# never copied.
PATHS=(
  .claude
  CLAUDE.md
  project.yaml
  UPGRADING.md
  CHANGELOG.md
  .gitattributes
  .worktreeinclude
  design
  docs
  production
  src
)

# Paths updated by --update (framework-owned, safe to replace).
is_framework_owned() {
  case "$1" in
    .claude/*|UPGRADING.md|CHANGELOG.md) return 0 ;;
    *) return 1 ;;
  esac
}

# Returns 1 (skip) for per-developer or runtime files that may exist in a local
# plugin copy but are not release material.
is_included() {
  case "$1" in
    .claude/settings.local.json|.claude/agent-memory/*|.claude/worktrees/*) return 1 ;;
    */.DS_Store|*/__pycache__/*) return 1 ;;
    production/session-state/*) [ "$1" = "production/session-state/.gitkeep" ] && return 0 || return 1 ;;
    production/session-logs/*) return 1 ;;
  esac
  return 0
}

copied=0; kept=0; replaced=0
kept_list=()

copy_file() {
  local rel="$1" src="$SRC/$1" dst="$TARGET/$1"
  if [ -e "$dst" ]; then
    if [ "$UPDATE" -eq 1 ] && is_framework_owned "$rel"; then
      if cmp -s "$src" "$dst"; then return; fi
      replaced=$((replaced + 1))
      [ "$DRY_RUN" -eq 1 ] && { echo "would replace  $rel"; return; }
      cp -p "$src" "$dst" && echo "replaced  $rel"
    else
      cmp -s "$src" "$dst" || { kept=$((kept + 1)); kept_list+=("$rel"); }
    fi
    return
  fi
  copied=$((copied + 1))
  [ "$DRY_RUN" -eq 1 ] && return
  mkdir -p "$(dirname "$dst")" && cp -p "$src" "$dst"
}

for p in "${PATHS[@]}"; do
  [ -e "$SRC/$p" ] || continue
  if [ -d "$SRC/$p" ]; then
    while IFS= read -r -d '' f; do
      rel="${f#"$SRC"/}"
      is_included "$rel" || continue
      copy_file "$rel"
    done < <(find "$SRC/$p" -type f -print0)
  else
    copy_file "$p"
  fi
done

# .gitignore: copy when absent; when present, append the framework's block once.
GI_MARK="# === Claude Code Game Studios ==="
if [ ! -e "$TARGET/.gitignore" ]; then
  copied=$((copied + 1))
  [ "$DRY_RUN" -eq 0 ] && cp -p "$SRC/.gitignore" "$TARGET/.gitignore"
elif ! grep -qF "$GI_MARK" "$TARGET/.gitignore"; then
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would append the framework block to .gitignore"
  else
    { printf '\n%s\n' "$GI_MARK"; cat "$SRC/.gitignore"; } >> "$TARGET/.gitignore"
    echo "appended the framework block to .gitignore"
  fi
fi

# Hook and helper scripts must stay executable on a copy that lost the bit.
if [ "$DRY_RUN" -eq 0 ]; then
  find "$TARGET/.claude/hooks" "$TARGET/.claude/scripts" "$TARGET/.claude/statusline.sh" \
    -name '*.sh' -type f -exec chmod +x {} + 2>/dev/null || true
fi

VERSION="$(sed -n 's/^  version: *//p' "$SRC/project.yaml" | head -1)"
mode="install"; [ "$DRY_RUN" -eq 1 ] && mode="dry run"
echo
echo "Claude Code Game Studios ${VERSION:-} -- $mode into $TARGET"
if [ "$DRY_RUN" -eq 1 ]; then
  echo "  would copy:    $copied file(s)"
  [ "$UPDATE" -eq 1 ] && echo "  would replace: $replaced file(s)"
else
  echo "  copied:   $copied file(s)"
  [ "$UPDATE" -eq 1 ] && echo "  replaced: $replaced file(s)"
fi
echo "  kept (already present and different): $kept file(s)"
if [ "$kept" -gt 0 ]; then
  for k in "${kept_list[@]:0:40}"; do echo "    $k"; done
  [ "$kept" -gt 40 ] && echo "    ... and $((kept - 40)) more"
fi
exit 0
