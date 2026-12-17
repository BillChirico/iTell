# iTell — Every whisper, one window

**iTell turns character and Battle.net whispers into searchable conversations in World of Warcraft Forever.** Browse chats in a sidebar or switch to tabs. Each conversation remembers your draft, unread messages and where you left off.

Three friends whisper just as the tank pulls. Your cursor stays put and your reply stays with the right person. Set a reminder for after combat, star the meeting spot or reply straight from a notification.

**Get started.** Restart WoW Forever after installing. Click the speech bubble or type `/it`, then click the pencil to start a whisper.

The **What's New** button disappears from the title bar once you view an update. Reopen the notes from the lower right of any iTell settings page. Use **Older** and **Newer** to browse past updates.

![The Midnight sidebar with class-colored character and Battle.net names, availability dots and unread counts beside a chat with Mira Vale.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/sidebar.png)

## Find your conversations

**The sidebar is the default** for characters without a saved layout and after an appearance reset. Search open chats by name or nickname. Drag the divider to give the list or the conversation more room.

**Upgrading keeps your saved layout.** Click the overlapping squares beside the bell and choose **Tabs and privacy → Show sidebar** or **Show tabs**. If the window is narrower than 700 UI units, iTell temporarily shows tabs. Widen the window to bring the sidebar back.

### Recognize friends by class

Open `/it options` and search for `class` to find both color settings.

- Turn on **Contacts → Class colors** to show class colors in the sidebar, tabs and contact picker.
- Turn on **Styling → Class-colored headers** to color conversation headers and sidebar names, even when **Class colors** is off.

For Battle.net friends, iTell uses the class of the character they’re playing in WoW. If the class is unknown, the name keeps its theme color. The dot shows availability and the highlighted row marks your open chat.

To override a friend’s class color, right-click their conversation and choose **View contact → Name color**. Streamer mode and high contrast hide both custom and class colors on names.

### Switch between chats

The sidebar above uses Midnight. Here’s the tab layout in the default iMessage Blue theme.

![iTell in iMessage Blue with a draft for Mira Vale and two unread conversations.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/whispers.png)

- **Switch quickly.** Type `/it switch`, enter a few letters and press Enter. Use `/it last` to jump back.
- **Right-click a sidebar conversation or tab** to pin it, set a nickname, choose a favorite’s whisper sound or **Open without marking read**.
- **Catch up.** Click the unread count to jump to the next conversation. A divider marks the first new whisper. Click **Latest** to catch up or right-click an incoming whisper to **Mark unread from here**. Enable **Layout → Minimized unread strip** to see who’s waiting.
- **Arrange tabs.** Show two to six at once. Drag over a page arrow to reorder across pages.
- **Close a chat.** Middle-click a sidebar row or tab to close it and keep its history and draft. Use `/it reopen` to bring it back or `/it undo` to restore the last group of tabs you closed together.
- **Finish a draft.** Open `/it drafts` to find unfinished replies, even in closed conversations. Drafts last until logout or reload.

## Start a whisper

Click the pencil to browse recent contacts, favorites, friends, Battle.net, guildmates and group members. Hover for class, level, zone and availability. Type a partial name and press **Tab** for the first suggestion, choose **Use current target** or try `/it Mira Vale`.

![The Lagoon contact picker showing five friends, their availability, classes and zones.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/new-whisper.png)

Character and Battle.net chats stay separate. iTell verifies your friend’s full BattleTag again when you send.

**Start from WoW.** Choose Whisper on a player or Battle.net friend, use Reply, or type `/w` and a full character name followed by a space. Once WoW selects a recipient, iTell opens the conversation and focuses the reply box. Under **Integration**, you can turn **Start whispers in iTell** and **Hide captured whispers in chat** on or off independently. Both default to on. Upgrading preserves saved settings.

For messages sent through WoW chat, set **Shortcuts → Follow WoW chat sends** to **When open** or **Never** to limit automatic switching after sending. Streamer mode pauses switching, chat filtering and opening new whispers from WoW.

- **Keep typing.** By default, the reply box stays focused after you send a whisper. Turn off **Chat → Keep typing after sending** to return keyboard control to the game after each send.
- **Link gear.** Click the reply box and Shift-click an item in your bags or on your character sheet. This shortcut is on by default. You can also choose **+ → Link equipped gear**.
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

Open `/it options` or **Menu → Options → AddOns → iTell**. Each window remembers its last page. Use the arrows beside the categories to browse **23 pages**, or type in **Search settings** to search all **107 settings**.

![Orchid appearance settings with What's New at the lower right beside Reset appearance.](https://raw.githubusercontent.com/BillChirico/iTell/main/docs/listing/appearance.png)

- **Review your changes.** Choose **Changed** to see settings that differ from their defaults. Combine it with a search to narrow the list. The top bar shows the match count and arrows to page through results.
- **Clear a search or reset a setting.** Click × inside the search box or press Escape there to clear both filters and return to your category. Click × beside a setting to reset only that setting.
- **Try 14 themes.** Match your class color or build a palette with hex colors. Try gradients, patterns, portraits, bubble shapes, relative timestamps or compact text. **Preview** shows a sample chat. **Tools → Undo appearance change** reverses your last visual edit.
- **Fit your screen.** Drag the lower-right corner to resize. Under **Layout**, enable edge snapping or choose a launcher icon. **Alerts → Floating button** defaults to **Always**. Right-click the button or its unread count for settings. Hide the floating button and minimap entry independently.
- **Adjust readability.** Browse game and add-on fonts for messages, names, tabs and timestamps. Try high contrast, reduced motion or Ctrl + mouse wheel to resize message text.
- **Save a profile** or try Raiding, Social, Minimal or Streaming under **Tools → Profiles**. Copy a code from **Tools → Export settings** into **Import settings** on another character. Messages, contacts, quick replies, keywords and privacy choices stay out of the code.

Ten shortcuts under **Key Bindings → iTell** start unbound. Optional integrations include player and friend menus, modifier-clicking names and Shift-clicking links into drafts.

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
| `/it changelog` | Read release notes and browse earlier versions |
| `/it reset` | Restore appearance and positions while keeping history and privacy choices |
| `/it debug` | Show diagnostic counts and flags without names or messages |

---

Created by **Bill Chirico** · [Download iTell](https://github.com/BillChirico/iTell/releases/latest) · [Installation and full guide](https://github.com/BillChirico/iTell#readme)

*These previews use fictional conversations rendered offline from iTell’s interface. Fonts and positioning may vary in game.*
