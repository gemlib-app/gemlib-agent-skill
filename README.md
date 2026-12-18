# Gemlib Agent Skill (`gemlib-agent-skill`)

> Official **Agent Skill (`SKILL.md`)** and complete tool reference (`211` CLI / MCP capabilities) for **Gemlib** on **macOS and Windows**.

Give **Claude Code, Codex CLI, Antigravity, Kiro CLI, Cursor, Windsurf, Claude Desktop, and Zed** deep operational mastery of your local Gemlib resource library—searching media, fonts, 3D models, design files, Markdown notes (Obsidian round-trip), prompts, Agent Skills, `DESIGN.md` design systems, GitHub repositories, and shell commands via either Gemlib's built-in **stdio MCP server** or the **`gemlib` CLI**.

## Prerequisites

Install **Gemlib** on macOS or Windows (15-day full-featured free trial, no email required):  
https://gemlib.app/download

> Tip: Inside the Gemlib desktop app, you can also install this skill and register the MCP server in one click for Claude Code, Codex CLI, Antigravity, and Kiro CLI via **Settings ▸ AI Agents**.

## Quick Install

### One-Line Install via `skills.sh` (Claude Code, Codex, Cursor, Windsurf, Antigravity & more)

```bash
npx skills add gemlib-app/gemlib-agent-skill
```

### macOS / Linux (Manual Clone + MCP Registration)

```bash
git clone https://github.com/gemlib-app/gemlib-agent-skill.git
cd gemlib-agent-skill
./install.sh --mcp
```

Flags:
- `./install.sh --claude --mcp` — install skill + register MCP server in Claude Code only
- `./install.sh --codex --mcp` — install skill + register MCP server in Codex CLI only
- `./install.sh --uninstall --mcp` — cleanly remove symlinks and MCP registration

### Windows (PowerShell)

```powershell
git clone https://github.com/gemlib-app/gemlib-agent-skill.git
cd gemlib-agent-skill
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Mcp
```

### Universal Agent Skills (`skills.sh` / Open `SKILL.md` Standard)

The skill package lives at [`gemlib/SKILL.md`](gemlib/SKILL.md) with progressive-disclosure reference files:

- [`gemlib/SKILL.md`](gemlib/SKILL.md) — Core instructions, safety guardrails, and task map
- [`gemlib/references/workflows.md`](gemlib/references/workflows.md) — Step-by-step recipes for importing, organizing, Obsidian vaults, custom types, `DESIGN.md`, and exports
- [`gemlib/references/tools.md`](gemlib/references/tools.md) — Auto-generated reference for all **211** CLI commands & MCP tools
- [`gemlib/references/requests.md`](gemlib/references/requests.md) — Detailed JSON payload schemas
- [`gemlib/references/plugins.md`](gemlib/references/plugins.md) — Authoring, validating, and packing Gemlib v1 plugins

## Safety Guardrails Built into the Skill

- **Explicit user confirmation** before permanent deletes, library removal/relocation/merge, replacing originals, shell execution, or Docker builds.
- **Zero open network ports**: communicates exclusively via local stdio MCP or CLI subprocesses.
- **License-aware**: strictly respects AI-restricted resources and never bypasses user confirmation for paid third-party importer terms.

## Related Repositories & Links

- Website & Download: https://gemlib.app
- MCP Launcher (`npx -y gemlib-mcp`): https://github.com/gemlib-app/gemlib-mcp
- Free Commercial-Safe `.gbpack` Starter Packs: https://github.com/gemlib-app/gemlib-packs
- Community, Issues & Roadmap: https://github.com/gemlib-app/gemlib-community
- Documentation (9 languages): https://gemlib.app/docs/en/agents/skill/
