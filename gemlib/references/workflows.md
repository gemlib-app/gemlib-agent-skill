# Gemlib workflows

Recipes for common jobs, each one run against a real Library. `M` stands for this skill's `scripts/gemlib` (absolute path) and `L` for the Library root from `library-list`. With MCP, call `gemlib_<command>` with the same JSON plus `"library": L`.

Requests are written inline with `printf '%s' '<json>' | M <command> --input -` (stdin). Use `printf '%s'`, not `echo`: zsh's `echo` turns the `\n` inside JSON strings into real newlines and the request no longer parses. A file works the same way: `--input /tmp/req.json`.

## Contents

1. Orient yourself
2. Import
3. Organize
4. Metadata, names, Trash
5. Notes and Obsidian
6. Versions and image edits
7. Covers and thumbnails
8. Site importers
9. Rendering pages: design-md and page captures
10. Shell, motion customize, Docker deploy
11. Libraries
12. Export and packages
13. Custom types
14. Troubleshooting

## 1. Orient yourself

```bash
M library-list                                    # registry; the active Library's "location" is L
M query --library L --op structure --params '{"mode":"types"}'   # the type tree with counts
M list-tree --library L --mode tags               # or types | collections | favorites | directory
M search --library L --query "sunset" --limit 20  # full-text search
M get --library L --id <id>                       # one resource with every fact
```

What the desktop grid shows for a node, newest first. The answer is ids; `assets` fetches details:

```bash
M query --library L --op page --params '{"scope":{"mode":"types","nodeId":"type-image"},"childScope":"all","sort":{"field":"modifiedAt","direction":"desc"}}'
M query --library L --op assets --params '{"ids":["<id>","<id>"]}'
M query --library L --op facets --params '{"scope":{"mode":"types","nodeId":"type-image"}}'
```

The type roots have stable ids: `type-image` Photos, `type-video`, `type-audio` Music, `type-sound-effect`, `type-graphic`, `type-font`, `type-three-d`, `type-template`, `type-lut`, `type-add-on`, `type-web` Web & Links, `type-document`, `type-note`, `type-prompt`, `type-skill`, `type-code`, `type-stream`, `type-shell`, `type-design-md`, `type-motion`, `type-other`.

## 2. Import

**One file** (its kind is inferred from the file; `kind` narrows it). The new id is `resources[0].id`:

```bash
printf '%s' '{"sourcePath":"/path/photo.jpg","name":"Beach","tags":["summer"],"duplicatePolicy":"skip"}' | M ingest --library L --input -
```

**A folder or many files.** Use a background job, then poll. A folder goes in as **one** job with the folder itself as `sourcePath`: that is what mirrors its sub-folders as a tree in Directory mode. Never split a folder into `sourcePaths` file lists — those resources belong to no Directory folder.

```bash
printf '%s' '{"kind":"image","sourcePath":"/path/folder","duplicatePolicy":"keep"}' | M job-start --library L --input -
M job-status --library L --id <job.id>    # state: queued → running → succeeded | failed; result.importedCount, result.resourcesByKind
```

**A prompt, skill text, or a web bookmark.** The new id is `resource.id` (bookmarks: `resources[0].id`):

```bash
printf '%s' '{"kind":"prompt","name":"Haiku","content":"Write a haiku about {{topic}}","tags":["poetry"]}' | M ingest --library L --input -
printf '%s' '{"acquisitionMode":"bookmark","kind":"web","urls":["https://www.anthropic.com/"]}' | M ingest --library L --input -
printf '%s' '{"acquisitionMode":"download","urls":["https://example.com/file.pdf"]}' | M ingest --library L --input -
```

**A skill from GitHub or a local folder:**

```bash
M skill-inspect --url https://github.com/anthropics/skills/tree/main/skills/pdf   # name, description, licence; choices if several
printf '%s' '{"source":"github","url":"https://github.com/anthropics/skills/tree/main/skills/pdf","importFiles":true,"name":"pdf","description":"PDF skill"}' | M skill-create --library L --input -
printf '%s' '{"source":"local","directoryPath":"/path/my-skill","importFiles":true,"name":"my-skill","description":"…"}' | M skill-create --library L --input -
```

**Into a category directly.** `"typedCategoryId":"<category id>"` works with a **directory** `sourcePath`, or with a `sourcePaths` list plus `"typedImportLayout":"flat"`. Every file must be of the category's kind; others are refused. A single file goes in with a plain `ingest` and is then filed with `domain add-resources` (§3).

**A folder sorted by type into categories** (for example "put everything into an `import` category under each type root"):

1. Import the whole folder in one background job (`sourcePath` = the folder, never a file list). Gemlib decides each file's kind, mirrors the sub-folders in Directory mode, skips system files (`.DS_Store`, `Thumbs.db`, …) and reports duplicates.
   ```bash
   printf '%s' '{"sourcePath":"/path/folder"}' | M job-start --library L --input -
   M job-status --library L --id <job.id>        # repeat until "succeeded"
   ```
   `result.resourcesByKind` lists the new ids by kind, e.g. `{"image":[…],"audio":[…],"font":[…]}`.
2. For each kind, find or make the category. The root of kind K is `type-K` (`type-image`, `type-audio`, `type-font`, `type-graphic`, `type-other`, …). Look for an existing child with `list-tree --mode types` (a name may exist only once under one parent); otherwise create it:
   ```bash
   printf '%s' '{"action":"create-node","mode":"types","parentId":"type-image","name":"import"}' | M domain --library L --input -   # → createdNodeId
   ```
3. File that kind's ids into it (they leave the root):
   ```bash
   printf '%s' '{"action":"add-resources","mode":"types","nodeId":"<createdNodeId>","resourceIds":[…]}' | M domain --library L --input -
   ```
4. Read back with `list-tree --mode types` (each `import` node's `directCount`) and report the counts per kind.

The open desktop shows the new categories and resources on its own within a few seconds.

**Files into an existing set** (a collection resource): `M set-members-add --library L --id <set id> --source /path/dir --into "<folder in the set>"`.

## 3. Organize

All organization goes through `domain`. Create actions answer `createdNodeId`.

```bash
# A category under Photos, then file resources into it
printf '%s' '{"action":"create-node","mode":"types","parentId":"type-image","name":"Client A"}' | M domain --library L --input -
printf '%s' '{"action":"add-resources","mode":"types","nodeId":"<createdNodeId>","resourceIds":["<id>","<id>"]}' | M domain --library L --input -

# Rename, move, delete a node (delete-node: "deletePolicy" reject — the default — or recursive, for a node with sub-categories)
printf '%s' '{"action":"rename-node","mode":"types","nodeId":"<id>","name":"Client A (2026)"}' | M domain --library L --input -
printf '%s' '{"action":"move-node","mode":"types","nodeId":"<id>","parentId":"<new parent id>"}' | M domain --library L --input -

# Collections (a resource can be in many) and favorites
printf '%s' '{"action":"create-node","mode":"collections","name":"Moodboard"}' | M domain --library L --input -
printf '%s' '{"action":"add-resources","mode":"collections","nodeId":"<collection id>","resourceIds":["<id>"]}' | M domain --library L --input -
printf '%s' '{"action":"favorite-add","resourceIds":["<id>"]}' | M domain --library L --input -

# Tags: replace one resource's tags, or merge one tag into another
printf '%s' '{"action":"set-resource-tags","resourceId":"<id>","tags":["summer","beach"]}' | M domain --library L --input -
printf '%s' '{"action":"merge-tag","nodeId":"<tag id>","targetId":"<tag id>"}' | M domain --library L --input -
```

On a type root, `ensure-subtype-category` makes a sub-type's shelf (for example "Envato" under Videos) if it is missing: `{"action":"ensure-subtype-category","mode":"types","parentId":"type-video","subType":"envato-videos"}`. Sub-type ids are listed by `M subtype-list`.

Smart folders and tag groups: `smart-folder-create` with `name` and `rules` (filter document version 1: `{"version":1,"root":{…}}`), and `tag-group-create`. See `DomainRequest` in requests.md.

## 4. Metadata, names, Trash

```bash
# Up to 256 resources in one call; every item answers on its own
printf '%s' '{"items":[{"id":"<id>","tagsAction":"add","tags":["agent"],"rating":4,"color":"orange","description":"Shot at dusk"}]}' | M metadata-batch --library L --input -
printf '%s' '{"id":"<id>","name":"New name","description":"…"}' | M update --library L --input -          # also prompt/skill content
printf '%s' '{"action":"rename","id":"<id>","name":"Beach at dusk"}' | M resource-lifecycle --library L --input -
printf '%s' '{"action":"duplicate","id":"<id>"}' | M resource-lifecycle --library L --input -
printf '%s' '{"action":"move-to-trash","id":"<id>"}' | M resource-lifecycle --library L --input -
printf '%s' '{"action":"restore","id":"<id>"}' | M resource-lifecycle --library L --input -
printf '%s' '{"action":"move-to-trash","ids":["<id>","<id>"]}' | M resource-lifecycle-batch --library L --input -
```

`permanent-delete` and `trash-empty` cannot be undone. Ask first.

## 5. Notes and Obsidian

The new note's id is `fileResource.id`. `categoryId` is optional; to file the note on a shelf, it must be a category below the Notes root (create one with `domain create-node` and `parentId: type-note`).

```bash
printf '%s' '{"name":"Meeting 2026-10-12","content":"# Notes\n\nSee [[Project brief]].","tags":["meeting"]}' | M note-create --library L --input -
M note-get   --library L --id <note id>          # facts, links, backlinks
M note-read  --library L --id <note id>          # content + contentHash
M note-links --library L --id <note id>
# A save carries the contentHash it was based on (from note-read), so it can never overwrite an edit made meanwhile
printf '%s' '{"id":"<note id>","content":"# Notes\n\nUpdated.","baseContentHash":"<contentHash>"}' | M note-save --library L --input -
printf '%s' '{"sourcePath":"/path/vault"}' | M note-vault-inspect --library L --input -     # what an import would bring
printf '%s' '{"sourcePath":"/path/vault"}' | M note-vault-import --library L --input -      # a job: follow it with job-status
printf '%s' '{"sourcePath":"/path/vault/Note.md","categoryId":"<category below Notes>"}' | M note-obsidian-add --library L --input -
```

## 6. Versions and image edits

Prompt versions: `list-versions --id` (an array; ids `v1`, `v2`, …), `read-version --id <id> --version v1`, `diff-version`, `restore-version` (a restore is appended as a new version, so history is kept). `update` with new `content` makes the next version.

Image edits store the edited picture as a version next to the original. The picture itself comes from you: crop or convert it with any tool, then hand Gemlib the file.

```bash
M image-edit-save  --library L --id <image id> --source /tmp/edited.png [--create-resource]
M image-edit-list  --library L --id <image id>
M image-edit-read  --library L --id <image id> --version <edit_…>     # its file path
M image-edit-apply --library L --id <image id> --source /tmp/edited.jpg   # same format as the original; the old one becomes a backup version
M image-edit-restore --library L --id <image id> --version <edit_…>   # a version filed as a new resource
```

## 7. Covers and thumbnails

```bash
M thumbnail-custom  --library L --id <id> --source /path/cover.png   # set a cover
M thumbnail-restore --library L --id <id>                            # back to the automatic one
printf '%s' '{"ids":["<id>"],"force":true}' | M thumbnail-rebuild --library L --input -
M cover-pending-list --library L                                     # covers waiting for the desktop's camera
```

## 8. Site importers

The desktop sends these same requests. The item importers (`envato-import`, `adobe-stock-import`) only archive a file **the user already downloaded** with the site's own button: pass its path as `filePath`. Never script a download from the site, and never fetch its pages or previews — Gemlib only does for a site what the site's terms allow (CMP-037, CMP-038), and nothing is fetched from Envato or Adobe Stock at all. `pageUrl`, when given, must be on the importer's own site.

CMP-038 (2026-12-07 user decision): the Web Clipper's download-and-file is gone, and with it `website-import` and `website-preview-fetch` (MCP `gemlib_website_import`, `gemlib_website_preview_fetch`). Gemlib files no item downloaded from a website source any more — React Bits Pro, Patreon and the retired sources (met-museum, aceternity, unsplash, pexels, pixabay, smithsonian, mixkit, freesound, zapsplat, musopen, tailwind, magicui, htmlhub) alike: a file the user downloaded from one of them is imported as an ordinary file (`ingest`). React Bits' own components, blocks and UI come through `reactbits-import` below, which is unchanged. `page-media-save` / `page-media-fetch` refuse pages on the sites the Web Clipper's Media tab is off on (see tools.md).

Whole-site importers (the site is read by the core; no file is needed):

```bash
printf '%s' '{"url":"https://github.com/sindresorhus/is-plain-obj","downloadCode":true}' | M github-import --library L --input -
M reactbits-import       --library L --limit 5 --progress   # keys: REACTBITS_LICENSE_KEY for Pro
M motion-dev-import      --library L --limit 5             # MOTION_DEV_KEY for Motion+
M motion-anything-import --library L                       # cloned with this computer's git (no git: refused, nothing filed)
M icon-library-list --kind graphic                         # or image; ids like lucide, tabler, heroicons
M icon-library-import --library L --source-id lucide --wait   # a job; --wait returns when it has finished
```

A `no-license-key` answer names the key to add, and `terms-required` means the user agrees to the platform's notice in Gemlib's own menu first (§3 of SKILL.md). A GitHub repository's cover is the README's first image of the repository's own, or a card drawn on this machine; nothing is fetched for it. motion-anything leaves out the recipes ported from ui.aceternity.com and lists them under `excluded`. Pack importers: `prompt-pack-import`, `design-md-import`, `motion-pack-import`, `subtype-import` (Apple Loops and the like). Request shapes are in requests.md.

## 9. Rendering pages: design-md and page captures

```bash
M design-md-measure --url https://stripe.com                    # DESIGN.md only
M design-md-measure --url https://stripe.com --library L        # filed as a design-md resource with its card
M page-capture --url https://example.com --output /tmp/page.png [--width 1440 --height 900]
```

`--browser auto|app|chrome` (default auto: the Gemlib desktop program, which draws the page in the system's own web engine — WKWebView on macOS, WebView2 on Windows — falling back to the user's Chrome / Chromium, or on Windows Edge; `app` only the desktop program, `chrome` only the user's browser). `electron`, the old name for `app`, is still accepted.

## 10. Shell, motion customize, Docker deploy

```bash
printf '%s' '{"kind":"shell","name":"backup","content":"#!/bin/sh\nrsync -a ~/Documents /Volumes/Backup\n"}' | M ingest --library L --input -
M shell-status --library L --id <id>             # hasScript, executable, program found?
M shell-make-executable --library L --id <id>
M shell-run --library L --id <id> [--timeout 120] -- arg1 arg2   # captured output and exit code; --mode terminal opens Terminal.app
```

`shell-make-executable` and `shell-run` are refused (`AGENT_SHELL_NOT_ALLOWED`) unless the user turned on "Allow agents to run Shell scripts" in Gemlib's Settings ▸ General; no command or tool can turn it on. While it is on, every run is recorded.

Motion sets: `motion-customize-read --id` shows the controls. `motion-customize-discover --id [--agent-cli claude]` has the chosen agent CLI write the schema; it takes a minute or two.

Docker deployment of a GitHub repository imported with its code (`subType` github-repositories):

```bash
M deploy-status --library L --id <repo id>       # dockerFound, dockerReady, agentCliCanRun, state
M deploy-build  --library L --id <repo id> --progress   # the agent CLI writes the Dockerfile; docker build (minutes)
M deploy-start  --library L --id <repo id>       # → url (http://localhost:<port>)
M deploy-stop   --library L --id <repo id>
printf '%s' '{"portMappings":"8080:3000","envVars":"NODE_ENV=production"}' | M deploy-config --library L --id <repo id> --input -
```

## 11. Libraries

```bash
M library-create   --name "Client A" --parent ~/Pictures        # made, registered, made active
M library-register --path /Volumes/Disk/Old.gblibrary
M library-select   --id <library id>                             # open Gemlib windows switch to it; add --keep-windows to leave them
M library-verify   --id <library id>                             # or --path
M library-backup   --id <library id> --destination /Volumes/Backup
M library-merge    --ids <id1>,<id2> --name Merged --destination ~/Pictures --rebuild   # a new Library; sources untouched
```

## 12. Export and packages

```bash
printf '%s' '{"ids":["<id>","<id>"],"destinationPath":"/tmp/out","mode":"originals"}' | M export-batch --library L --input -   # or package | csv
printf '%s' '{"mode":"types","nodeId":"<category id>","destinationPath":"/tmp/client-a.gbpack"}' | M gbpack-export --library L --input -
printf '%s' '{"mode":"types","targetNodeId":"<category id>","sourcePath":"/tmp/client-a.gbpack"}' | M gbpack-import --library L --input -
```

## 13. Custom types

```bash
M type-list                                    # kinds, sub-types, vocabulary
M type-get envato-videos                       # one type: level and parent
M type-add --input /tmp/blender.json           # see below
M type-get blender-templates
M type-remove --id blender-templates
```

`/tmp/blender.json` — a sub-type of Templates (level 2; `parent` may also be a sub-type id for level 3, or absent for a new kind):

```json
{"id":"blender-templates","name":"Blender","parent":"template","fields":[{"key":"version","label":{"en":"Blender version","zh":"Blender 版本"}}]}
```

Custom type files live in `<userData>/type_config/custom` (the wrapper sets `GEMLIB_TYPE_CONFIG_DIR` to it). The desktop picks up the change on its own.

### Custom resource types (versioned definitions)

A resource type is a Definition: what files it claims (`match`), whether a resource is one file or a whole folder (`storageShape: single-file | bundle`), how its cover is made, which page shows it, how it exports. It makes a type root in the Types tree. Write the request to a file and pass it with `--input`.

1. Check before writing: `resource-type-validate --library "$LIB" --input /tmp/type.json` → `validation.problems`, `validation.conflicts`.
2. Create (with a Library: this machine's template and the Library's pinned copy):

```json
{"definition":{"id":"user.blend-project","displayName":"Blender Projects","family":"3d","storageShape":"bundle",
 "match":{"directoryMarkers":["scene.blend"],"entrypoint":["scene.blend"]},
 "thumbnailPolicy":{"strategies":[{"provider":"named-cover","names":["cover.png","renders/*.png"]},{"provider":"first-image"},{"provider":"type-icon"}]},
 "viewerPolicy":{"viewer":"file-list"},"exportPolicy":{"modes":[{"mode":"original-tree"},{"mode":"package"}]}}}
```

   `resource-type-create --library "$LIB" --input /tmp/type.json` → `definition.definitionVersion` 1.
3. What a path would become: `resource-type-test-match --library "$LIB" --path <file or folder>` → `match.winner` or `match.ambiguous`.
4. Import as usual (`ingest` / `job-start`). A folder the type's markers claim becomes one resource; folders of them inside a tree become one each. Ambiguous → `RESOURCE_TYPE_MATCH_AMBIGUOUS`: ask the user, then pass `"resourceTypeId": "user.x"`.
5. Change it: `resource-type-get` (read `definition.definitionVersion`), then `resource-type-update` with `expectedDefinitionVersion`. Existing resources never change type by an update; to apply new rules to them, run `resource-type-reclassify {"id": …}` (a preview) and, after the user agrees, again with `"apply": true`.
6. Single file ⇄ bundle for a type in use: `resource-type-migrate {"id", "to", "expectedDefinitionVersion"}` (plan), then with `"apply": true`.
7. Share: `resource-type-export-definition --id … --destination <dir>` writes `<id>.gemlibtype`; `resource-type-import-definition --package …` installs one. `.gbpack` packages carry the types of their resources automatically.

Rules: built-in types claim their extensions at priority 0 — taking `.sh` from Shell needs `"priority": 1`. A Definition never holds a command: anything that runs is a Registered Adapter (`adapter-install`), which the user approves in Settings ▸ Adapters. Confirm with the user before `resource-type-delete`, `reclassify`/`migrate` with `apply`.

## 14. Troubleshooting

| Answer | Meaning and fix |
|---|---|
| `GEMLIB_NOT_FOUND` | No binary: build Gemlib (`./autobuild.sh`) or set `GEMLIB_BIN` |
| `LIBRARY_READ_ONLY` | Another application (CreativeStudio) holds the Library's write lease; retry later |
| `no-license-key` + `keyName` | Add the key in Settings ▸ API Keys, or via `security add-generic-password` |
| `no browser to render with` | This `gemlib` is not the one inside the installed Gemlib and no browser was found: run `Gemlib.app/Contents/Resources/bin/gemlib` (on Windows `bin\gemlib.exe` in Gemlib's install folder, by default `%LOCALAPPDATA%\Programs\Gemlib`), or install Google Chrome. Safari is not used |
| `no render worker` | `--browser app` with no Gemlib beside this `gemlib`: run the one inside the installed Gemlib |
| a resource missing from the desktop | The desktop refreshes its grid and category tree a few seconds after a write; open the right category (new sub-categories sit under collapsed parents). A desktop older than 2026-10-12 only shows new categories after a restart |
| job stuck in `scanning`, then `worker_lost` | A core older than 2026-10-12 lets the agent's shell end the background worker; rebuild Gemlib, then `job-retry` |
| job `failed` with `duplicate_source`, or `ingest` refused with `SOURCE_ALREADY_IMPORTED` (exit 4) ("sourcePath has already been imported", or "… into this category" for a category door) | The source is already in the Library (or in that category): its resources are live, or in the Trash. Do not work around it with file lists. Tell the user, and offer: use the existing resources (`list-tree --mode directory`), restore them from the Trash, or empty the Trash first (after that the folder can be imported again — its directories stay when their resources are deleted, and the new import fills them; only the user deletes a directory) |
| `RESOURCE_TYPE_MATCH_AMBIGUOUS` | Two types claim the file equally: ask the user which, then `ingest` with `resourceTypeId` |
| `RESOURCE_TYPE_VERSION_CONFLICT` | The type changed since you read it: `resource-type-get` again, then retry the update |
| `ADAPTER_APPROVAL_REQUIRES_USER` | Only the user approves an adapter (Settings ▸ Adapters) |
| `EULA_NOT_ACCEPTED` (exit 2) | The End-User License Agreement of this Gemlib has not been accepted for this data directory (a new install, or a new version of the agreement), so the command line and MCP answer only `help`, `version` and `health` (`gemlib_health`). Tell the user to open Gemlib and accept the agreement; nothing else gets round it. Do not retry until they have |
| `LICENSE_REQUIRED` | Gemlib's trial has ended or its license is no longer valid: searching, reading and exporting still work, importing, changing, deleting and organizing do not. Tell the user to activate Gemlib (Settings ▸ License); `gemlib license-status` shows the state. Do not retry |
| `AGENT_SHELL_NOT_ALLOWED` | Running Shell scripts for agents is off (the default). Only the user can turn on "Allow agents to run Shell scripts" in Gemlib's Settings ▸ General; tell them what you wanted to run and why. Creating and reading Shell resources still works |
| `AGENT_CLI_NOT_CONFIRMED` | Deploy and Discover send the code to the chosen Agent CLI's AI service; the user agrees to that once per CLI in the Gemlib app (Build or Find parameters there). Tell them; do not pick another CLI to get round it |
| `docker` not found / engine not ready | Install or start Docker Desktop; Gemlib never installs it |
