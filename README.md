# iTell 1.1.0

<img align="right" src="media/Logo.png" width="96" height="96" alt="iTell logo">

[![CI/CD](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml/badge.svg?branch=main)](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml)

Created by **Bill Chirico**.

A compact whisper messenger for World of Warcraft Forever (interface 16001). Each character or Battle.net correspondent gets a tab. The default theme uses iMessage Blue (`#007AFF`) for your messages, active tabs and the send button.

[Preview conversations, history search, and themes](https://github.com/BillChirico/iTell/blob/main/docs/listing/description.md)

## Upgrading to iTell

iTell restarted its version numbers at **1.0.0** after **2.2.2**. If you already use iTell, install the latest release as usual. Your settings and history stay in place.

If you still use **Bill's Chat**, quit WoW and move the previous add-on folder out of `Interface/AddOns/` before starting iTell. Update any macros to use `/itell`.

To keep settings and history, open `_forever_/WTF/Account/<account>/<realm>/<character>/SavedVariables/` for each character. Copy the `.lua` file named after the previous add-on to `iTell.lua`. In the copy, change only the variable name before the first `= {` to `iTellDB`. Keep the original as a backup and skip any character that already has an `iTell.lua` file.

## Getting started

Download `iTell-X.Y.Z.zip` from [GitHub Releases](https://github.com/BillChirico/iTell/releases) for a tagged version or from the **Artifacts** section of a successful [GitHub Actions run](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml) for a development build. Extract it into `_forever_/Interface/AddOns/`.

1. Put `iTell.toc`, `src/` and `media/` directly inside `_forever_/Interface/AddOns/iTell/`. Keep their subfolders intact. If you downloaded the GitHub source ZIP, rename the extracted `iTell-main` folder to `iTell` so its name matches the TOC.
2. Restart WoW Forever after installation. Enable **iTell** in the character selection screen's AddOns list.
3. Click the floating speech bubble or type `/itell` or `/it`. The pencil opens a new conversation. Enter a full character name or use your current player target. Open chat selects the character without sending anything.
4. Type a message and press Enter or click the blue arrow. Click the clock to find saved conversations and the sliders to customize the window. Hover over the icons for tooltips.

The add-on leaves Blizzard's chat, reply bindings and other add-ons intact. If another messenger such as NetherChat, WIM or EnhanceQoL also opens a whisper window, turn off its messenger or set **iTell → Alerts → Open for incoming whispers** to **Never**.

## Using the window

- Drag the title or the floating button to move it. Click the minus sign to minimize. The floating button opens an unread conversation first.
- Three tabs fit at once. The side arrows page through more tabs while your reply stays addressed to the full name shown above the messages. Click the unread count to jump to an unread thread.
- **Middle-click** a tab to close it and clear its unread badge. The conversation stays in History and the draft stays available for this session.
- **Right-click** a tab to reply, mute or unmute, mark unread messages as read, or close it. Opening the menu on a background tab leaves the active conversation alone.
- New whispers never move keyboard focus or switch an open conversation. Click a tab to return to its unsent draft. The mouse wheel scrolls through messages. **Latest** returns to the bottom.
- **Mute** turns off this add-on's sound, popup and taskbar flash for one conversation. Unread counts and the game's own notifications are independent.
- **Close** removes a tab from view. Open it again from History or by whispering that person. Search matches names, BattleTags and message text. Selecting a text match scrolls to the newest matching line. **Delete** then **Confirm** removes the conversation and its draft.
- Start a Battle.net thread by sending or receiving a whisper in the game. iTell uses BattleTags to distinguish accounts and checks the current recipient again when replying. It skips unverifiable Battle.net identities and will never send their messages as character whispers.

## Commands

Use `/it` as a shortcut for any `/itell` command. For example, `/it history` opens your conversations and `/it options` opens settings.

| Command | Action |
| --- | --- |
| `/itell` | Show or minimize the window |
| `/itell First Surname` | Open a character tab and focus its reply box |
| `/itell new` | Choose a character |
| `/itell history` | Search current and saved conversations |
| `/itell options` or `/itell settings` | Open settings |
| `/itell reset` | Restore appearance, unlock movement and reset positions, preserving history and privacy settings |

## Settings and privacy

Go to **Menu → Options → AddOns → iTell** to change settings without leaving your conversation. The sliders in the iTell window and `/itell options` open the same four pages. Changes apply immediately to this character.

Click a down arrow to see all choices and the current selection. Opening a menu leaves the setting unchanged. On/off settings use switches.

| Page | Controls |
| --- | --- |
| Alerts | Set popup behavior, extra sounds, combat silence, floating button and minimap icon visibility, and taskbar flash on supported systems. |
| Appearance | Choose a theme, 80–130% scale, font, message size, background opacity and movement lock. The old 96% opacity becomes 95% on upgrade. |
| Chat | 12-hour, 24-hour or hidden times, day separators, message spacing, continued typing after sending and Enter to send. |
| History | This session, 1 day, 7 days, 30 days by default, 90 days or no age limit. Restore open tabs and show or hide previews. |

**Alerts → Show minimap icon** is on by default. Turn it off to hide iTell from the minimap’s AddOn Compartment. The floating speech bubble has its own setting. If you hide both, type `/it` to open iTell or `/it options` to bring either one back.

**Floating button** defaults to **When minimized**. Choose **Always** to keep it visible with the window open. Click the white speech bubble to toggle the window or the count at its upper right to jump to unread messages. The circle behind the bubble matches your theme. **Only with unread** and **Hidden** are also available.

**Alerts → Whisper sound** previews the sound you pick. Choose Whisper, Map ping, Bell, Battle.net, Quest complete, Epic loot, Page turn, Soft click, Ready check or Raid warning. **Game sound only** turns off the extra alert.

**Appearance → Font** changes the whole messenger. Open Sans is the default, with regular text and semibold controls. Liberation Sans, Game UI and Game chat are also available. Message size adjusts the transcript and reply box separately from labels. The bundled fonts and their SIL Open Font Licenses are in `media/fonts/`.

**History is local and unencrypted.** At logout or UI reload, WoW saves up to the 60 most recent eligible conversations and 150 messages per conversation in this character's SavedVariables. This can include names, BattleTags, message text and timestamps. Age limits apply on save and load. Drafts stay in memory only. Selecting **This session** and leaving it selected clears saved conversations when the game saves. Messages exchanged while that option is selected stay private to that session even if saving is re-enabled. Other chat add-ons and game logs have their own settings.

Chat restrictions still apply. iTell skips restricted, secret and censored events and does not replay them. Use normal game chat for anything absent from the messenger. Outgoing lines appear on the game's outgoing whisper event. A successful API call does not guarantee delivery. Check normal chat for server errors. Immediate failures leave the draft editable. A single send is limited to 255 bytes, and the add-on never retries automatically.

## Development

From the source checkout, run the offline checks with Lua 5.1 and a POSIX shell.

```sh
sh tools/check.sh
```

The checks validate Lua syntax, the TOC and bundled assets, then exercise the add-on using simulated client events and widget measurements. See `AGENTS.md` in the source checkout for the module map, development workflow and packaging instructions. The installation ZIP omits the development files.

GitHub Actions runs these checks on branch pushes, pull requests and manual builds. It also builds the ZIP from the commit and reruns the tests on an extracted copy. To reproduce the package locally, run `sh tools/package.sh` with Git, Lua 5.1, tar and unzip installed.

For a live check, verify that the add-on loads without errors, send and receive a character whisper and a Battle.net whisper, and confirm that switching tabs preserves a draft. Check the popup setting in and out of combat, follow an item link, drag the window, then reload and check the position, retention and unread count.

## Automatic releases

Each successful push to `main` uses [Git Semantic Version](https://github.com/marketplace/actions/git-semantic-version) to calculate the next version from commits since the last release. A breaking change marked with `!:` or a `BREAKING CHANGE:` footer increments the major version. A `feat:` or `feat(scope):` commit increments the minor version. Other changes increment the patch version. The largest applicable change wins.

CI keeps the releases from before the reset. If a calculated version already belongs to one of them, CI advances to the next unused patch number.

CI updates the TOC and README, tests the versioned ZIP, pushes a release commit and matching `vX.Y.Z` tag together, and publishes the ZIP to GitHub Releases. Run `git pull --ff-only` after CI finishes to bring the release commit into a local checkout.

### CurseForge publishing

The workflow runs [BigWigs Packager](https://github.com/BigWigsMods/packager) for WoW Forever and compares the packaged files against the tagged source. GitHub releases work independently of CurseForge setup.

1. Create the iTell project on CurseForge. Save its numeric project ID as the [GitHub Actions variable](https://github.com/BillChirico/iTell/settings/variables/actions) `CF_PROJECT_ID`.
2. Generate a [CurseForge upload token](https://authors.curseforge.com/#/settings/api-tokens) and store it as the [GitHub Actions secret](https://github.com/BillChirico/iTell/settings/secrets/actions) `CF_API_KEY`. Keep it out of the repository.
3. Future releases upload automatically. To upload the current release once, open [CI/CD](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml), select **Run workflow** on `main`, and check **Upload the current tagged main version to CurseForge**. This reuses the existing version. Leave the box unchecked for a test build.
