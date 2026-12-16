# Developing iTell

iTell is a tabbed whisper manager for World of Warcraft Forever. The repository root can be the live `_forever_/Interface/AddOns/iTell/` folder. Run commands from that root and check `git status -sb` before editing. Preserve unrelated changes and keep build output outside the installed folder.

## Commit and push after changes

**Always commit and push after completing changes**, including documentation, tests and tooling. This is the default for every task unless the user explicitly asks otherwise.

1. Run `sh tools/check.sh` and any checks specific to the change. Fix failures before publishing.
2. Stage only the intended files. Review `git diff --cached` and run `git diff --cached --check`. Commit with a message describing the change.
3. Push the current branch to its upstream. For a new branch, use `git push -u origin HEAD`. Preserve other contributors' work and avoid force pushes.
4. Verify the remote commit and follow the GitHub Actions run for that commit. Fix failures caused by the change and push the correction. After a successful `main` release, fetch the tag and fast-forward the checkout to the bot's release commit with `git pull --ff-only`. Preserve any concurrent edits. Report the commit, CI result, release and outstanding live checks. If a push is blocked, explain the blocker and identify any local commits awaiting upload.

## How the add-on loads

`iTell.toc` is the runtime entry point. Keep its name and the installation folder name in sync. The current target is Forever interface `16001`. Use Lua 5.1 syntax and four-space indentation. WoW passes the add-on name and shared namespace through `...`. Use locals and `ns` for shared code. File I/O and module loaders belong in tests and tools.

| File under `src/` | Responsibility |
| --- | --- |
| `Options.lua` | Setting keys, choices, labels, defaults and sound kits |
| `Store.lua` | Tabs, drafts, unread counts, search, retention and per-character saves |
| `Transport.lua` | Character names, Battle.net identity, chat restrictions and sending |
| `ui/Widgets.lua` | Creates `ns.UI` and defines reusable controls, colors, font and media paths |
| `ui/Bubbles.lua` | Message layout, links, timestamps and scrolling |
| `ui/Window.lua` | Main window, tabs, context menus, launcher and reply box |
| `ui/Panels.lua` | New chat, history, settings and appearance updates |
| `Core.lua` | Event registration, initialization, alerts and slash commands |

Register each runtime file once in the TOC, before its first consumer. Load `ui/Widgets.lua` before the other UI files and `Core.lua` last. Initialize the store and UI only on this add-on's `ADDON_LOADED`. Keep `tests/` and `tools/` out of the TOC.

## Making changes

- **Documentation.** Always update the relevant documentation when making changes. Update `README.md` for player-facing changes and `AGENTS.md` for changes to internals, tests, tooling or workflows.
- **Settings.** Add a stable key and allowed values to `ns.groups` in `Options.lua`. Set `default` explicitly if it differs from the first value. Boolean choices render as switches. Other choices use a native dropdown. Each page reuses six rows. Check layout and reset behavior when adding rows or reordering pages. Apply changes through `UI:SetOption` and `Store:Set`.
- **Appearance.** Use the shared widget helpers and theme roles. Keep iMessage Blue (`#007AFF`) as the default accent. Keep font licenses beside the files in `media/fonts/`. Edit `tools/icons.lua` and run `lua5.1 tools/icons.lua` to regenerate the masks in `media/textures/`. Include the generated textures with the change.
- **Launcher.** The floating button uses a white `Chat.tga` over `Round.tga` in the theme accent, with the unread count at the upper right. Keep the full-color `Logo.tga` for the AddOns list, settings, window header and New whisper panel.
- **Minimap.** `UI:UpdateMinimapIcon` in `Core.lua` registers the AddOn Compartment entry at runtime according to `showMinimapIcon`. Keep it independent of the floating button. Remove only iTell’s own entry by table identity. A TOC `AddonCompartmentFunc` would bypass the switch.
- **Whispers.** Keep `wow:` and `bn:` identities separate. Preserve surnames and hyphens. Verify Battle.net recipients against their full BattleTag before sending. Skip restricted, secret or censored messages. Submit each message once and wait for the matching `*_INFORM` event to display it. Keep the draft on immediate failure.
- **Conversation state.** Incoming whispers must preserve keyboard focus and the open conversation. Closing a tab keeps its history and session draft. Deleting a conversation clears both. Keep the `/itell` subcommands consistent with the README.
- **Privacy.** Preserve the per-character `iTellDB` schema or migrate it in `ns.NewStore`. `Store:Save` runs on `PLAYER_LOGOUT`, including UI reloads. Keep drafts, numeric Battle.net routing IDs and session-only messages out of saved history. Retain the limits of 60 saved conversations and 150 lines per conversation. Use fictional data in fixtures and reports.

## Verification

Run `sh tools/check.sh` with `lua5.1` and `luac5.1` on PATH. It checks syntax, compares the source files with the TOC, opens the referenced assets and runs the suites in separate processes. Add focused regression cases under `tests/`. For a single suite, run a command such as `lua5.1 tests/tabs.lua`. The mock client in `tests/client.lua` loads the real TOC. Extend it only for client behavior needed by a test.

For live checks, restart the client after moving files or changing bundled fonts. For Lua-only edits, use `/reload`. Check the affected behavior in game and report any checks still pending. The mock cannot verify native menu placement, font rendering, audio playback or server delivery.

1. Open `/itell options`, change a font and a sound, then check the launcher and settings after reload. Turn off **Alerts → Show minimap icon**, reload and check the AddOn Compartment. Turn it back on and verify that a single iTell entry toggles the window.
2. Check character and Battle.net conversations, including recipient selection, incoming alerts, outgoing echoes, draft switching and tab actions.
3. Check history search, unread counts and saved positions. Use a test character when checking deletion or **This session**, which can clear saved history.

## Packaging and releases

Leave version increments and tags to CI. Preserve the TOC version field and the README heading format. Use `feat:` or `feat(scope):` for new features, and `!:` or a `BREAKING CHANGE:` footer for incompatible changes. Other commits produce a patch increment. Update player instructions when commands, settings or installation steps change. To build the committed version locally, run the following with Git, Lua 5.1, tar and unzip installed.

```sh
sh tools/package.sh
```

The script packages `HEAD`, verifies the licenses and versions, runs the tests against a temporary extraction and prints the ZIP path. Pass an output directory as the first argument to override the system temporary directory. Keep a single `iTell/` folder with the TOC directly inside. Exclude tests, tools, working notes, logs and player data.

`.github/workflows/ci-cd.yml` tests branch pushes, pull requests and manual builds. Each successful push to `main` uses Git Semantic Version, then `tools/prepare-release.sh` prepares a release commit and annotated tag. The workflow tests the ZIP, pushes both refs atomically and publishes a GitHub Release. Follow the run on the original source commit. Verify the published asset and the updated TOC and README.

Versioning restarted at `v1.0.0` after `v2.2.2`. Keep all published tags. In the temporary build checkout, `tools/release-version.sh` gives Git Semantic Version a local `ci-v` tag for the nearest release on the first-parent history of `main`. Never publish this temporary tag. CI skips patch numbers taken by releases through `v2.2.2`. Run `bash tests/release.sh` to check the reset, subsequent releases, collisions and retries in a disposable Git repository.

`tools/curseforge.sh` runs the pinned BigWigs Packager for Forever. Keep `.pkgmeta` aligned with the files included by `tools/package.sh`. BigWigs adds a generated changelog. The upload step needs the repository variable `CF_PROJECT_ID` and secret `CF_API_KEY`. Check the logs for an explicit skip when setup is incomplete. Use the manual upload option on tagged `main` for a first upload or a retry after confirming the version is absent on CurseForge. Never commit or log a token.
