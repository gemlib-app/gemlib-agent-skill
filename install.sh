#!/usr/bin/env bash
# Installs the Gemlib agent skill for Claude Code and Codex.
#
#   ./install.sh                 link the skill into ~/.claude/skills and ~/.codex/skills
#   ./install.sh --claude        Claude Code only      ./install.sh --codex   Codex only
#   ./install.sh --mcp           also register the `gemlib` MCP server (user scope) in each
#   ./install.sh --uninstall     remove the links (and, with --mcp, the MCP servers)
#
# The skill is linked, not copied: it follows this repository, including the
# command reference regenerated from the code. Nothing outside the two skill
# folders (and, with --mcp, each tool's MCP configuration) is changed.
set -euo pipefail

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    # Windows has its own installer: junctions instead of symlinks, and the
    # MCP server registered as gemlib.exe rather than this bash wrapper.
    echo "On Windows run install.ps1 instead:" >&2
    echo "  powershell -ExecutionPolicy Bypass -File \"$(cygpath -w "$(dirname "${BASH_SOURCE[0]}")")\\install.ps1\" [-Claude] [-Codex] [-Mcp] [-Uninstall]" >&2
    exit 2 ;;
esac

source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/gemlib" && pwd)"
wrapper="$source_dir/scripts/gemlib"
claude=0; codex=0; mcp=0; uninstall=0
for argument in "$@"; do
  case "$argument" in
    --claude) claude=1 ;;
    --codex) codex=1 ;;
    --mcp) mcp=1 ;;
    --uninstall) uninstall=1 ;;
    -h|--help) sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $argument (see --help)" >&2; exit 2 ;;
  esac
done
if [ "$claude" = 0 ] && [ "$codex" = 0 ]; then claude=1; codex=1; fi

link_skill() {
  local skills_dir="$1" target="$1/gemlib"
  mkdir -p "$skills_dir"
  if [ -L "$target" ]; then
    rm "$target"
  elif [ -e "$target" ]; then
    local backup="$target.backup-$(date +%Y%m%d%H%M%S)"
    mv "$target" "$backup"
    echo "  an existing $target was moved to $backup"
  fi
  ln -s "$source_dir" "$target"
  echo "  linked $target -> $source_dir"
}

unlink_skill() {
  local target="$1/gemlib"
  if [ -L "$target" ]; then rm "$target"; echo "  removed $target"; fi
}

if [ "$claude" = 1 ]; then
  echo "Claude Code"
  if [ "$uninstall" = 1 ]; then
    unlink_skill "$HOME/.claude/skills"
    if [ "$mcp" = 1 ] && command -v claude >/dev/null; then claude mcp remove --scope user gemlib >/dev/null 2>&1 && echo "  removed MCP server gemlib" || true; fi
  else
    link_skill "$HOME/.claude/skills"
    if [ "$mcp" = 1 ]; then
      if command -v claude >/dev/null; then
        claude mcp remove --scope user gemlib >/dev/null 2>&1 || true
        claude mcp add --scope user gemlib -- "$wrapper" mcp >/dev/null && echo "  registered MCP server gemlib ($wrapper mcp)"
      else
        echo "  claude not found on PATH: MCP server not registered"
      fi
    fi
  fi
fi

if [ "$codex" = 1 ]; then
  echo "Codex"
  codex_home="${CODEX_HOME:-$HOME/.codex}"
  if [ "$uninstall" = 1 ]; then
    unlink_skill "$codex_home/skills"
    if [ "$mcp" = 1 ] && command -v codex >/dev/null; then codex mcp remove gemlib >/dev/null 2>&1 && echo "  removed MCP server gemlib" || true; fi
  else
    link_skill "$codex_home/skills"
    if [ "$mcp" = 1 ]; then
      if command -v codex >/dev/null; then
        codex mcp remove gemlib >/dev/null 2>&1 || true
        codex mcp add gemlib -- "$wrapper" mcp >/dev/null && echo "  registered MCP server gemlib ($wrapper mcp)"
      else
        echo "  codex not found on PATH: MCP server not registered"
      fi
    fi
  fi
fi

if [ "$uninstall" = 0 ]; then
  echo
  echo "Binary: $("$wrapper" --which)"
  echo "Restart Claude Code / Codex so they load the skill. Check with: $source_dir/scripts/smoke-test.sh"
fi
