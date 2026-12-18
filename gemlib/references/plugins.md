# Writing a Gemlib plugin for the user

A plugin adds to Gemlib's own window: a command on the selection (`actions`), covers for a format Gemlib cannot draw (`thumbnails`), facts read from inside a file (`inspectors`), a conversion (`exporters`), a page that shows a resource (`viewers`), custom resource types (`resourceTypes`). If the user only wants something done once, do it with the CLI / MCP instead; a plugin is for what they will use again from the menu.

The full reference is `docs/plugin-dev/api-reference.md` in Gemlib's documentation; the API's types are in `gemlib-plugin.d.ts`, which `plugin-new` writes into the plugin.

## Steps

1. **Make it**: `plugin-new --dir <new folder> --name "<name>"`. It writes `plugin/` (what gets packed: `plugin.json`, `package.json`, `main.js`, the SDK `gemlib-plugin.js` and its types) and the author key `author.pem` beside it. Tell the user where the key is: it is the plugin's id, it must be kept and backed up, and it must never go into `plugin/` (`plugin-validate` and `plugin-pack` refuse a folder holding a private key).
2. **Write it**: name each contribution in `plugin.json` → `contributes`, and give `main.js` a handler with the same id:

   ```js
   const { definePlugin } = require('./gemlib-plugin');
   definePlugin({
     actions: {
       async tag(input, gemlib) {               // input: { selection, library, language }
         const { resources } = await gemlib.resources.get({ ids: input.selection });
         const changes = resources.map((r) => ({ op: 'add-tags', id: r.id, tags: ['reviewed'] }));
         return gemlib.changes.apply({ changes });
       },
     },
     thumbnails: { async cover(input) { /* write one PNG into input.outputDir from input.path */ } },
     inspectors: { async facts(input) { return { fields: { pages: 12 } }; } },
   });
   ```

   Thumbnails, inspectors and exporters work only on `input.path` and may call only `log` and `progress.report`. Actions (and a viewer page's `backend` calls) may call the whole API: `context.get`, `resources.get` / `search`, `files.path` / `url`, `changes.apply`, `ui.confirm` / `confirmLinkedWrite` / `notify`, `progress.report`, `secrets.get` / `set`, `log`, and `core.call(tool, args)` for any other Gemlib tool.
3. **Check it**: `plugin-validate --source <dir>/plugin` must answer `ok: true`. Fix every problem it names.
4. **Hand it to the user**: they load `plugin/` in Settings ▸ Plugins ▸ Load Folder… (developer mode: saving a file reloads it) and try it from the resource menu. Loading, confirming an install and allowing agents to run a plugin are the user's decisions: the core refuses them from an agent. Once they allow agents for it, `plugin-run --library L --id ID --contribution-id C --ids …` runs an action.
5. **Share it** (if asked): `plugin-pack --source <dir>/plugin --key <dir>/author.pem --output <name>.gemlibplugin`. A new version must be packed with the same key.

## Rules the plugin must keep

- **stdout is the protocol.** The SDK sends `console.log` to stderr; never write to stdout yourself.
- **The plugin says its own words.** Titles and names in `plugin.json` are `"text"` or `{ "default": "...", "zh-CN": "..." }`; run-time messages pick their language from `input.language` (`en`, `es-ES`, `de-DE`, `ru-RU`, `pt-BR`, `zh-TW`, `zh-CN`, `ja-JP`, `ko-KR`) and fall back to the original. Gemlib never translates a plugin.
- **Linked resources are the user's files.** Never delete, rename or move one. Write to one only with `ui.confirmLinkedWrite` and then `changes.apply` `new-version` with `confirmLinkedWrite: true`.
- **Library changes go through `changes.apply`**, never by editing files inside the `.gblibrary`.
- **Programs the plugin needs** (FFmpeg, ImageMagick, Ghostscript…) are looked up on the user's PATH and never bundled or downloaded; say what to install when one is missing.
- **What runs it** is `backend.runtime` in `plugin.json`. Gemlib carries no Node.js and no Electron of its own:
  - `node` (what `plugin-new` writes): `main.js` runs on the Node.js the user installed, found where their terminal finds it (the PATH of their login shell). When there is none, a run answers `PLUGIN_RUNTIME_MISSING`: tell the user to install Node.js (an LTS release); do not install it for them.
  - `exec`: a program inside the package, run as it is, with no interpreter; `mainByPlatform` names one per platform (`darwin-arm64`, `darwin-x64`, `win32-x64`, `win32-arm64`, `linux-…`), and `platforms` should list the same.
  - Any other name (`python3`): that interpreter, found on the user's PATH the same way and never supplied.
- **npm packages**: `npm install` inside `plugin/` and pack `node_modules` with it. A package with a native addon loads only on the Node version it was built for, and the user's Node can be any version: prefer pure-JavaScript packages, or put native work in an `exec` program.
- List what it uses in `declares` (`files:read`, `library:write`, `network`, `exec`): the user sees it at install.
- **Examples**: Gemlib's own plugins (`app.gemlib.ffmpeg`, `app.gemlib.ollama-tags`, `app.gemlib.paint-preview`) are plain folders inside the app: `Gemlib.app/Contents/Resources/official-plugins/` on macOS, `official-plugins\` beside `Gemlib.exe` on Windows. Read them for a program found on PATH, a preview of changes, covers and a viewer page. The `app.gemlib.*` ids are Gemlib's: a plugin you write has the id `plugin-new` gives it.

A plugin runs with the user's own permissions; Gemlib does not sandbox it, and whoever writes or installs a third-party plugin is responsible for it. Do not tell the user a plugin is "safe" or "reviewed".
