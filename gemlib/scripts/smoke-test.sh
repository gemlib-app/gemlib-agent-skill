#!/usr/bin/env bash
# End-to-end check of the Gemlib CLI/MCP the skill drives, on a throwaway
# Library with a throwaway registry — the user's own Libraries are never
# touched. Prints one PASS/FAIL line per step and exits non-zero on a failure.
#
#   scripts/smoke-test.sh            offline steps only
#   scripts/smoke-test.sh --network  also GitHub, Skill and page-rendering steps
#   scripts/smoke-test.sh --keep     leave the work directory for inspection
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
gemlib="$here/gemlib"
network=0
keep=0
for argument in "$@"; do
  case "$argument" in
    --network) network=1 ;;
    --keep) keep=1 ;;
    *) echo "unknown argument: $argument (use --network, --keep)" >&2; exit 2 ;;
  esac
done

work="$(mktemp -d "${TMPDIR:-/tmp}/gemlib-skill-smoke.XXXXXX")"
# Under Git Bash on Windows the core is a Windows program: hand it C:/… paths,
# which bash reads too.
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) work="$(cygpath -m "$work")" ;; esac
export GEMLIB_USER_DATA_DIR="$work/userdata"
mkdir -p "$GEMLIB_USER_DATA_DIR"
cleanup() { if [ "$keep" = 1 ]; then echo "work directory kept: $work"; else rm -rf "$work"; fi; }
trap cleanup EXIT

passed=0
failed=0
last="$work/last.json"

# step <title> <expected substring> <command…>: runs the command, keeps its
# JSON in $last, passes when the output holds the substring.
step() {
  local title="$1" expected="$2"
  shift 2
  if "$@" >"$last" 2>"$work/stderr.txt" && grep -q -- "$expected" "$last"; then
    printf 'PASS  %s\n' "$title"
    passed=$((passed + 1))
  else
    printf 'FAIL  %s\n      %s\n' "$title" "$(head -c 400 "$last") $(head -c 200 "$work/stderr.txt")"
    failed=$((failed + 1))
  fi
}

# field <key.path>: reads a value from the last answer (macOS plutil reads
# JSON; elsewhere node, which Claude Code and Codex come with).
field() {
  if command -v plutil >/dev/null; then plutil -extract "$1" raw -o - "$last" 2>/dev/null; return; fi
  node -e 'let v = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); for (const k of process.argv[2].split(".")) v = v?.[k]; process.stdout.write(String(v ?? ""))' "$last" "$1"
}

with_input() { local file="$work/request.json"; printf '%s' "$1" >"$file"; shift; "$@" --input "$file"; }

echo "binary: $("$gemlib" --which | sed -e 's/.*"binary":"\([^"]*\)".*/\1/')"
echo "work:   $work"
echo

step "health" '"ok":true' "$gemlib" health
step "capabilities" 'domainActions' "$gemlib" capabilities

step "library-create (throwaway Library)" '"ok":true' "$gemlib" library-create --name Smoke --parent "$work"
library="$work/Smoke.gblibrary"
step "library-list shows it active" 'Smoke' "$gemlib" library-list

printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJElEQVR4nGN4VqFBU8QwasGoBaMWjFowasGoBaMWjFowNCwAAFL9kj2UUYnHAAAAAElFTkSuQmCC' | base64 -D >"$work/orange.png" 2>/dev/null || printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJElEQVR4nGN4VqFBU8QwasGoBaMWjFowasGoBaMWjFowNCwAAFL9kj2UUYnHAAAAAElFTkSuQmCC' | base64 -d >"$work/orange.png"
printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJElEQVR4nGPQqHhGU8QwasGoBaMWjFowasGoBaMWjFowNCwAAN6ykj0VRVcbAAAAAElFTkSuQmCC' | base64 -D >"$work/blue.png" 2>/dev/null || printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJElEQVR4nGPQqHhGU8QwasGoBaMWjFowasGoBaMWjFowNCwAAN6ykj0VRVcbAAAAAElFTkSuQmCC' | base64 -d >"$work/blue.png"

step "ingest an image" '"resources"' with_input "{\"kind\":\"image\",\"sourcePath\":\"$work/orange.png\",\"name\":\"Smoke Orange\",\"tags\":[\"smoke\"]}" "$gemlib" ingest --library "$library"
image="$(field resources.0.id)"
step "ingest a prompt" '"resource"' with_input '{"kind":"prompt","name":"Smoke Prompt","content":"Describe a sunset in three words."}' "$gemlib" ingest --library "$library"
prompt="$(field resource.id)"

step "search finds the prompt" 'Smoke Prompt' "$gemlib" search --library "$library" --query Smoke
step "get the image" "$image" "$gemlib" get --library "$library" --id "$image"
step "query structure (types)" 'type-image' "$gemlib" query --library "$library" --op structure --params '{"mode":"types"}'
step "list-tree types" 'type-prompt' "$gemlib" list-tree --library "$library" --mode types

step "domain create-node (category under Photos)" '"ok":true' with_input '{"action":"create-node","mode":"types","parentId":"type-image","name":"Smoke Shelf"}' "$gemlib" domain --library "$library"
shelf="$(field createdNodeId)"
step "domain add-resources (file the image there)" '"ok":true' with_input "{\"action\":\"add-resources\",\"mode\":\"types\",\"nodeId\":\"$shelf\",\"resourceIds\":[\"$image\"]}" "$gemlib" domain --library "$library"

step "metadata-batch (tag, rating, colour)" '"ok":true' with_input "{\"items\":[{\"id\":\"$image\",\"tagsAction\":\"add\",\"tags\":[\"agent\"],\"rating\":4,\"color\":\"orange\"}]}" "$gemlib" metadata-batch --library "$library"
step "update (description)" '"ok":true' with_input "{\"id\":\"$prompt\",\"description\":\"Written by the smoke test\"}" "$gemlib" update --library "$library"
step "resource-lifecycle rename" '"ok":true' with_input "{\"action\":\"rename\",\"id\":\"$image\",\"name\":\"Smoke Orange Renamed\"}" "$gemlib" resource-lifecycle --library "$library"

step "note-create" '"ok":true' with_input '{"name":"Smoke Note","content":"# Hello\n\nLinks to [[Smoke Note 2]]."}' "$gemlib" note-create --library "$library"

step "image-edit-save (a new version)" '"completed"' "$gemlib" image-edit-save --library "$library" --id "$image" --source "$work/blue.png"
step "image-edit-list" 'edit_' "$gemlib" image-edit-list --library "$library" --id "$image"

step "ingest a shell script" '"resource"' with_input '{"kind":"shell","name":"smoke","content":"#!/bin/sh\necho smoke-ok \"$1\"\n"}' "$gemlib" ingest --library "$library"
shell="$(field resource.id)"
step "shell-make-executable" '"completed"' "$gemlib" shell-make-executable --library "$library" --id "$shell"
step "shell-run (captured)" 'smoke-ok' "$gemlib" shell-run --library "$library" --id "$shell" -- world

mkdir -p "$work/export"
step "export-batch originals" '"ok":true' with_input "{\"ids\":[\"$image\",\"$prompt\"],\"destinationPath\":\"$work/export\",\"mode\":\"originals\"}" "$gemlib" export-batch --library "$library"
step "resource-lifecycle move-to-trash" '"ok":true' with_input "{\"action\":\"move-to-trash\",\"id\":\"$prompt\"}" "$gemlib" resource-lifecycle --library "$library"
step "resource-lifecycle restore" '"ok":true' with_input "{\"action\":\"restore\",\"id\":\"$prompt\"}" "$gemlib" resource-lifecycle --library "$library"
step "library-verify" '"valid":true' "$gemlib" library-verify --path "$library"
step "icon-library-list" 'lucide' "$gemlib" icon-library-list
step "agent-cli-list" 'claude' "$gemlib" agent-cli-list

# The MCP server: the tool list and one call, over stdio.
mcp_in="$work/mcp-in.jsonl"
{
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"1"}}}'
  printf '%s\n' '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'
  printf '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"gemlib_search","arguments":{"library":"%s","query":"Smoke"}}}\n' "$library"
} >"$mcp_in"
step "MCP tools/list" 'gemlib_deploy_build' "$gemlib" mcp <"$mcp_in"
step "MCP tools/call gemlib_search" 'Smoke Prompt' "$gemlib" mcp <"$mcp_in"

if [ "$network" = 1 ]; then
  step "skill-inspect (GitHub)" '"name":"pdf"' "$gemlib" skill-inspect --url https://github.com/anthropics/skills/tree/main/skills/pdf
  step "github-import (repository with its code)" '"completed"' with_input '{"url":"https://github.com/sindresorhus/is-plain-obj","downloadCode":true}' "$gemlib" github-import --library "$library"
  step "page-capture (rendered page)" '"ok":true' "$gemlib" page-capture --url https://example.com --output "$work/example.png"
  step "design-md-measure (rendered page, filed with its card)" '"card":true' "$gemlib" design-md-measure --url https://example.com --library "$library"
fi

echo
echo "passed: $passed  failed: $failed"
[ "$failed" = 0 ]
