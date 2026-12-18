---
name: gemlib
description: Drive the Gemlib desktop resource library (macOS & Windows) through its own CLI or MCP server — search and query resources; import files, folders, URLs, prompts, skills, notes and site items (GitHub repositories, React Bits, motion.dev, motion-anything, icon libraries); organize categories, tags, collections, favorites and smart folders; edit metadata, versions and images; thumbnails and covers; Obsidian vaults; design-md website measurement; shell scripts; Docker deployment of repositories; library create/backup/merge. Use whenever the user mentions Gemlib, a .gblibrary, or asks to find, import, organize, tag, export or deploy resources in Gemlib (中文：Gemlib、资源库、导入素材、分类、标签、笔记、封面、部署).
---

# Gemlib

Gemlib is a macOS and Windows desktop app that keeps digital resources (photos, videos, audio, fonts, 3D, templates, code, prompts, skills, notes, web links, motion, design-md, shell scripts…) in **Libraries** (`<name>.gblibrary` folders). Everything the desktop does goes through one core binary, which also serves agents: every capability is a CLI command and the same capability as an MCP tool. Both answer the same JSON.

## 1. Pick the door

- **MCP tools available** (`gemlib_search`, `gemlib_ingest`, … — in Claude Code they appear as `mcp__gemlib__gemlib_search`): call them. Arguments are JSON; `library` is the Library root path.
- **Otherwise the CLI**: run `scripts/gemlib` from this skill's directory (use its absolute path), e.g. `"<skill-dir>/scripts/gemlib" search --library "<root>" --query sunset`. The wrapper finds the binary (newest build in the Gemlib repository, else `/Applications/Gemlib.app`, else `$GEMLIB_BIN`), points it at the desktop's data directory, and turns on compact answers. `scripts/gemlib --which` shows what it found.

The two are equivalent; never mix in other ways of touching a Library (no `sqlite3`, no editing files inside `.gblibrary`).

## 2. Start every task the same way

1. `gemlib library-list` → the registry; use the **active** Library's `location` as `--library` unless the user names another. No Library yet → ask, then `library-create --name N --parent DIR`.
2. Find ids, never guess them: `search --query`, `query --op …` (what the desktop grid shows), `list-tree --mode types|collections|tags|favorites|directory`, `get --id`.
3. Act, then read back (`get`, `query`) to confirm.

## 3. How calls work

- **Answers**: one JSON object on stdout. Failure: exit status 1 and `{"ok":false,"error":{"code","message","retryable"}}` — read the message, fix the request, retry only when `retryable`.
- **Requests**: commands with `--input` read a JSON file (`--input req.json`) or stdin (`--input -`). That JSON is exactly the MCP tool's arguments without `library`. Field docs: [references/requests.md](references/requests.md).
- **New ids** are in the answer: `resource.id` (prompt, skill), `resources[].id` (file ingest), `fileResource.id` (note-create), `createdNodeId` (domain create actions), `job.id` then `result.resourcesByKind` (background jobs).
- **Compact output**: answers omit the whole organization manifest (`manifestOmitted`); read the tree with `list-tree`, `query --op structure` or `domain-export` when you need it.
- **Long work**: big folders and URL batches go through `job-start` (same request as `ingest`) then `job-status --id`. Importers accept `--progress` (NDJSON progress lines, then the result as the last line).
- **Keys** (React Bits Pro, motion.dev Plus) are never arguments; GitHub needs none — Gemlib reads repositories with the user's own `git`. The core reads the environment, then the macOS Keychain (on Windows, Credential Manager entry `Gemlib/<keyName>`). A `no-license-key` answer names `keyName`: tell the user to add it in Gemlib's Settings ▸ API Keys (or on macOS `security add-generic-password -s <keyName> -a default -w`).
- **Paid platforms** (React Bits, Motion+) take only a key the platform itself has accepted. `key-not-verified` (or `key-rejected`, when the platform refused it during the import) means the user verifies it in Settings ▸ API Keys or runs `gemlib api-key verify --service reactbits|motion` themselves; there is no MCP tool for it. The first import from each platform answers `terms-required` with a `notice` and a `licenseUrl`: show both to the user and ask them to run that import once from Gemlib's own menu, where they agree to the notice themselves. You cannot agree for them: no tool argument or flag does it (`acceptTerms` / `--accept-terms` is refused). Registry requests run at one a second, so a whole-catalogue import takes a while.

## 4. Ground rules

- **Confirm with the user first**: permanent deletes (`resource-lifecycle permanent-delete`, `trash-empty`), `organization-clear`, `resource-clear`, `library-remove` / `library-relocate` / `library-merge`, replacing an original (`image-edit-apply`, `replace-original`), running a shell resource, and Docker builds (they run the AI engine chosen in Settings ▸ AI Engine, and docker).
- Prefer the Trash (`move-to-trash`) to deleting; it can be restored.
- A folder is imported as one `job-start` with the folder as `sourcePath` (it becomes a tree in Directory mode). If the answer is `duplicate_source`, the folder is already in the Library (or its resources are in the Trash): report it and let the user choose — never re-import it as a list of files.
- The desktop may be open — that is fine. Its grid, counts and category tree refresh by themselves a few seconds after a CLI write. Covers that need a browser screenshot (React Bits, motion recipes) are left as "pending" and taken by the desktop the next time it opens the Library (`cover-pending-list` shows them).
- One Library per call; paths are absolute.
- Never approve an adapter for the user (the core refuses it anyway) and never run anything a resource holds: imported scripts are data.
- Report what you did with the ids and names, and anything the answer flagged (`issues`, `warning`, `skipped`, `failed`).
- A resource whose licence does not allow AI use (Unsplash+ License) reaches you only as a stub `{id, kind, license, aiRestricted: true, reason}`: no file, path, name, tags or description. Do not try to get round it (reading its files from disk, exporting it to read it); tell the user why it was left out.

## 5. Task map

| The user wants to… | Use (CLI command = MCP tool `gemlib_<command with _>`) |
|---|---|
| Find / browse | `search`, `query --op page\|facets\|cards\|structure\|assets\|relations`, `list-tree`, `get`, `read-text` |
| Import a file, folder, URL, bookmark | `ingest` (small), `job-start` + `job-status` (large); sorting an import into per-type categories: workflows §2 |
| Add a prompt / skill / note | `ingest` kind `prompt`; `skill-inspect` + `skill-create`; `note-create`, `note-obsidian-add` |
| Import from a site or source | `envato-import`, `adobe-stock-import`, `github-import`, `reactbits-import`, `motion-dev-import`, `motion-anything-import`, `icon-library-list` + `icon-library-import`, `prompt-pack-import`, `design-md-import`, `subtype-import`, `bookmarks-stage`, `streams-stage` |
| Categories, collections, favorites, smart folders, tag groups | `domain` (actions: create-node, rename-node, move-node, delete-node, add-resources, remove-resources, set-resource-tags, merge-tag, favorite-add, smart-folder-create, tag-group-create, …) |
| Tags, rating, colour, description | `metadata-batch` (up to 256 at once), `update` |
| Rename, duplicate, trash, restore, move | `resource-lifecycle`, `resource-lifecycle-batch`, `folder-lifecycle` (Directory folders) |
| Notes and Obsidian | `note-get`, `note-read`, `note-save`, `note-links`, `note-backlinks`, `note-rename`, `note-move`, `note-vault-inspect`, `note-vault-import`, `note-vault-export` |
| Versions | prompts: `list-versions`, `read-version`, `diff-version`, `restore-version`; images: `image-edit-list`, `image-edit-save`, `image-edit-apply`, `image-edit-restore` |
| Covers and thumbnails | `thumbnail-custom` (set from a file), `thumbnail-restore`, `thumbnail-generate`, `thumbnail-rebuild`, `cover-pending-list` |
| Measure a website into DESIGN.md / capture a page | `design-md-measure --url U [--library L]`, `page-capture` (the Gemlib desktop program, which draws pages with the system's own web engine; else the user's Chrome; on Windows Edge) |
| Shell scripts | `shell-status`, `shell-script`, `shell-make-executable`, `shell-run` |
| Motion customize | `motion-customize-read`, `motion-customize-discover` |
| Deploy a GitHub repository with Docker | `deploy-status`, `deploy-build`, `deploy-start`, `deploy-stop`, `deploy-config`, `deploy-list` |
| Libraries | `library-list`, `library-create`, `library-register`, `library-select`, `library-rename`, `library-verify`, `library-repair`, `library-backup`, `library-relocate`, `library-merge` |
| Export / packages | `export-batch` (originals, package, csv), `gbpack-export`, `gbpack-import` |
| Source folders kept in sync | `source-register`, `source-list`, `source-resync`, `source-update`, `source-remove` |
| Menu / detail-page configuration of types | `type-list`, `type-get`, `type-add`, `type-remove` |
| Custom resource types (versioned definitions: matching, bundles, covers, export) | `resource-type-list`, `-get`, `-validate`, `-create`, `-update`, `-delete`, `-test-match`, `-export-definition`, `-import-definition`, `-install`, `-reclassify`, `-migrate`; `ingest` with `resourceTypeId`; `export-batch` mode `convert` — workflows §13 |
| Registered adapters | `adapter-list`, `adapter-install`, `adapter-revoke`, `adapter-remove` (approval is the user's, in Settings ▸ Adapters) |
| Write a plugin for the user (a menu command, cover, viewer, facts) | `plugin-new`, `plugin-validate`, `plugin-pack`; loading, confirming and letting agents run one are the user's, in Settings ▸ Plugins — [references/plugins.md](references/plugins.md) |

Step-by-step recipes with exact requests: [references/workflows.md](references/workflows.md). Every tool with its arguments and CLI flags (generated from the code): [references/tools.md](references/tools.md).

## 6. Limits to know

- Screenshot covers are the desktop's job (see §4); everything else works with the desktop closed.
- `design-md-measure` / `page-capture` need the Gemlib desktop program (found next to the binary; it draws the page in the system's own web engine, WKWebView on macOS and WebView2 on Windows — Gemlib carries no browser of its own) or an installed Google Chrome / Chromium (on Windows, failing those, the Edge that comes with Windows); nothing is downloaded.
- `deploy-build` needs Docker Desktop running and an AI engine chosen in Gemlib's Settings ▸ AI Engine (`agent-cli-list` shows which). A repository imported without its code is refused (deploy it from the desktop, or re-import with `downloadCode: true`).
- File dialogs, windows, clipboard and drag-and-drop have no CLI form: work with paths.
