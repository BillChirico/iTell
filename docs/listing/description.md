# iTell

**Manage character and Battle.net whispers in one resizable window for World of Warcraft Forever.**

You’re halfway through a reply to Mira when two more friends whisper. Your cursor stays put and your reply still goes to Mira. Switch tabs and come back to the same draft and the same line you were reading.

Click the floating speech bubble or type `/it` to get started.

![iTell in iMessage Blue with a draft for Mira Vale and two unread conversations.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/whispers.png)

## Keep important conversations close

Prefer a list beside your messages? Click the overlapping squares beside the bell and choose **Show sidebar**. Search pinned, favorite and recent chats, drag the divider to adjust the width, or shrink the window to return to tabs.

![The Midnight sidebar showing pinned, favorite and recent conversations beside a dungeon chat with Mira Vale.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/sidebar.png)

- **Right-click a tab** to pin it, set a nickname, or add a favorite with a custom whisper sound.
- **Drag tabs** to reorder them. Show two to six at a time and scroll the tab bar for more.
- **Click the unread count** to see who’s waiting. A divider marks new whispers while you scroll back. Click the new message count or **Latest** to catch up.
- **Middle-click** to close a tab. A pencil marks a draft. Use `/it reopen` to finish it before logout or reload.

Use **Tabs and privacy** to mark everything read, find unfinished drafts or undo a group of closed tabs. Open **View contact** to add a note, choose a group or set personal alert preferences. Optional cleanup skips active, pinned, and unread tabs and any tab with a draft.

## Start a whisper and reply faster

Click the pencil to browse recent contacts, favorites, friends, Battle.net, guildmates, and your party or raid. Type part of a name and press **Tab** for the first suggestion, or choose **Use current target**. Hover for available details like class, level, zone, and online status.

![The Lagoon contact picker showing five friends, their availability, classes and zones.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/new-whisper.png)

Try `/it Mira Vale` or enter a friend’s full BattleTag. iTell keeps character and Battle.net tabs separate and checks the BattleTag again when you send.

- Save up to eight quick replies. Click **+** to insert one and edit it before sending.
- Right-click a message to reply with a quote, star it, mark it unread or select several lines to copy or delete locally.
- Expand the editor for longer drafts. **Split** keeps links and accented characters together and lets you review and send each part separately.
- A counter tracks the **255-byte limit**. Immediate send failures leave your draft editable. **Echo received** means the game reported the outgoing whisper. It doesn’t guarantee delivery.

## Catch up after combat

Reply from a compact alert, mark the conversation read or mute it without opening the main window. Stack alerts from different people, drag them into place and hover to pause the timer.

![Emerald notifications with a message request and three stacked whispers offering Reply, Mark read and Mute.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/notifications.png)

Choose **Notifications → Combat alerts → Summary afterward** for a single reminder about unread whispers when combat ends. Click the **bell** to review unread whispers. Set **Unknown senders** to **Message requests** to keep new requests out of your tabs until you open or accept them.

- Enable **Toasts → Show compact notifications** for clickable alerts that leave the main window closed. Choose their position, size, duration, and previews.
- Set **Remind me later** on a conversation. Get a nudge after combat or in 5, 15, 30 or 60 minutes during this login.
- Use **Notification tools** to highlight phrases like `invite`, choose a sound or start timed Do Not Disturb. **Focus** can quiet alerts during raids, dungeons, battlegrounds and scheduled hours.
- **Alert frequency** lets you hear just the first unread whisper or set a cooldown per conversation.
- **Mute** one person for 5 minutes, 15 minutes, an hour, or until logout. Use `/it dnd` for Do Not Disturb and optionally let favorites through.

## Find the message you remember

Who said they’d meet you on the boat to Booty Bay? Click the **clock** and search for `boat`. **Threads** shows the newest match and a count for each conversation. Switch to **Messages** to open the exact line you want. Newer whispers further down stay unread until you catch up.

![History in Ember showing five results for “boat,” including Finn Hollow’s invitation to meet on the boat to Booty Bay.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/history.png)

Search by name, nickname, BattleTag, or message text. Filter by sender type, direction, age, favorites, unread status, or item links. Try `on:2026-12-15 boat` to search one day.

Open `/it saved` to revisit starred messages or `/it drafts` to finish a reply. Stars follow your normal history limits.

Already in the right tab? Click the **magnifying glass** or type `/it find`. Press **Enter** or **Shift+Enter** to move between matches.

## Make iTell your own

Open `/it options` or **Menu → Options → AddOns → iTell**. Search **107 settings across 23 pages**. Choose **Changed** to review your adjustments or **Preview** to try a look on a sample conversation.

![Orchid appearance settings with controls for window size, font, message size, opacity, and movement.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/appearance.png)

- **Preview 14 themes.** Keep iMessage Blue, try Midnight, match your class color, or build a palette with hex colors.
- **Fit your screen.** Drag the lower-right corner to resize. Adjust fonts, scale, opacity, and idle fading. Hide the floating button and minimap entry independently.
- **Style your messages.** Customize bubbles, group replies, show portraits and relative timestamps, or switch to compact left-aligned text.
- **Browse fonts** from the game and other add-ons. Choose separate faces and sizes for messages, contact names, tabs and timestamps.
- **Save a profile** or choose Raiding, Social, Minimal or Streaming under **Tools → Profiles**. Copy appearance and selected settings to another character with an export code. Messages, contacts and privacy choices stay out of the code.
- **Improve readability** with high contrast, reduced motion, different bubble shapes or Ctrl + mouse wheel to adjust message size.

Ten shortcuts under **Key Bindings → iTell** start unbound. Optional integrations include player and friend menus, modifier-clicking names, Shift-clicking links into drafts, and hiding duplicate whispers in Blizzard chat where supported.

## Choose what stays private

**History is local and unencrypted.** The default is 30 days per character, with up to 60 conversations and 150 messages each. You can change or remove the age limit. Drafts stay in memory only. Use `/it storage` to review what will be saved or clean up selected messages. Contact notes and custom keyword phrases can be saved independently of your chat history.

- **`/it private`** pauses saving new messages while preserving earlier history. Toggle it off or let it end at logout or reload.
- **`/it streamer`** masks names and previews in iTell. By default, messages and drafts stay hidden until you reveal them. History settings and Blizzard chat are unaffected.
- **History and privacy** on a tab lets you hide previews, keep one day, or exclude existing and new messages with **Never save**. Contact preferences can still store a name or BattleTag.

> **This session** keeps new whispers out of saved history. Leaving it selected at logout or reload **clears previously saved message history** for that character.

## Quick commands

Every command works with both `/it` and `/itell`.

| Command | What it does |
| --- | --- |
| `/it` | Open or minimize iTell |
| `/it new` | Choose a recipient |
| `/it reply` · `/it unread` | Reply to the last eligible sender or jump to unread whispers |
| `/it switch` · `/it last` | Find a conversation or switch back to the previous one |
| `/it saved` · `/it drafts` | View starred messages or unfinished replies |
| `/it profile` · `/it ignored` | Review a contact or manage locally ignored senders |
| `/it storage` | Review saved data and cleanup options |
| `/it undo` | Restore the last batch of closed tabs |
| `/it next` · `/it previous` | Switch tabs |
| `/it close` · `/it reopen` | Close the current tab or restore the last closed tab |
| `/it find` · `/it history` | Search the open conversation or all history |
| `/it alerts` · `/it dnd` | Review notifications or toggle Do Not Disturb |
| `/it private` · `/it streamer` | Toggle temporary private mode or streamer mode |
| `/it options` | Customize iTell |
| `/it reset` | Restore appearance and positions while keeping history and privacy choices |
| `/it debug` | Show diagnostic counts and flags without names or messages |

---

Created by **Bill Chirico** · [Download iTell](https://github.com/BillChirico/iTell/releases/latest) · [Installation and full guide](https://github.com/BillChirico/iTell#readme)

*These previews use fictional conversations rendered offline from iTell’s interface. Fonts and positioning may vary in game.*
