# Developing Bill's Chat

Bill's Chat is a tabbed whisper manager for World of Warcraft Forever. The repository root can be the live `_forever_/Interface/AddOns/Bill's Chat/` folder. Run commands from that root and check `git status -sb` before editing. Preserve unrelated changes and keep build output outside the installed folder.

## How the add-on loads

`Bill's Chat.toc` is the runtime entry point. Keep its name and the installation folder name in sync. The current target is Forever interface `16001`. Use Lua 5.1 syntax and four-space indentation. WoW passes the add-on name and shared namespace through `...`. Use locals and `ns` for shared code. File I/O and module loaders belong in tests and tools.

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

- **Settings.** Add a stable key and allowed values to `ns.groups` in `Options.lua`. Set `default` explicitly if it differs from the first value. Boolean choices render as switches. Other choices use a native dropdown. Each page reuses six rows. Check layout and reset behavior when adding rows or reordering pages. Apply changes through `UI:SetOption` and `Store:Set`.
- **Appearance.** Use the shared widget helpers and theme roles. Keep iMessage Blue (`#007AFF`) as the default accent. Keep font licenses beside the files in `media/fonts/`. Edit `tools/icons.lua` and run `lua5.1 tools/icons.lua` to regenerate the masks in `media/textures/`. Include the generated textures with the change.
- **Whispers.** Keep `wow:` and `bn:` identities separate. Preserve surnames and hyphens. Verify Battle.net recipients against their full BattleTag before sending. Skip restricted, secret or censored messages. Submit each message once and wait for the matching `*_INFORM` event to display it. Keep the draft on immediate failure.
- **Conversation state.** Incoming whispers must preserve keyboard focus and the open conversation. Closing a tab keeps its history and session draft. Deleting a conversation clears both. Keep the `/bc`, `/bchat` and `/billschat` aliases consistent.
- **Privacy.** Preserve the per-character `BillsChatDB` schema or migrate it in `ns.NewStore`. `Store:Save` runs on `PLAYER_LOGOUT`, including UI reloads. Keep drafts, numeric Battle.net routing IDs and session-only messages out of saved history. Retain the limits of 60 saved conversations and 150 lines per conversation. Use fictional data in fixtures and reports.

## Verification

Run `sh tools/check.sh` with `lua5.1` and `luac5.1` on PATH. It checks syntax, compares the source files with the TOC, opens the referenced assets and runs the suites in separate processes. Add focused regression cases under `tests/`. For a single suite, run a command such as `lua5.1 tests/tabs.lua`. The mock client in `tests/client.lua` loads the real TOC. Extend it only for client behavior needed by a test.

For live checks, restart the client after moving files or changing bundled fonts. For Lua-only edits, use `/reload`. Check the affected behavior in game and report any checks still pending. The mock cannot verify native menu placement, font rendering, audio playback or server delivery.

1. Open `/bc options`, change a font and a sound, then check the launcher and settings after reload.
2. Check character and Battle.net conversations, including recipient selection, incoming alerts, outgoing echoes, draft switching and tab actions.
3. Check history search, unread counts and saved positions. Use a test character when checking deletion or **This session**, which can clear saved history.

## Packaging

Keep the version in the TOC and README aligned. Update player instructions when commands, settings or installation steps change. After verifying and committing the intended files, build an installable ZIP from that commit. This command writes the archive to the system temporary directory and includes the licenses.

```sh
git archive --format=zip --prefix="Bill's Chat/" \
    --output="${TMPDIR:-/tmp}/Bills-Chat.zip" HEAD -- \
    "Bill's Chat.toc" src media LICENSE README.md
```

Inspect the archive for a single `Bill's Chat/` folder with the TOC directly inside. Keep tests, tooling, working notes, logs and player data out of the package.
