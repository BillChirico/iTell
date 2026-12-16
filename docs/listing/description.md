# iTell

**Manage character and Battle.net whispers in a searchable sidebar or tabs for World of Warcraft Forever.** When two friends whisper while you’re writing to Mira, your cursor stays put and your reply still goes to Mira. Switch conversations and return to the same draft and reading position.

**New in 1.5** · Reply from a notification, star a meeting spot, set a reminder for after combat or copy your settings to another character.

After installing, restart WoW Forever. Click the speech bubble or type `/it` to open iTell. Click the pencil to start a whisper.

![The Midnight sidebar with class-colored character and Battle.net names, availability dots and unread counts beside a chat with Mira Vale.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/sidebar.png)

## Find your conversations

**The sidebar is the default** for characters without a saved layout and after an appearance reset. Search pinned, favorite and recent chats by name or nickname. Drag the divider to resize the list.

Turn on **Contacts → Class colors** to see names in their class colors, including Battle.net friends playing WoW when their class is available. The dots show availability. A custom name color overrides the class color.

**Upgrading keeps your saved layout.** To switch from tabs, click the overlapping squares beside the bell and choose **Tabs and privacy → Show sidebar**. Below 700 UI units wide, iTell shows tabs until you widen the window. Choose **Show tabs** to keep them at any width.

The sidebar above uses Midnight. Here’s the tab layout in the default iMessage Blue theme.

![iTell in iMessage Blue with a draft for Mira Vale and two unread conversations.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/whispers.png)

- **Switch quickly.** Type `/it switch`, enter a few letters and press Enter. Use `/it last` to jump back.
- **Right-click a sidebar conversation or tab** to pin it, set a nickname, choose a favorite’s whisper sound or **Open without marking read**.
- **Catch up.** Click the unread count to jump to the next conversation. A divider marks the first new whisper. Click **Latest** to catch up or right-click an incoming whisper to **Mark unread from here**. Enable **Layout → Minimized unread strip** to see who’s waiting.
- **Arrange tabs.** Show two to six at once. Drag over a page arrow to reorder across pages. Middle-click to close a tab. Use `/it undo` to restore the last group of tabs you closed together.
- **Finish a draft.** Open `/it drafts` to find unfinished replies, even in closed conversations. Drafts last until logout or reload.

## Start a whisper

Click the pencil to browse recent contacts, favorites, friends, Battle.net, guildmates and group members. Hover for class, level, zone and availability. Type a partial name and press **Tab** for the first suggestion, choose **Use current target** or try `/it Mira Vale`.

![The Lagoon contact picker showing five friends, their availability, classes and zones.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/new-whisper.png)

Character and Battle.net chats stay separate. iTell verifies your friend’s full BattleTag again when you send.

**Sending from WoW chat?** By default, iTell opens the recipient’s conversation when WoW reports the outgoing whisper, without focusing iTell’s reply box. Set **Shortcuts → Follow WoW chat sends** to **When open** or **Never** to limit switching. Streamer mode prevents it.

- **Quick replies.** Click **+** to insert a reply at the cursor. Start with six and customize up to eight under **Edit replies**.
- **Quotes and selections.** Right-click a line and choose **Reply to message**. Click the quote to jump to the original or × to cancel. **Select messages** lets you copy several lines in order or delete them locally.
- **Long drafts.** Expand the editor above **+**. Over **255 bytes**, choose **Split** to keep links and accented characters intact. Review and click **Send** for each part. **Join** recombines unsent parts.

Immediate failures leave your draft editable. If **No echo yet** appears after ten seconds, check WoW chat before resending. With an empty reply box, right-click the conversation and choose **Restore unconfirmed draft**. iTell never retries automatically. **Echo received** means WoW reported the outgoing whisper. Delivery remains unconfirmed.

## Reply from a notification

Enable **Toasts → Show compact notifications** in `/it options` to keep the main window closed. A single sender’s alert offers **Reply**, **Mark read** and **Mute**. A separate reply box keeps your draft intact.

![Emerald notifications with a message request and three stacked whispers offering Reply, Mark read and Mute.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/notifications.png)

Compact alerts combine senders and hide in combat by default. Under **Toast layout → Different senders**, stack up to four. Drag to reposition and hover to pause dismissal. Try **Tabs and privacy → Notification tools → Test notification** to check placement and sound.

- **Combat.** Choose **Notifications → Combat alerts → Summary afterward** for one unread count after combat. Click the bell to see who whispered.
- **Reminders.** Right-click a conversation and choose **Remind me later** for after combat or in 5, 15, 30 or 60 minutes. Reminders end at logout or reload.
- **Quiet time.** Set **Notification tools → Do Not Disturb** for 15, 30, 60 or 120 minutes. Use **Focus** for local quiet hours, raids, dungeons and battlegrounds.
- **Keywords.** Give `invite` its own color and sound under **Notification tools → Keyword alerts**. Add up to 12 phrases. Each can bypass the alert frequency limit while respecting mutes and Do Not Disturb.

## Choose who can reach you

- **Requests.** Set **Notifications → Unknown senders → Message requests** to review new senders under the bell. Pending requests stay out of `/it reply` until you accept or answer them.
- **Contacts.** Right-click a conversation and choose **View contact** to add notes, groups, name colors or Do Not Disturb exceptions. Enable **Toast layout → Notify when favorites log in** for online alerts.
- **Mute or ignore.** **Mute for** silences alerts for 5 minutes, 15 minutes, an hour or until logout. Unread counts still update. **Ignore in iTell** skips incoming whispers from that person and leaves WoW’s ignore list alone.

## Find a message

Who suggested meeting on the boat to Booty Bay? Click the **clock** and search for `boat`. **Threads** shows the newest match and count per conversation. **Messages** opens individual matches while newer offscreen whispers stay unread.

![History in Ember showing five results for “boat,” including Finn Hollow’s invitation to meet on the boat to Booty Bay.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/history.png)

- **Search history** by name, nickname, BattleTag or text. Filter by sender type, direction, age, favorites, requests or item links. **Messages → Unread** shows only unread whispers. Choose **Filters → Jump to date** or type `on:2026-12-15 boat`.
- **Save the meeting spot.** Right-click it, choose **Star message** and find it under `/it saved`. Stars follow your history and privacy limits.
- **Search one chat.** Click the magnifying glass or type `/it find`. Use **Enter** and **Shift+Enter** to move between matches.

## Make iTell your own

Search **107 settings across 23 pages** in `/it options` or **Menu → Options → AddOns → iTell**. Choose **Changed** to review your adjustments. Click × inside the search box to clear filters or × beside a setting to reset just that one.

![Orchid appearance settings with the category bar above Search settings, Changed, Preview and Tools.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/appearance.png)

- **Try 14 themes.** Match your class color or build a palette with hex colors. Try gradients, patterns, portraits, bubble shapes, relative timestamps or compact text. **Preview** shows a sample chat. **Tools → Undo appearance change** reverses your last visual edit.
- **Fit your screen.** Drag the lower-right corner to resize. Under **Layout**, enable edge snapping or choose a launcher icon. Hide the floating button and minimap entry independently.
- **Adjust readability.** Browse game and add-on fonts for messages, names, tabs and timestamps. Try high contrast, reduced motion or Ctrl + mouse wheel to resize message text.
- **Save a profile** or try Raiding, Social, Minimal or Streaming under **Tools → Profiles**. Copy a code from **Tools → Export settings** into **Import settings** on another character. Messages, contacts, quick replies, keywords and privacy choices stay out of the code.

Ten shortcuts under **Key Bindings → iTell** start unbound. Optional integrations include player and friend menus, modifier-clicking names, Shift-clicking links into drafts and hiding duplicate whispers in Blizzard chat where supported.

Spanish clients in Spain and Mexico use translated navigation, common message actions and history labels. Other text falls back to English.

## Choose what stays private

**History is local and unencrypted.** By default, iTell keeps 30 days per character, up to 60 conversations and 150 messages each. You can change or remove the age limit. Contact preferences, names, BattleTags, notes and keyword phrases can persist separately.

- **`/it storage`** previews saved data and cleanup counts. Filter by age or direction, or choose **View contact → Clean up** for one person. Cleanup removes matching messages and stars, keeping contacts and drafts.
- **`/it private`** pauses saving new messages while preserving earlier history. Turn it off manually or let it end at logout or reload.
- **`/it streamer`** masks names and previews in iTell. By default, messages and drafts stay hidden until revealed. History settings and Blizzard chat are unaffected.
- **History and privacy** lets you hide a conversation’s previews, keep one day or exclude existing and new messages with **Never save**.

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
