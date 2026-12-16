# iTell 1.4.0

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

1. Put `iTell.toc`, `Bindings.xml`, `src/` and `media/` directly inside `_forever_/Interface/AddOns/iTell/`. Keep their subfolders intact. If you downloaded the GitHub source ZIP, rename the extracted `iTell-main` folder to `iTell` so its name matches the TOC.
2. Restart WoW Forever after installation. Enable **iTell** in the character selection screen's AddOns list.
3. Click the floating speech bubble or type `/itell` or `/it`. The pencil opens a new conversation. Enter a full character name or use your current player target. Open chat selects the character without sending anything.
4. Type a message and press Enter or click the blue arrow. Click the clock to find saved conversations and the sliders to customize the window. Hover over the icons for tooltips.

By default, iTell leaves Blizzard's chat and reply bindings intact. The optional integrations are off until you enable them. If another messenger such as NetherChat, WIM or EnhanceQoL also opens a whisper window, turn off its messenger or set **iTell → Alerts → Open for incoming whispers** to **Never**.

## Conversations

**Whisper from WoW chat.** Send a character or Battle.net whisper in the regular chat box. As soon as WoW reports the outgoing message, iTell opens the recipient’s tab and scrolls to that message. Your drafts stay in their tabs and the reply box stays unfocused. This works even when incoming popups are off. Streamer mode prevents the automatic switch.

**Start a whisper.** Click the pencil. Choose Recent, Favorites, Friends (online), Battle.net, Guild or Group. Enter a full character name, a known friend’s full BattleTag or part of a name to find a suggestion. Press Tab to open the first suggestion, click a row to select a particular contact, or choose **Use current target**. Check the recipient before sending. Character and Battle.net conversations stay separate. iTell rechecks the full BattleTag when sending.

**Catch up.** Drag the title or floating speech bubble to move it. Click the minus sign to minimize. Click the unread count to open the next unread conversation. Scroll back without losing your place when another whisper arrives. A divider marks the first new line and the button above the messages shows how many arrived. Click it or **Latest** to catch up. Incoming whispers leave your keyboard focus and open conversation alone.

**Manage tabs.** Three tabs fit by default. Scroll the tab strip or use the arrows for more tabs. Drag tabs to reorder them within the pinned or unpinned section. A pencil marks a draft. Click the overlapping squares to the left of the bell to open **Tabs and privacy**. From there you can jump to a conversation, reopen a closed tab, mark everything read, or close other, read or unpinned tabs. These close actions clear unread counts on dismissed tabs. Drafts survive closing a tab until logout or reload.

**Right-click a tab** or click the name above the transcript. Reply, pin, favorite, set a local nickname, mute, mark read, close or change history settings. The header keeps the real recipient alongside a nickname outside streamer mode. Hover for the full name and available details. Favorites can use a different sound. Mute turns off iTell alerts while retaining unread counts. Temporary mutes last 5 minutes, 15 minutes, an hour or until logout. Middle-click closes a tab.

**Compose.** Click **+** to insert a quick reply at the cursor. **Edit replies** lets you customize eight slots. Save an empty slot to remove a reply. Right-click a message to quote it, copy visible text using Ctrl+C, or delete that line locally with confirmation. Inserting a reply, link or quote never sends it. Press Enter or click the arrow to submit one line of up to 255 bytes. Accented letters and item links can use more bytes than their visible length.

**Sending status.** An immediate failure leaves the draft editable. After submission iTell waits for the game's outgoing event before showing the message. **No echo yet** means ten seconds have passed. **Echo received** means the game emitted the outgoing event. Check normal chat for server errors. iTell never retries automatically and cannot confirm that the recipient received the whisper.

## Search and history

Click the magnifying glass to find text in the open conversation. Use the arrows or Enter and Shift+Enter to move through matching messages. A marker identifies the selected message even when it contains a clickable game link.

The clock opens **History**. Search by character name, BattleTag, nickname or message text. Switch between **Threads** for the newest matching line and match count in each conversation, and **Messages** for individual matches. Selecting an older match keeps newer offscreen messages unread. The search and page survive leaving History during this login.

- **Filters** combines character or Battle.net, incoming or outgoing, age, unread, closed, muted, favorites, requests and item links. Start a search with `on:2026-12-15 boat` to find messages from that local calendar date.
- Right-click a result for conversation options. **Delete → Confirm** in Messages removes one line. In Threads it removes the conversation, its draft and its contact preferences. **Clear messages** in the conversation menu leaves the tab, draft and preferences available.

## Notifications

Click the bell for unread conversations and message requests. Click a row to open it or use **Mark read**. Accepting a request lets that person alert you normally. Unknown senders are people outside the available social lists without a favorite, prior reply or acceptance. With **Message requests** enabled, new requests wait in Notifications without opening tabs automatically.

By default the first incoming whisper can open a minimized window outside combat. **Toasts → Show compact notifications** replaces automatic opening with clickable alerts. More whispers from one person update the count. Multiple senders share a notification that opens the bell view. Set the position, size, duration, previews and combat visibility separately.

**Notifications** can limit alerts to the first unread whisper or one per conversation every 3, 5, 10 or 30 seconds. Disable alerts while reading, silence unknown senders or turn on Do Not Disturb. Favorites can bypass Do Not Disturb and frequency limits. Muting a conversation still takes priority. Choose **Summary afterward** for one notification about unread whispers after combat. Blizzard chat and sounds have their own controls.

## Commands and keybindings

Use `/it` or `/itell` interchangeably. The eight actions in **Key Bindings → iTell** start unbound. They toggle the window, reply to the last sender, open the next unread conversation, select the next or previous tab, close the active tab, find text and start a whisper.

| Command | Action |
| --- | --- |
| `/it` or `/it toggle` | Show or minimize the window |
| `/it First Surname` or `/it Pipfin#2481` | Open a character or known Battle.net friend and focus the reply box |
| `/it new` | Choose a recipient |
| `/it reply` or `/it unread` | Reply to the latest incoming sender or open unread whispers |
| `/it next` or `/it previous` | Switch tabs |
| `/it close` or `/it reopen` | Close the visible conversation or reopen the last closed tab |
| `/it find` or `/it history` | Search this conversation or all history |
| `/it alerts` or `/it dnd` | Open Notifications or toggle Do Not Disturb |
| `/it private` | Toggle temporary private mode for new messages |
| `/it streamer` | Toggle streamer mode |
| `/it options` or `/it settings` | Open settings |
| `/it reset` | Restore visual defaults and positions, preserving history and privacy choices |
| `/it debug` | Print counts and restriction, combat and private session flags without names or text |

## Settings

Use the sliders, `/it options`, or **Menu → Options → AddOns → iTell**. The arrows beside the category names reveal additional pages. Settings apply to this character immediately. Visual pages show a sample conversation.

| Page | Controls |
| --- | --- |
| Alerts | Automatic window opening, whisper sound, combat sound, floating button, taskbar flash and minimap icon |
| Appearance | Theme, scale, font, message size, background opacity, movement lock and visual reset |
| Chat | 12-hour, 24-hour or hidden timestamps, day separators, spacing, continued typing and Enter to send |
| History | Retention, restoring tabs at login and previews |
| Window | Two to six visible tabs, compact size, border, shadow, idle fade and launcher size |
| Colors | Separate bubble, text and badge colors. Select a custom theme role, enter a six-digit hex color and click **Apply custom** |
| Privacy | Streamer mode, hiding text and optional idle tab cleanup. Active, pinned, unread and draft tabs are protected from automatic cleanup |
| Messages | Group adjacent messages from the same sender within five minutes, show sender names or available portraits, switch to compact text, adjust bubble width and corners |
| Time | Always visible, hover, after a pause or relative timestamps, day labels and item link tooltips |
| Notifications and Toasts | Alert frequency, combat summary, favorites, requests, Do Not Disturb and compact alerts |
| Contacts and Details | Name suggestions, availability, class icons and colors, level, class, zone, guild and Battle.net game where available |
| Integration | Optional chat filtering, modifier-click player links, player and friends menus, Shift-click link insertion and character social actions |

Drag the lower-right corner to resize the window independently of scale. Locking movement also hides the resize handle. Choose iMessage Blue, Lagoon, Ember, Orchid, iMessage Dark, iMessage Light, Midnight, Emerald, Crimson, Rose, Graphite, WoW Classic, Class Color or Custom.

Open **Appearance → Font** to choose Open Sans (the default), Open Sans SemiBold, Liberation Sans, Game UI or Game chat. Scroll down for fonts available through WoW and any enabled add-ons that share fonts through LibSharedMedia. The list refreshes each time you open it. Changing the font keeps your message size. If the chosen font is missing at login, iTell uses Open Sans. Bundled font licenses are in `media/fonts/`.

The floating white speech bubble defaults to **When minimized**. **Always**, **Only with unread** and **Hidden** are also available. The minimap’s AddOn Compartment entry is independent. If you hide both, type `/it`. Choosing a sound previews it. **Game sound only** disables the extra sound.

All integrations depend on available client APIs. The optional chat filter suppresses captured whisper events with usable line IDs and leaves unrecognized, restricted or unconfirmed events in the game's hands. It is inactive in streamer mode. Shift-click inserts links only while the iTell reply box has focus. The social menu can offer Invite to group, Add friend and Ignore player for characters. These actions affect the game when selected.

## Privacy and retention

**History is local and unencrypted.** At logout or UI reload, WoW saves up to 60 eligible conversations with up to 150 lines each in this character's SavedVariables. Names, BattleTags, message text and timestamps can be included. The age limit applies on save and load. The default is 30 days. Other choices include 1, 7 and 90 days and no age limit.

- **Temporary private mode** (`/it private` or **Tabs and privacy → Start private session**) keeps new messages out of saved history without deleting existing saved messages. End it manually or leave it to end on reload or logout.
- **This session** in History keeps new messages private. Leaving this option selected at logout or reload also clears previously saved message history for the character.
- **History and privacy** on a conversation offers the global setting, one day or **Never save**. Confirming Never save excludes its existing and new messages from the next save. You can also suppress previews for that person.
- **Contact preferences are separate.** Pinning, favoriting, setting a nickname, muting, accepting a request or saving a per-person preference can store that contact's name or BattleTag even when messages are excluded. Custom quick replies are saved. Drafts and numeric Battle.net routing IDs are never saved.
- **Streamer mode** masks names and BattleTags in iTell, suppresses automatic window opening and hides previews. By default it also hides conversation text and drafts until **Reveal conversation**. Switching away or minimizing hides them again. This is a display preference. It does not change history retention or mask Blizzard chat, other add-ons, chat logs or text you enter yourself.

Restricted, secret and censored whisper events are skipped. The privacy setting in effect when you submit through iTell also applies to a matching delayed echo. Closing a tab before the echo arrives keeps it closed. Deleting a conversation discards its pending echo.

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
