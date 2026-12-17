# Developing iTell

iTell is a whisper manager with a searchable sidebar and optional tabs for World of Warcraft Forever. The repository root can be the live `_forever_/Interface/AddOns/iTell/` folder. Run commands from that root and check `git status -sb` before editing. Preserve unrelated changes and keep build output outside the installed folder.

## Commit and push after changes

**Always commit and push after completing changes**, including documentation, tests and tooling. This is the default for every task unless the user explicitly asks otherwise.

1. Append the change to `CHANGELOG.md` as described below. Run `sh tools/check.sh` and any checks specific to the change. Fix failures before publishing.
2. Stage only the intended files. Review `git diff --cached` and run `git diff --cached --check`. Commit with a message describing the change.
3. Push the current branch to its upstream. For a new branch, use `git push -u origin HEAD`. Preserve other contributors' work and avoid force pushes.
4. Verify the remote commit and follow the GitHub Actions run for that commit. Fix failures caused by the change and push the correction. After a successful `main` release, fetch the tag and fast-forward the checkout to the bot's release commit with `git pull --ff-only`. Preserve any concurrent edits. Report the commit, CI result, release and outstanding live checks. If a push is blocked, explain the blocker and identify any local commits awaiting upload.

## Keep the changelog current

- **For every change, automatically append a concise bullet under `## Unreleased` in `CHANGELOG.md` before committing.** Include the file in the same commit. Preserve existing bullets and released sections. Group related edits and avoid duplicate entries. Summarize documentation, test or tooling changes when they ship independently.
- Write one plain-text `- ` line per change. Tell players what changed and where to find a new command or setting. The same text appears in game, so avoid Markdown formatting, WoW markup, private data and internal references.
- Leave the version and date to CI. `tools/prepare-release.sh` calls `tools/changelog.lua` with the final version, promotes the pending bullets to `## vX.Y.Z - YYYY-MM-DD` in UTC, restores an empty `## Unreleased` and regenerates `src/Changelog.lua` newest first. If a push omits notes, CI falls back to commit subjects since the previous release.
- Never hand-edit `src/Changelog.lua`. Pending notes stay out of the installed build until release. For a correction to published history, edit the Markdown and run `lua5.1 tools/changelog.lua generate`. `sh tools/check.sh` checks the generated file against the changelog and TOC. Run `bash tests/release.sh` after changes to release tooling.

## How the add-on loads

`iTell.toc` is the runtime entry point. Keep its name and the installation folder name in sync. The current target is Forever interface `16001`. Use Lua 5.1 syntax and four-space indentation. WoW passes the add-on name and shared namespace through `...`. Use locals and `ns` for shared code. File I/O and module loaders belong in tests and tools.

| File under `src/` | Responsibility |
| --- | --- |
| `Locale.lua` | Locale dictionaries and English string fallback via `ns.L` |
| `Changelog.lua`, `ui/Changelog.lua` | Generated release history and the separate What's New window |
| `Options.lua`, `TranscriptOptions.lua`, `ContactOptions.lua`, `WorkspaceOptions.lua`, `AlertOptions.lua`, `ComposerOptions.lua`, `PreferenceOptions.lua` | Stable options, defaults, page registration and sound kits |
| `Store.lua` | Validated per-character state, pin order, contact preferences, drafts, retention and search |
| `Transport.lua` | Public client data, character names, BattleTag verification, restrictions and one-shot sends |
| `ui/Widgets.lua` | Creates `ns.UI`, reusable widgets, font and color roles, rounded masks |
| `ui/Transcript.lua`, `ui/Bubbles.lua`, `ui/Composer.lua` | Message actions, selection, visible row pool, text measurements, avatars, scroll anchors, expanded drafts and manual splitting |
| `ui/Actions.lua`, `ui/Window.lua` | Menus, privacy labels, quick replies, editor, tabs, launcher, header and composer |
| `ui/Appearance.lua` | Frame sizing, layout, idle cleanup, fade and applying visual options |
| `ui/Contacts.lua`, `ui/Profiles.lua` | Per-source roster caches, optional hooks, contact preferences, storage review and cleanup |
| `ui/Workspace.lua` | Sidebar and unread strip, keyboard navigation, switching, drag positioning and bulk undo |
| `ui/Alerts.lua`, `ui/NotificationTools.lua` | Alert routing, toast reconciliation, quick response, DND, reminders and keywords |
| `ui/History.lua`, `ui/Panels.lua`, `ui/Preferences.lua` | Debounced search, settings panels, browsers, profiles, preview and validated export codes |
| `Bindings.lua` | Ten unbound actions, binding labels and additional commands |
| `Core.lua` | Initialization, chat filters, duplicate events, pending sends, lifecycle, minimap and slash routing |

Register each runtime Lua file once in the TOC, before its first consumer. Load `ui/Widgets.lua` before the other UI files and `Core.lua` last. Initialize the store and UI only on this add-on's `ADDON_LOADED`. WoW loads the root `Bindings.xml` automatically. Its action names must match `src/Bindings.lua` and both packaging scripts must include it. Keep tests and tools outside the TOC.

## Making changes

- **Documentation.** Always update the relevant documentation when making changes. Update `README.md` for player-facing changes and `AGENTS.md` for changes to internals, tests, tooling or workflows.
- **Settings.** Add a stable key and allowed values to an existing options page or use `ns.RegisterGroup` in an options module. Up to four categories share the space between the arrows equally, including the final page. Mark visual groups with `visual=true` for Reset appearance. Set `default` explicitly if it differs from the first value. Boolean choices render as switches. Other choices use a native dropdown. Each page reuses six rows. Run `lua5.1 tests/settings.lua` to check both settings headers, filtered navigation and clearing filters. Apply changes through `UI:SetOption` and `Store:Set`.
- **Appearance.** Use the shared widget helpers and theme roles. Keep iMessage Blue (`#007AFF`) as the default accent. Keep font licenses beside the files in `media/fonts/`. Edit `tools/icons.lua` and run `lua5.1 tools/icons.lua` to regenerate the masks in `media/textures/`. Include the generated textures with the change.
- **Fonts.** Keep the built-in `typeface` keys stable. `ns.RefreshFonts` in `ui/Widgets.lua` appends available game and optional LibSharedMedia fonts to the same field used by both settings panels and the store. Deduplicate by normalized file path, keep provider names out of translation lookups and use only discovered paths for rendering. `Core.lua` refreshes before validating a saved file choice and retries missing registrations after login. Run `lua5.1 tests/fonts.lua` for discovery, scrolling, selection, load order and fallback.
- **Launcher.** Default to Always and preserve saved modes. Right-click the floating button or its unread count to open settings. Left-click toggles the window or opens unread messages respectively. Run `lua5.1 tests/appearance.lua`. The default button uses a white `Chat.tga` over `Round.tga` in the theme accent, with the unread count at the upper right. Optional styles reuse existing masks. Keep the full-color `Logo.tga` for the AddOns list, settings, window header and New whisper panel.
- **Minimap.** `UI:UpdateMinimapIcon` in `Core.lua` registers the AddOn Compartment entry at runtime according to `showMinimapIcon`. Keep it independent of the floating button. Remove only iTell’s own entry by table identity. A TOC `AddonCompartmentFunc` would bypass the switch.
- **Whispers.** Keep `wow:` and `bn:` identities separate. Preserve surnames and hyphens. Verify Battle.net recipients against their full BattleTag before sending. Skip restricted, secret or censored messages. Submit each message once and wait for the matching `*_INFORM` event to display it. Keep the draft on immediate failure.
- **Conversation state.** Incoming whispers must preserve keyboard focus and the open conversation. Closing a tab keeps its history and session draft. Deleting a conversation clears both. Keep the `/itell` subcommands consistent with the README.
- **Update window.** Keep only `iTellLastSeenVersion` account-wide. Show the latest installed release on first login and upgrades, deferring in combat. Preserve the higher version on rollback. Keep `/itell changelog` and **Tools → Changelog** independent of chat focus, drafts and unread state. Run `lua5.1 tests/changelog.lua` and `lua5.1 tests/preferences.lua`.
- **Sidebar.** List and search open tabs from `store.tabs`, excluding requests. The minimized unread strip also includes unread history when tab restoration is disabled. Use `UI:TabButton` for both layouts so middle-click closes the clicked conversation. Run `lua5.1 tests/workspace.lua` and `lua5.1 tests/reload.lua` for closing, reopening and saved unread counts.
- **Sidebar width.** Explicit sidebar choices fit the requested width alongside at least 520 units of chat. Preserve the saved window on login, unrelated appearance changes and undo. `UI:LayoutSidebar` clears `side.limit` so the next visible `UI:RefreshSidebar` sizes the controls. Run `lua5.1 tests/customize.lua` for Layout → Back, reselecting a constrained width, undo and reload, and `lua5.1 tests/settings.lua` for resizing from the game menu.
- **Starting whispers.** `startWhispers` and `hideWhispers` default to on independently. In `ui/Contacts.lua`, use secure post-hooks on `ChatFrameUtil.ActivateChat` and the edit box’s `UpdateHeader`. Wait for the native parser, recheck focus and restrictions, and use only the resolved character or verified Battle.net target. Preserve conflicting drafts. Run `lua5.1 tests/whispers.lua` for the handoff and fallbacks.
- **WoW chat sends.** In `Core.lua`, treat an outgoing `*_INFORM` without a matching pending iTell send as a whisper from normal chat. Outside streamer mode, follow the recipient without focusing the reply box according to `followChat` (always, when open or never). A delayed iTell echo must leave the selected view alone.
- **Privacy.** Preserve the per-character `iTellDB` schema or migrate it in `ns.NewStore`. `Store:Save` runs on `PLAYER_LOGOUT`, including UI reloads. Keep drafts, numeric Battle.net routing IDs and session-only messages out of saved history. Retain the limits of 60 saved conversations and 150 lines per conversation. Use fictional data in fixtures and reports.
- **Layout.** Keep non-chat panels centered at 520 × 354 inside the resizable window. Reflow the transcript using `UI:LayoutLog` and preserve the visible message, including when the 150-line window rolls. `UI:SaveScroll` records a line reference and relative offset. Full rebuilds and live option changes must preserve unread state. A visible jump to the bottom acknowledges unread messages.
- **Events.** Match pending sends to the same identity and exact text in submission order. Keep pending data in memory only. Deletion discards pending echoes, closing preserves them without reopening the tab, and temporary privacy applies both at submission and confirmation. Filter only successfully captured public events with a usable line ID. Preserve ordinary chat for restricted, unverified and request events. Keep optional native hooks gated on their settings. A hidden incoming line skips WoW’s reply target and sound handling. Update the target and handle any eligible game cue only once across chat frames. Run `lua5.1 tests/echoes.lua` and `lua5.1 tests/sounds.lua`.
- **History.** `t.lines` and `t.eligible` share line objects. Private activity cannot evict saved lines or reorder retained conversations. Persist only whitelisted message properties. Explicit contact settings live in `iTellDB.contacts` with the associated identity even without retained messages. `iTellDB.replies`, `custom` and `size` store quick replies, custom color roles and dimensions. Only temporary mode (`Store:SetPrivate`) preserves saved history when left enabled at logout. Use `UI:Label` and `UI:Reveal` for streamer mode. Never expose private messages in previews.
- **Localization.** Widget labels and hints use English strings as keys. Add locale overrides in `ns.locales`, route dynamic UI copy through `ns.L`, preserve format specifiers and keep identifiers, player data, roster strings and search text out of translation lookups.

## Conversation and settings invariants

- `Store:UnreadLines` tracks incoming line identities for saved counts and bulk undo. Message-mode Unread filters individual lines. Preserve unresolved requests across selective deletion and reload. Never direct the last-sender shortcut to a pending request.
- `UI:RenderMessages` builds line geometry separately from the visible widget pool. Use `drawn[index]` only for rows currently rendered. Keep quoted replies anchored to a specific line. Refresh the composer on removal or eviction. Retain private provenance when restoring unconfirmed text, quoting private lines and splitting drafts. Require a separate explicit send action per part.
- Use `Store:HasDraft` for idle cleanup and lists, including pending quotes and split parts. Bookmarks persist only as `star` on eligible lines. Storage review shares the logout snapshot code. A cleanup plan captures line identities across both buffers before confirmation and batches UI updates once per affected thread.
- Keep profile notes, groups, colors, local ignore and notification choices in validated contact preferences. Settings profiles use `iTellDB.settingsProfiles` and the same allowlist as exported codes. Validate every field against known choices before applying. Keep contact data, identities, privacy settings, retention, replies and keyword phrases out of exports.
- Resolve class colors from public roster fields. For an incoming character whisper, keep only the resolved class token on the session thread. Never infer a Battle.net class from a chat GUID or save GUIDs or class data. Sidebar names honor either class color option, custom overrides, high contrast and streamer masking. In `ui/Bubbles.lua`, reserve class stripes for incoming lines. Keep selection and keyword markers in both directions. Run `lua5.1 tests/transcript.lua` for bubble markers, `lua5.1 tests/classcolors.lua` for roster changes and sender fallbacks, and `lua5.1 tests/locale.lua` for Spanish settings header widths.
- Session timers and missed counts stay in memory. Reconcile visible toasts with unread state even when throttling sound. Store keyword preferences in `iTellDB.keywords`, never in transcripts. Refresh changed roster sources only. Keep debug counters free of names and raw errors.
- New characters and appearance resets use the sidebar at 740 × 398 with a 220-unit sidebar. Keep saved layout choices and valid window dimensions. Test both layouts at 520 and 1040 units and across the 700-unit sidebar breakpoint. Select tabs explicitly in tests of tab controls. Check the independent settings surfaces, last-page restoration, typing focus, streamer masking and anonymous notification previews. Spanish navigation uses the same keys in esES and esMX with an English fallback.

## Verification

Run `sh tools/check.sh` with `lua5.1` and `luac5.1` on PATH. It checks syntax, compares the source files with the TOC, opens the referenced assets and runs the suites in separate processes. Add focused regression cases under `tests/`. For a single suite, run a command such as `lua5.1 tests/tabs.lua`. The mock client in `tests/client.lua` loads the real TOC. Extend it only for client behavior needed by a test.

The new suites cover pending and duplicate events (`echoes`), rosters and hooks (`contacts`), alerts and requests (`alerts`), saved state and malformed data (`state`), exact matches and filters (`history`), anchor rollover, link actions and measurement reuse (`transcript`), menus and XML actions (`controls`), and the full settings matrix, resize and reset (`customize`). Use `/it debug` for aggregate diagnostics without chat content.

Additional suites cover alert tools and timers (`alerttools`), message editing and selection (`composer`), sidebar, undo and privacy (`workspace`, `edges`), keyboard navigation and contact changes (`navigation`), the full 9,000-line retention window (`organize`), profiles and cleanup (`profiles`), portable settings and previews (`preferences`) and Spanish fallback (`locale`).

To refresh the six offline listing previews, run `lua5.1 tools/preview.lua` with rsvg-convert, FFmpeg, GNU base64 and Open Sans installed. Pass an existing temporary directory to compare renders before updating `docs/listing/`. The script uses the mock client and fictional data. Keep the images, alt text and controls consistent. No listing or generator files belong in a release ZIP.

For live checks, restart the client after changing the TOC, bindings, textures, file layout or bundled fonts. For Lua-only edits, use `/reload`. Check the affected behavior in game and report any checks still pending. The mock cannot verify native menu placement, font rendering, audio playback or server delivery.

1. Open `/itell options` and scroll **Appearance → Font**. Try a game font and a shared font, check the preview and transcript, then verify the choice after reload in both settings panels. Change a sound and check the launcher. Turn off **Alerts → Show minimap icon**, reload and check the AddOn Compartment. Turn it back on and verify that a single iTell entry toggles the window.
2. Right-click the launcher and unread count. Check player and Battle.net Whisper actions, `/w`, Reply, incoming sound, filtering, outgoing echoes and draft switching. Turn off **Integration → Start whispers in iTell** and send through normal chat with iTell minimized and with another tab selected. Check that the recipient opens at the sent message once and that streamer mode suppresses the switch.
3. Check history search, unread counts and saved positions. Use a test character when checking deletion or **This session**, which can clear saved history.
4. Check the resize grip, all visual previews, narrow tabs, drag ordering, wheel navigation, Find, Ctrl+C and item link insertion. At minimum width, open Notifications with a conversation active and check that Back and the overlapping squares for **Tabs and privacy** are both clickable. Resize and check that the squares stay beside the bell. Review unbound actions in Key Bindings. Test player and friend menus on a consenting contact.
5. Confirm toast placement, cooldowns, Do Not Disturb, combat summary, pending requests and streamer masking when switching views. Check normal chat fallback with optional filtering. Use only fictional test messages and a disposable character to check private mode, pending echoes, clear and delete across reloads.

6. Check the sidebar divider, minimized unread strip, avatar and class colors, native color picker, gradients, large role fonts, Ctrl + wheel, keyboard lists, quoted replies, split drafts and message selection. Verify toast actions, drag, stack, DND, favorite roster transitions and keyword sounds. Test privacy, selective cleanup, undo and settings code transfer between disposable characters.
7. After an update, check the version, date and notes on login. Close the window, reload and switch characters on the same account. Confirm it stays closed. Reopen with `/itell changelog` and **Tools → Changelog**, then check Older, Newer, text wrapping, dragging and Escape.

## Packaging and releases

Leave version increments and tags to CI. Preserve the TOC version field and the README heading format. Use `feat:` or `feat(scope):` for new features, and `!:` or a `BREAKING CHANGE:` footer for incompatible changes. Other commits produce a patch increment. Update player instructions when commands, settings or installation steps change. To build the committed version locally, run the following with Git, Lua 5.1, tar and unzip installed.

```sh
sh tools/package.sh
```

The script packages `HEAD`, verifies the licenses and versions, runs the tests against a temporary extraction and prints the ZIP path. Pass an output directory as the first argument to override the system temporary directory. Keep a single `iTell/` folder with the TOC directly inside. Exclude tests, tools, working notes, logs and player data.

`.github/workflows/ci-cd.yml` tests branch pushes, pull requests and manual builds. Each successful push to `main` uses Git Semantic Version, then `tools/prepare-release.sh` prepares a release commit and annotated tag. The workflow tests the ZIP, pushes both refs atomically and publishes a GitHub Release with the notes from `lua5.1 tools/changelog.lua latest`. Follow the run on the original source commit. Verify the published asset and matching versions in the TOC, README and changelog.

Versioning restarted at `v1.0.0` after `v2.2.2`. Keep all published tags. In the temporary build checkout, `tools/release-version.sh` gives Git Semantic Version a local `ci-v` tag for the nearest release on the first-parent history of `main`. Never publish this temporary tag. CI skips patch numbers taken by releases through `v2.2.2`. Run `bash tests/release.sh` to check the reset, subsequent releases, collisions and retries in a disposable Git repository.

`tools/curseforge.sh` runs the pinned BigWigs Packager for Forever. Keep `.pkgmeta` aligned with the files included by `tools/package.sh`. Both ZIPs include the same `CHANGELOG.md` and generated Lua notes. The upload step needs the repository variable `CF_PROJECT_ID` and secret `CF_API_KEY`. Check the logs for an explicit skip when setup is incomplete. Use the manual upload option on tagged `main` for a first upload or a retry after confirming the version is absent on CurseForge. Never commit or log a token.
