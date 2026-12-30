# iTell 1.30.0

<img align="right" src="media/Logo.png" width="96" height="96" alt="iTell logo">

[![CI/CD](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml/badge.svg?branch=main)](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml)

Created by **Bill Chirico**.

iTell is a messenger for World of Warcraft Forever (interface 16001). Use [Party, Raid, Instance and Guild](#party-raid-instance-and-guild) alongside character whispers, Battle.net conversations and permanent [group chats](#group-chats). Switch chats from the sidebar or keep two conversations open in Split view. The default theme uses iMessage Blue (`#007AFF`) for your messages, active tabs and the send button.

Take the [One Inbox tour](docs/listing/description.md) to [watch typing indicators and reactions](docs/listing/description.md#shared-reactions-and-typing-indicators), search past conversations and preview a theme. You can also see [a group chat](docs/listing/friday-night.png) and [replies from alerts](docs/listing/notifications.png).

## Getting started

Download `iTell-X.Y.Z.zip` from [GitHub Releases](https://github.com/BillChirico/iTell/releases) for a tagged version or from the **Artifacts** section of a successful [GitHub Actions run](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml) for a development build. Extract it into `_forever_/Interface/AddOns/`.

1. Put `iTell.toc`, `Bindings.xml`, `src/` and `media/` directly inside `_forever_/Interface/AddOns/iTell/`. Keep their subfolders intact. If you downloaded the GitHub source ZIP, rename the extracted `iTell-main` folder to `iTell` so its name matches the TOC.
2. Restart WoW Forever after installation. Enable **iTell** in the character selection screen's AddOns list.
3. Left-click the floating speech bubble or type `/itell` or `/it` to open iTell. Right-click the bubble to open settings. The pencil lets you choose a recipient by name or use your current player target.
4. Type a message and press Enter or click the blue arrow. Click the clock to find saved conversations and the sliders to customize the window. Hover over the icons for tooltips.

By default, iTell opens new whispers and hides captured incoming and outgoing whispers in WoW chat. You can change each behavior separately under **WoW integration → Whispers**. Upgrading keeps your character’s floating button and chat visibility settings. If another messenger such as NetherChat, WIM or EnhanceQoL also opens a whisper window, disable its messenger or turn off the overlapping options in iTell.

## What's new

After an update, **What's New** shows every release since the last version you viewed on your WoW account. The newest release comes first, with each version's date and changes grouped together. Scroll with the mouse wheel or drag the scrollbar to read longer timelines. On a fresh install, you'll see just the current release.

The window opens once per update on each account, about a second after the game interface appears on login or `/reload`. If you're in combat, it waits until combat ends.

The **What's New** button in the title bar disappears as soon as you view the latest notes, including when they open automatically. It stays hidden across reloads and characters until the next update.

To read the notes again, click **What's New** on any iTell settings page. This works in both `/it options` and **Menu → Options → AddOns → iTell**. You can also type `/itell changelog`.

**Older** starts with the release just before the timeline. Use **Newer** to return. Reopening the window in the same session keeps the updates together. After a reload or character switch, you can browse individual releases or read the [full changelog](CHANGELOG.md). Click **Done** to close the notes and leave your conversation in place.

## Party, Raid, Instance and Guild

Open `/it` and choose **Party**, **Raid**, **Instance** or **Guild** above your conversations. Channels appear when you join and disappear when you leave. Each button has its own unread count and draft indicator. Click a conversation or **Whispers** to return to private messages. The slim rail shows a speech bubble when you have channels. In tab view or a narrow window, use the overlapping squares beside the bell to choose a channel.

**Whisper a player.** Left-click their name above a channel message to open their conversation and focus the whisper box. Any existing whisper draft is ready to edit. Your channel draft stays in its own chat. In Split view the whisper opens on the right while the channel stays on the left. Clicking a name never sends a message.

**Check the destination beside the reply box.** Party goes to your regular party or your subgroup in a raid. Raid goes to the whole raid. Guild goes to guild chat. These use WoW’s own channels, so other players can participate without iTell. If you leave the channel you’re viewing, iTell returns to whispers in single view. Messages also remain in normal WoW chat. Channel traffic leaves whisper alerts and the floating unread count alone.

**Instance** appears only when WoW puts you in a separate instance group with its own `/i` chat. Entering a dungeon with a regular party can leave Party as your only group channel. If you have both, use the portal icon for Instance. Leaving the instance group clears its messages and draft while keeping your regular party conversation intact.

**Inside an instance.** When WoW restricts add-on chat, the channel header says **WoW chat**. iTell shows recent messages for that channel from your regular WoW chat windows. Keep the channel enabled in at least one WoW chat tab. After a reload the view starts with new messages. Scroll up to read earlier lines and click **Latest** to catch up. Protected messages stay out of iTell’s history and unread counts.

Click **Open WoW chat** to open the game’s editor with the channel command. You type and send the reply yourself. You can also use `/p`, `/raid`, `/i` or `/g` directly. When the restriction ends, iTell restores the regular conversation and any draft for the same audience.

In the **WoW chat** view, clicking a player link opens the game’s whisper editor when WoW makes the link available to iTell. Finish any message already in the game’s editor first. If a name is protected, click it in WoW’s regular chat window.

If a new line appears in WoW but the channel stays empty, run `/it debug` with that channel open. **Tracked** counts public line numbers for this session and audience. **Matched** counts rows in the current view that iTell could display from WoW chat. Neither count includes names or message contents.

**Split view** keeps a channel on the left and a conversation or the New whisper picker on the right. Choose **Tabs and privacy → Show split view** or **Window & layout → Layout → Conversation list → Split view**. Switch channels on the left and whispers on the right. Each has its own draft, reading position and send button. If you leave the selected channel, another available channel takes its place. With no channels, whispers use the full window until you join one. Below 820 UI units wide, iTell shows one conversation at a time. Widen the window to restore both panes.

**Session privacy.** Each native channel keeps up to 150 messages in memory. Reloading or logging out clears channel messages, drafts and unread counts. Leaving a group, changing raid subgroups or changing guilds clears the affected conversation. Streamer mode and chat restrictions pause channel capture and sending in iTell. These settings do not hide the game’s own chat.

## Group chats

Keep a named conversation with up to ten players, including yourself. Everyone needs a compatible version of iTell on WoW Forever. You can be in different parties, leave a raid or log out without losing your membership. Members can talk while the owner is offline.

1. Click the pencil and choose **Group chats**, or type `/it groups`. Choose **Characters** (the default) or **Battle.net**, enter a name of up to 48 bytes and click **Create group**. Each group uses one type of membership.
2. Pick a contact or type their full character name or BattleTag, including the digits after #. Check the recipient and click **Invite**. Repeat for each player. The **Invite to group** command in a character's whisper menu still sends a WoW party invitation.
3. Click the invitation alert or open the bell and choose **Review**. You can also use the badge on the pencil or type `/it groups`. Check the group name and inviter, then choose **Accept** or **Decline**. Both players should stay online until the new member appears. Pending invites expire after two minutes or a reload.
4. Choose **Open chat**. Look for **Group** or **Battle.net group** in the header before sending. Incoming messages show the author's name. Click the header or right-click the sidebar row or tab and choose **Group info** to see the members. The owner can invite players and use **Rename** to change the shared name. **Nickname** only changes your own label.

**Battle.net groups.** Members see each other's full BattleTags. Everyone should be Battle.net friends with one another because iTell sends messages and reactions directly between each pair. These chats are available inside iTell only.

**Switching characters.** Type `/it groups` on any character on the same WoW account and installation. Battle.net group membership, ownership, saved messages, reactions, stars and unread counts carry over at logout or UI reload. Each character keeps its own tabs, nicknames, pins and mute settings. Whispers and character groups also stay with that character.

**Upgrading existing groups.** Restart WoW after updating. Log in and out once on each character that has Battle.net groups to import them. If two characters have old copies of the same group, log in first on the one whose history you want to keep. Once a group is shared, older copies cannot replace its history or undo changes.

**Unavailable** in a Battle.net roster means iTell couldn't verify an active WoW Forever session for that friend. Check the BattleTag, friendship and online status. For a new invitation, the person you're inviting needs one identifiable Forever session. If the inviter has several sessions open, iTell can reply to the one that sent the invitation. Both players need compatible copies of iTell.

**Changing your BattleTag.** Leave your groups before changing your tag so the other members get the update and ownership can transfer. If you've already changed your tag, **Leave group chat** removes only your local copy. Ask the owner to invite your new tag.

**Check an invitation.** In **Group info**, **Invitation received** means the other player's iTell has the invite. The player still needs to accept. iTell retries once after three seconds without a receipt. Older versions can still accept character invitations without sending a receipt.

If **Invitation unconfirmed** appears after ten seconds, the group owner has two choices beside the player's name.

- **Retry** sends the same invitation again and restarts the delivery check. If the player already has the invitation, iTell keeps a single prompt.
- **Remove** cancels the invitation and frees the spot immediately, even if the player is offline. You can invite them again from the contact picker. A fresh Battle.net invitation from the same owner replaces an older prompt after a character switch or missed cancellation. The player must accept the new invitation.

**If the invite is missing from `/it groups`**, check that both players are online, out of streamer mode and able to chat. Run `/it debug` on both clients before and after one attempt. The **Battle.net invites** counts reset on reload. **Queued** includes retries. On the recipient, **seen** counts incoming invitation packets, **verified** counts those matched to a friend and game session, **stored** counts new prompts and **receipts sent** counts replies. **Confirmed** on the inviter means a receipt or acceptance matched the active invitation. These counts contain no names, BattleTags, routing IDs or chat text.

**React together.** Right-click a message and choose **React**, or click an existing reaction badge. The number counts people who chose that icon. Hover to see their names. Choose a different icon to change your reaction or click yours again to remove it. Online members with the message and **WoW integration → Whispers → Message reactions** enabled can see changes even when the author is offline. Once the author leaves a Battle.net group, reactions on their messages are read-only to protect their BattleTag.

**Delivery is live.** Send plain text and item links up to 255 bytes per message. iTell sends group messages directly to participating players through the add-on channel. Your ordinary whispers stay separate. **Unconfirmed** means at least one member hasn't confirmed the latest message within ten seconds. Sending again can create duplicates. There is no offline delivery or history download. Streamer mode and chat restrictions pause group communication. Roster updates can take time when members are offline. Check again when the owner and affected players are online together.

**Close, clear or leave.** Closing a tab hides it until a new message arrives or you reopen it from `/it groups`. Use **Mute** to silence alerts. **Clear** in History removes local messages and keeps membership. To leave, choose **Group info → Leave group chat** and confirm. This removes your local history and draft. For Battle.net groups, clearing messages and leaving apply to all your characters. Other players keep their own copies. If the owner leaves, ownership passes to the first remaining character name or BattleTag in alphabetical order. Returning requires a fresh invitation.

## Conversations

**Find a conversation.** The sidebar is the default for characters without a saved layout and after an appearance reset. Use **All**, **Unread** or **Drafts** below the search box. The filter icon also offers **Favorites** and **Needs a reply**. Search by name or nickname. Searches and filters include chats in collapsed sections. Use Up and Down to select a match and Enter to open it. Escape or × clears the search.

**Pin shelf.** Right-click a conversation to pin it or add it to favorites. [Pins & favorites](docs/listing/sidebar.png) shows three chats at a time, with pins first. A pinned favorite appears once. Use the arrows beside the heading or scroll over a tile to see more. Drag a pin onto another pin to reorder them. The shelf stays in place while you scroll **Conversations** below it. Click either heading to collapse or expand it.

**Slim rail.** Click the split pane immediately left of **Tabs and privacy** to [collapse the sidebar to avatars](docs/listing/slim-rail.png). Click it again to restore your sidebar width, search and filters. The rail shows all open chats. Click the envelope to toggle unread chats or the magnifying glass to expand and search. Hover over an avatar to see the full name and any permitted message preview. Each character remembers the choice under **Window & layout → Sidebar → Slim rail**.

**Avatars and indicators.** The sidebar uses portraits for matching targets or party members when available, then class icons or initials. Choose **Initials** or **Class icons** under **Contacts → Display → Avatars** to change this. **Off** hides avatars in the transcript. The shelf and rail keep their icons. Group chats use a group icon. A pencil marks an unfinished reply, a star marks a favorite and a muted speaker marks a silenced chat. Hover over a chat and click × to close it. Your own previews start with **You**. Under **Window & layout → Sidebar**, enable **Compact sidebar rows** to hide list previews or turn off **Relative sidebar times** to show clock times.

**Conversation folders.** Right-click a conversation and choose **Move to folder → New folder**. Choose an existing folder from the same menu or drag a sidebar chat onto a folder in the list that appears beside it. Each contact has one folder, shared with **View contact → Assign group**. Existing groups already appear as folders.

Click the folder beside **Search chats** or type `/it folders` to see unread counts, rename a folder, set its color or mute alerts for its members. **Filter sidebar** expands the list and limits open chats to that folder. Choose **All folders** to clear it. **View history** also finds closed chats. Removing a folder keeps its conversations and drafts. Folder names, membership, colors and mute choices are saved per character, independently of message history. Streamer mode hides folders and clears the folder filter.

**Resize the sidebar.** Drag the divider or choose **Window & layout → Layout → Sidebar width** (180–280) and click **Back**. A narrower sidebar gives more room to messages. The window widens only when needed to keep 520 units for chat. If you shrank the window by hand, you can select the same width again to restore the full sidebar.

**Close a conversation.** Middle-click a sidebar row or tab, right-click and choose **Close tab**, or click **Close** above the messages. Closing removes the conversation from both layouts and keeps its history, pin, favorite and current draft. Use `/it reopen` to bring back the last one you closed. A new whisper also brings the conversation back.

**Switch layouts.** Upgrading keeps your saved layout. Click the overlapping squares beside the bell and choose **Show sidebar**, **Show tabs** or **Show split view**. The menu offers the other layouts. Below 700 UI units wide the sidebar gives way to tabs until you widen the window.

**Class colors.** Turn on **Contacts → Display → Class colors** to color names in the sidebar, tabs and contact picker. **Contacts → Display → Class-colored headers** also colors sidebar names and adds a thin class-colored stripe to incoming messages only. The selected row keeps its highlight and the dot still shows availability. Battle.net names follow the friend’s current WoW character when that information is available. Names use the theme color when the class is unknown. A custom **View contact → Name color** takes priority. Streamer mode and high contrast suppress these name colors.

**Switch conversations.** Use `/it switch`, type a few letters and press Enter to open a matching conversation. `/it last` switches back. In the contact, history or notification search box, use Up and Down to select a row and Enter to open it. **Chat & replies → Replies** controls arrow navigation.

**Start from WoW.** Choose **Whisper** on a player or Battle.net friend, use Reply, or type `/w First Surname ` with a space after the name. Once WoW resolves the recipient, iTell opens the conversation and focuses the reply box. Review the draft and press Enter or click Send. Turn off **WoW integration → Whispers → Start whispers in iTell** to keep typing in WoW chat.

**Send from WoW chat.** For a whisper sent through regular chat, **WoW integration → Whispers → Follow WoW chat sends** controls whether iTell switches to the recipient after WoW reports the send. The default is **Always**. Choose **When open** or **Never** to limit switching. This leaves your draft intact and the reply box unfocused.

**Start a whisper.** Click the pencil. Choose Recent, Favorites, Friends (online), Battle.net, Guild or Group. Enter a full character name, a known friend’s full BattleTag or part of a name to find a suggestion. Press Tab to open the first suggestion, click a row to select a particular contact, or choose **Use current target**. Check the recipient before sending. Character and Battle.net conversations stay separate. iTell rechecks the full BattleTag when sending.

**Move the window.** Left-drag anywhere on the top toolbar, including its buttons. Click the minus sign to minimize. Drag the floating speech bubble separately to move it. To keep both in place, turn on **Window & layout → Layout → Lock window and button**.

**Keep a conversation open.** Right-click a sidebar row or tab and choose **Open in separate window**, or use `/it popout` for the current chat. Drag its title bar to move it and the lower-right corner to resize it. The minus sign collapses the window to its title, the overlapping squares dock it in iTell and × closes only the separate view. Under **Window & layout → Sidebar → Separate windows**, choose a limit of one to four windows. The default is three. iTell remembers the size and position of each window slot between sessions.

**Compact messenger.** Choose **Compact messenger** from the same menu or type `/it compact` to hide the main window and chat in a small, plain-text window. Click the name to switch among open conversations. Use the overlapping squares or type `/it compact` again to return to the full conversation.

Both views share the conversation's draft and history. Shift-click gear into the focused reply box. Use **Continue in iTell** to review a quoted or split reply. Sending a draft over 255 bytes opens the full composer for splitting. While a separate or compact window is open, incoming whispers leave the main window minimized. Streamer mode closes these extra windows and keeps your drafts.

**Catch up.** Click the unread count or type `/it unread` to cycle through unread conversations, even when a long chat still has unread messages. Scroll back without losing your place when another whisper arrives. A divider marks the first new line and the button above the messages shows how many arrived. Click it or **Latest** to catch up. Incoming whispers leave your keyboard focus and open conversation alone.

**Manage tabs.** In tab view, three tabs appear at a time by default. Scroll the tab strip or use the arrows for more tabs. Drag tabs to reorder them within the pinned or unpinned section. A pencil marks a draft. In either layout, click the overlapping squares to the left of the bell to open **Tabs and privacy**. From there you can jump to a conversation, reopen a closed tab, mark everything read, or close other, read or unpinned tabs. These close actions clear unread counts on dismissed tabs. To leave unread chats open, turn on **Window & layout → Sidebar → Keep unread tabs on bulk close**. Drafts survive closing a tab until logout or reload.

Hover over a page arrow while dragging a tab to move between pages. Pinned tabs stay in their section. Use `/it undo` to reopen the most recent batch of manually closed tabs. Use `/it drafts` to find unfinished messages, including closed conversations. **Discard → Confirm** removes only the unfinished reply. Drafts, quoted replies and unsent parts stay in memory until logout or reload.

**Right-click a sidebar conversation or tab**, or click the name above the transcript. Reply, pin, favorite, set a local nickname, mute, mark read, close or change history settings. The header keeps the real recipient alongside a nickname outside streamer mode. Hover for the full name and available details. Favorites can use a different sound. Mute turns off iTell alerts while retaining unread counts. Temporary mutes last 5 minutes, 15 minutes, an hour or until logout.

**Invite to group.** Right-click a character in the sidebar or on a tab and choose **Invite to group** below **Reply**. You can invite someone without switching chats or marking their messages as read. To hide the action, turn off **Contacts → Actions → Show group invite option**. It stays hidden for Battle.net conversations, in streamer mode and while chat is restricted.

**View contact** opens a profile with available roster details, last message time, message count, local notes, a group name, a hex name color and alert preferences. Cycle between default, quiet and priority alerts. Priority bypasses frequency limits. **Bypass DND** is separate. **Ignore in iTell** skips future incoming whispers from this contact in iTell. Blizzard chat keeps its own rules. Turn on **Contacts → Actions → Friend and ignore actions** for the game’s **Add friend** and **Ignore player** options. Find recent and frequent contacts, named groups and ignored contacts under **Tabs and privacy → Contacts**. Frequent contacts are ranked by messages currently in history.

**Compose.** Click **+** to insert a quick reply at the cursor. The menu shows the first eight slots, any categories, recent replies and the preferred reply for this contact. Right-click a message to quote it, copy visible text using Ctrl+C, or delete that line locally with confirmation. Inserting a reply, link or quote never sends it. Press Enter or click the arrow to send one line.

**Quick replies.** Open **+ → Manage replies** or type `/it replies`. Start with eight built-in replies and keep up to 24 per character. Search by text, name or category. Drag a reply onto another to reorder them. Under **Edit**, change the text, name or category, or choose **Prefer for this contact**. Save blank text to remove a reply. You can also right-click a non-private outgoing message and choose **Save as quick reply**.

In the main reply box, type a shortcut such as `/invite` and press **Tab**. You can also click **+**, use a position such as `/1` and Tab, or type `/it quick invite` in WoW chat. iTell fills in the fields when you insert the reply. Review the draft before sending.

| Shortcut | Built-in reply |
| --- | --- |
| `/omw` | On my way, {name}! |
| `/sec` | Give me a minute, {name}. |
| `/busy` | I'm busy in {zone}. I'll whisper you later. |
| `/invite` | Level {level} {class} here. Can I get an invite? |
| `/price` | How much are you asking, {name}? |
| `/thanks` | Thanks, {name}! |
| `/loc` | I'm in {zone} at {coords}. |
| `/group` | We're at {group}. Want to join? |

Your custom names take priority. Editing or clearing a built-in reply removes its preset shortcut. Give your edited reply a name to use it with Tab. Reordering changes the numbers and keeps shortcuts with their replies.

- `{name}` uses the recipient’s name. `{player}`, `{class}` and `{level}` describe your character. `{target}` uses your current target.
- `{zone}`, `{subzone}` and `{coords}` use your location. `{group}` gives the group size and capacity. `{time}` uses the local 24-hour clock.
- If a required value is unavailable, iTell keeps your draft and identifies the missing field.

The counter in the reply box and notification quick replies shows how many of the 255 available bytes you've used. An empty draft reads **0 / 255**. Accented letters and item links can use more bytes than their visible length.

**Keep typing after sending.** The reply box stays focused by default so you can type your next message right away. When upgrading from v1.9.1 or earlier, iTell turns this on once per character, even if you previously turned it off. To release keyboard focus after each send, turn off **Chat & replies → Replies → Keep typing after sending**. iTell remembers your choice.

**Link gear.** Click **+ → Link equipped gear** and choose an item to insert its full link at the cursor. Hover over an item to check its tooltip. You can add text before sending.

To link an item from your bags or character sheet, click the reply box and Shift-click the item. If you changed WoW’s chat-link modifier, use that key instead.

**Shift-click to insert links** is on by default. When upgrading from v1.9.0 or earlier, iTell turns it on once per character, even if it was off. You can turn it off again under **+** or **WoW integration → Links & menus**. iTell remembers your choice, and the equipped gear menu still works.

**Copy a link.** Click a web address in a whisper and press **Ctrl+C**. To copy a WoW link, right-click the message, choose **Copy link**, then press **Ctrl+C**. The menu also works for web addresses. If the message has several links, choose one in message order. Press **Esc** to close the copy field. Your draft stays in place, and iTell never opens a website.

**Browse shared links.** Right-click a conversation and choose **Shared links** or type `/it links` to browse across conversations. Search by website or item name. Choose **Items**, **Websites** or **Other** for other WoW links. Click **Both ways** to cycle through incoming and outgoing links. **Unique** groups exact repeats under their newest occurrence and keeps different enchantments separate. Turn it off to see each occurrence.

Hover over an item for its tooltip. Click a row to jump to the message, or choose **Copy** and press **Ctrl+C**. **Insert** adds the link to that conversation's draft. In the global browser it uses the conversation you had selected, falling back to the source if none was selected. Hover over **Insert** to check the recipient. You still choose when to send. The browser uses the same preview settings as History and excludes private messages, ignored contacts and pending requests.

**Long drafts.** Expand the reply box with the chevron above **+** or enable **Chat & replies → Replies → Expand longer drafts**. For a draft over 255 bytes, choose **Split**, review and edit the first part, then click its numbered **Send** button. Each part requires a separate click. **Join** recombines unsent parts. Splitting keeps UTF-8 characters and item links together. Shorten a link or other block that cannot fit in one whisper.

**Message actions.** Right-click a message and choose **Reply to message** for a short, plain-text quote above the draft. Click the preview to jump to the original or × to cancel. The quote counts toward the byte limit. **Quote message** inserts the text directly. Choose **Select messages**, click the lines you want, then copy them in order or confirm their local deletion.

**Double-click a message** to start a quoted reply while keeping your draft. Under **Chat & replies → Messages → Double-click a message**, choose **React** to open the reaction picker on supported messages, toggle a star, insert a quote, copy the message, mark incoming messages unread from that point, select messages or choose **Off**. A double-click in a separate or compact window opens the action in the main conversation. Links keep their usual click behavior.

**Typing indicators.** After your first whisper, a **Typing…** bubble appears above the reply box while the other player types in iTell. Smaller dots in the sidebar show who’s typing in other open conversations. The dots clear when the player sends, erases the draft, leaves the reply box or pauses for four seconds. Turn off **Appearance → Background → Animate changes** for stationary dots.

Both players need compatible versions of iTell and the conversation open in their chat lists. Battle.net requires one identifiable online WoW Forever session for the friend. Under **WoW integration → Whispers**, **Show typing indicators** and **Share my typing status** are both on by default. You can turn off either one independently of the other and of message reactions.

iTell checks for support with a direct add-on message when you start typing. This can tell the recipient you use iTell. Status updates contain no draft text, length or keystrokes. They stay out of history, unread counts and alerts. Typing in regular WoW chat, restoring a draft and inserting a link through iTell do not start an indicator. Streamer mode, pending requests, ignored contacts and restricted chat block typing indicators. Private drafts, including **Never save**, **This session** and `/it private`, also pause outgoing status.

**Shared reactions.** Right-click a whisper or group message and choose **React**. Pick Love, Like, Dislike, Laugh, Wow, Sad, Fire or Eggplant 🍆. Each person can leave one reaction per message. Choose a different icon to change yours or the same icon to remove it. Hover over a badge to see who reacted. Older versions of iTell can't display Eggplant.

Once iTell recognizes another reaction user, **React** is available throughout that conversation, including on older messages. iTell retries missed matches and checks recent whispers in the background. Right-clicking an unmatched message starts a check for that specific whisper. You can pick an icon right away. iTell holds your choice until it finds the same message on both sides and shows your badge once the other copy confirms it.

Both players need to be online in WoW Forever with **WoW integration → Whispers → Message reactions** on (the default). Update both copies for history matching. For Battle.net, iTell needs to identify a single online WoW Forever session for the friend. Pending requests and restricted chat block reactions. Streamer mode pauses sharing and hides badges. Background history checks skip private messages.

If you see **Couldn't match this whisper**, check that both players still have it in iTell. A deleted message or different copies of a repeated whisper can prevent a safe match. **Reaction unconfirmed** means the other copy didn't confirm your choice. There is no offline delivery.

Direct add-on messages can reveal that you use iTell. Matching exchanges a short fingerprint, time, direction, occurrence and message ID. It never resends the whisper or includes its text. Confirmed reactions follow each player's local history and privacy settings. Deleting a message clears its badges on your side only.

**Sending status.** The reply box shows a status only when there's a problem. **Send failed** leaves your draft editable. **No echo yet** appears if WoW hasn't reported the send after ten seconds. When WoW reports the send, the warning clears and the whisper appears in the conversation. This doesn't confirm that the recipient received it.

Check normal chat for server errors before resending. If your reply box is empty, right-click the sidebar conversation or tab and choose **Restore unconfirmed draft** to review the last unconfirmed whisper. Sending it again can create a duplicate. iTell never resends a whisper automatically.

**Outbox.** Open `/it outbox` to review individual whispers that have waited at least ten seconds for confirmation, even after a later send succeeds. **Restore** requires an empty draft. **Dismiss** removes the warning for that send. A late confirmation still adds the message to the conversation. Unconfirmed text lasts until logout or reload.

**Chat & replies → Replies → Warn on duplicate sends** is off by default. Turn it on to pause a repeat of the same whisper to the same person within two seconds. Press Send again to confirm the repeat.

## Search and history

**Catching up.** A long unread conversation opens at its first unread message by default. Change this under **Chat & replies → Messages**. Right-click an incoming message and choose **Mark unread from here**, or use **Open without marking read** on a conversation. Scroll to the end or click **Latest** when ready. **Remind me later** offers 5, 15, 30 or 60 minutes or after the next combat. Reminders last through this login only.

**Saved messages.** Right-click a line to star it, then open `/it saved`. Stars stay with their messages and follow the same deletion, age, count and privacy limits. A star cannot force a private message to be saved.

Click the magnifying glass to find text in the open conversation. Use the arrows or Enter and Shift+Enter to move through matching messages. A marker identifies the selected message even when it contains a clickable game link.

The clock opens **History**. Search by character name, BattleTag, nickname or message text. Switch between **Threads** for the newest matching line and match count in each conversation, and **Messages** for individual matches. Selecting an older match keeps newer offscreen messages unread. The search and page survive leaving History during this login.

- **Filters** combines character or Battle.net, incoming or outgoing, age, unread, closed, muted, favorites, requests and item links. Use **Jump to date** for a calendar day. **Messages → Unread** returns only unread incoming lines. **Threads → Unread** lists whole conversations. Start a search with `on:2026-12-15 boat` to find messages from that local calendar date.
- Right-click a result for conversation options. **Delete → Confirm** in Messages removes one line. In Threads it removes the conversation, its draft and its contact preferences. **Clear messages** in the conversation menu leaves the tab, draft and preferences available.
- To undo the last single-message deletion, type `/it undelete` within 30 seconds or choose **Tabs and privacy → Undo message deletion**. This cannot recover a deleted conversation or restore a cleanup. A full conversation, another deletion or changes to its history rules can end the undo window early.

## Notifications

Click the bell for pending group invitations, unread conversations and message requests. Group invitations have a clickable alert even when the messenger is minimized and compact whisper notifications are off. The alert hides names and leaves your draft alone. Do Not Disturb and hidden combat toasts delay the alert while the invite is valid. Silent combat mode leaves it in the bell without a pop-up.

Click a conversation to open it or use **Mark read**. Accepting a request lets that person alert you normally. Unknown senders are people outside the available social lists without a favorite, prior reply or acceptance. With **Message requests** enabled, new requests wait in Notifications without opening tabs automatically.

**Follow-ups.** Click **Follow-ups** in the bell view or type `/it followups`. A conversation that ends with an incoming whisper stays in **Unanswered** even after you read it. A confirmed reply clears it. Use **Done** to dismiss it without changing the unread count. Right-click a conversation to flag it for later, even if you sent the last message.

**Snooze** moves a chat out of **Unanswered** until its reminder comes due. The **Follow-ups** list also shows scheduled reminders. Simultaneous reminders share one alert. Enable **Notifications → Schedule → Remind me if unanswered** to get a reminder 5, 15, 30 or 60 minutes after an incoming whisper. This is off by default. Flags, dismissals and timers last for this login. After reload, the unanswered list uses retained messages.

By default the first incoming whisper can open a minimized window outside combat. **Notifications → Toasts → Show compact notifications** replaces automatic opening with clickable alerts. More whispers from one person update the count. Multiple senders share a notification that opens the bell view. Set the position, size, duration, previews and combat visibility separately.

**Notifications** can limit alerts to the first unread whisper or one per conversation every 3, 5, 10 or 30 seconds. Disable alerts while reading, silence unknown senders or turn on Do Not Disturb. Favorites can bypass Do Not Disturb and frequency limits. Muting a conversation still takes priority. Choose **Summary afterward** for one notification about unread whispers after combat. Blizzard chat and sounds have their own controls.

**Interactive notifications.** Click **Reply** on a single-sender alert to type a separate reply. The regular draft stays in its own conversation. You can also mark a notification read or mute that sender. Hover to pause dismissal. Under **Notifications → Stacking**, choose combined alerts or up to four stacked senders, allow dragging and enable favorite login alerts. **Test notification** previews the current sound and placement. During a cooldown an existing toast updates silently.

**Favorite online.** This alert appears when the roster shows a favorite going from offline to online. Click the **X** in the upper-right corner to dismiss just that alert. Your active conversation and unread counts stay unchanged.

**Focus.** Under **Tabs and privacy → Notification tools**, set a 15, 30, 60 or 120 minute timer, or keep Do Not Disturb on until you turn it off. The bell view shows the countdown. **Notifications → Focus** adds raid, dungeon and battleground rules. **Schedule** sets local quiet hours. Equal start and end hours cover the full day. When all quiet modes end, iTell summarizes remaining missed whispers after combat. Manual timers end at logout or reload. A muted contact stays muted.

**Keyword alerts.** In **Notification tools**, add up to 12 literal phrases, each with a highlight color, optional sound and frequency override. The first match wins. A keyword does not override muting, DND or message requests. Pending requests stay out of the reply shortcut until accepted or answered.

## Commands and keybindings

Use `/it` or `/itell` interchangeably. The ten actions in **Key Bindings → iTell** start unbound. They toggle the window, reply to the last sender, open the next unread conversation, select the next or previous tab, close the active tab, find text, start a whisper, open the switcher and return to the previous conversation.

| Command | Action |
| --- | --- |
| `/it` or `/it toggle` | Show or minimize the window |
| `/it First Surname` or `/it Pipfin#2481` | Open a character or known Battle.net friend and focus the reply box |
| `/it new` | Choose a recipient |
| `/it groups` | Create or reopen a character or Battle.net group chat, review invitations or manage members |
| `/it reply` or `/it unread` | Reply to the latest eligible sender or open unread whispers |
| `/it switch` or `/it last` | Search for a conversation or return to the previous open one |
| `/it saved` or `/it drafts` | Find starred messages or session drafts |
| `/it profile` or `/it ignored` | View the current contact or contacts ignored in iTell |
| `/it folders` | Manage conversation folders, filter the sidebar or browse a folder’s history |
| `/it popout` or `/it compact` | Detach the active conversation or toggle the compact messenger |
| `/it links` | Browse shared links across conversations |
| `/it followups` or `/it unanswered` | Review follow-ups or see chats waiting for your reply |
| `/it outbox` | Review and restore individual unconfirmed whispers |
| `/it replies` or `/it quick <number or name>` | Manage quick replies or insert one into the current draft |
| `/it icon` | Choose or clear a local launcher texture |
| `/it undelete` | Restore the most recently deleted message within 30 seconds |
| `/it storage` | Review storage and clean up messages |
| `/it undo` | Undo the last manual bulk tab closure |
| `/it next` or `/it previous` | Switch tabs |
| `/it close` or `/it reopen` | Close the visible conversation or reopen the last closed tab |
| `/it find` or `/it history` | Search this conversation or all history |
| `/it alerts` or `/it dnd` | Open Notifications or toggle Do Not Disturb |
| `/it private` | Toggle temporary private mode for new messages |
| `/it streamer` | Toggle streamer mode |
| `/it options` or `/it settings` | Open settings |
| `/it changelog` | Review updates since your last version or browse older releases |
| `/it reset` | Restore visual defaults and positions, preserving history and privacy choices |
| `/it debug` | Print Battle.net invitation delivery counts, event and search counts, search timing where available, session flags and recent error categories without names or message text |

## Settings

Open the sliders, right-click the floating bubble, type `/it options` or choose **Menu → Options → AddOns → iTell**. Select one of seven sections on the left, then a topic along the top. Below 700 UI units wide, use the section picker at the top. Changes apply immediately to this character. The messenger and game menu each remember their last topic.

![Appearance settings with a live sample whisper, color swatches and font controls](docs/listing/appearance.png)

Search for a setting or enter several words such as `combat sound`. Click a result’s section and topic to jump there. **Changed** shows how many choices differ from their defaults and filters the list to those choices. Click **Clear filters**, click × inside the search box or press Escape in the box to return to your topic.

Click the curved arrow beside a changed setting to restore its default. **Reset section** asks for confirmation and covers every topic in the selected section. **Profiles & tools** (or **Tools** in narrow windows) also lets you reset a single topic, undo the last appearance change, or reset appearance and positions. A setting shown in two places has one shared value.

**Profiles & tools → Profiles** offers Default, Raiding, Social, Minimal and Streaming presets and lets you save your own named profiles. Presets change the relevant options, so check other settings when switching. Streaming enables masking. Turn it off explicitly with `/it streamer`. To copy a configuration to another character, choose **Export settings**, copy the code, then paste it into **Import settings** on the other character. Codes and saved profiles carry supported appearance, alert and chat choices, including custom palette colors. They exclude conversations, identities, notes, drafts, quick replies, keywords, privacy and retention choices. Install the same fonts first. Unknown choices and malformed codes are rejected.

| Section | Topics and controls |
| --- | --- |
| Appearance | **General** has quick theme, bubble, font, size, opacity and sender choices. **Bubbles**, **Fonts**, **Colors** and **Background** fine-tune spacing, text roles, the palette, patterns, contrast and motion. |
| Window & layout | **Layout** controls the sidebar, tabs, Split view, window scale and locking. **Behavior** covers snapping, idle tabs, the unread strip, fade and borders. **Launcher** includes the floating button and minimap icon. **Badge** customizes the button and unread count. **Sidebar** covers the slim rail, compact rows, time, bulk closing and separate windows. |
| Chat & replies | **Messages** controls compact chat, grouping, item tips and opening at the first unread message. **Replies** covers Enter, typing focus, draft expansion, navigation and zoom. **Time** covers timestamps and day labels. |
| Notifications | **Alerts** controls opening, sounds and frequency. **Focus** covers Do Not Disturb, combat and favorites. **Schedule** sets quiet hours and unanswered reminders. **Toasts** and **Stacking** control compact notifications and favorite login alerts. |
| Contacts | **Display** includes avatars, status and class colors. **Actions** covers name suggestions, group invites, friends and ignoring players. **Details** controls which roster information appears. |
| Privacy & history | **Privacy** includes streamer mode and unknown senders. **History** sets retention, restoring tabs and message previews. |
| WoW integration | **Whispers** handles chat filtering, starting and following whispers, typing indicators and reactions. **Links & menus** covers inserting links, modifier-clicking player names and social actions. |

Drag the lower-right corner to resize the window independently of scale. Locking movement also hides the resize handle.

Choose from 28 presets or build a Custom theme. The default is iMessage Blue. For navy panels, bronze replies and gold highlights, search for `Forever` in `/it options`, click **…** beside **Color theme** and select **World of Warcraft Forever**. Searching for a preset by name opens the gallery on the matching page.

Other choices include iMessage Dark, iMessage Light, Lagoon, Ember, Orchid, Midnight, Emerald, Crimson, Rose, Graphite, WoW Classic and Class Color. Try Discord, WhatsApp, Telegram, OLED Black, Frost, Alliance, Horde, Arcane, Fel, Holy, Blood, Nord, Solarized or Catppuccin from the gallery.

In **Appearance → General**, click a color swatch or open **…** for the full gallery. Use **−** and **+** to change message size. The landscape shows your choices with fictional whispers. Click it or select **Profiles & tools → Live preview** to try more settings. **Appearance → Colors** accepts a six-digit hex value or a native picker where available. Click **Apply custom** to use the selected color. **Notifications → Alerts → Listen** previews sounds without changing the selection.

Open **Appearance → General → Font & size** to choose Open Sans (the default), Open Sans SemiBold, Liberation Sans, Game UI or Game chat. Scroll down for fonts available through WoW and any enabled add-ons that share fonts through LibSharedMedia. The list refreshes each time you open it. Changing the font keeps your message size. If the chosen font is missing at login, iTell uses Open Sans and shows **Saved font unavailable** in the font settings. Bundled font licenses are in `media/fonts/`.

**Window & layout → Launcher → Floating button** defaults to **Always**, so the speech bubble stays visible while iTell is open. Right-click the bubble or its unread count for settings. You can also choose **When minimized**, **Only with unread** or **Hidden**. The minimap’s AddOn Compartment entry is independent. **Behavior** can show an unread strip while minimized. With snapping enabled, drag the window or launcher close to an edge or corner to align it. iTell checks saved positions after a display or scale change. If you hide both, type `/it`.

The floating button shows unread messages in a red badge with white digits by default. A halo pulses around the count until you catch up. Click the count to open an unread conversation. The pulse turns on once when you upgrade. For a steady badge, turn off **Window & layout → Launcher → Pulse unread badge**. Turning off **Appearance → Background → Animate changes** also stops the pulse. High contrast and colors you choose under **Appearance → Colors → Unread badge** still apply.

Middle-click the floating button for History or scroll over it to cycle through unread conversations. Hover for totals and up to three unread chats. Under **Window & layout → Badge**, turn off previews, choose a corner, count messages or conversations, highlight unread favorites, change idle opacity or lock the button independently.

**Window & layout → Launcher → Floating button icon** includes the iTell logo and several symbols. For a local texture, type `/it icon` and enter an existing path such as `Interface/AddOns/iTell/media/textures/Chat.tga`. Use a .tga or .blp file under Interface. Clear the path to reset the icon. The path stays out of exported settings.

**WoW integration → Whispers → Hide captured whispers in chat** is on by default. Turn it off to show whispers in both places. iTell hides only whispers it can capture with a usable line ID. Requests, ignored contacts, restricted messages and unverified recipients stay with WoW. Choosing a sound previews it. **Game sound only** keeps the usual whisper cue for eligible hidden messages, subject to the game cooldown and iTell’s alert settings.

All integrations depend on available client APIs. Streamer mode pauses chat filtering, whisper handoff and automatic switching. If WoW and iTell both have unsent text for the same recipient, WoW keeps its draft open and iTell preserves yours. Shift-click inserts links only while the iTell reply box has focus. **Invite to group**, **Add friend** and **Ignore player** affect the game as soon as you select them.

## Privacy and retention

Run `/it storage` to inspect how many conversations, message bytes, stars and contact preferences would be saved on logout. Storage size measures message text only. Review the affected count before confirming cleanup by age, incoming or outgoing direction, or all messages. To limit cleanup to one person, open **View contact → Clean up**. Cleanup removes matching lines and their stars, keeping contacts and drafts.

**History is local and unencrypted.** At logout or UI reload, WoW saves whispers and character groups in the character file and Battle.net groups in the account file. Each file holds up to 60 eligible conversations with up to 150 lines each. Names, BattleTags, message text and timestamps can be included. The age limit applies on save and load. The default is 30 days. Other choices include 1, 7 and 90 days and no age limit.

**Battle.net group history.** New messages use the current character's retention period when saved. Switching characters preserves each saved message's original lifetime. The group's **Keep one day** and **Never save** choices, message deletions and storage cleanup apply across characters.

- **Temporary private mode** (`/it private` or **Tabs and privacy → Start private session**) keeps new messages out of saved history without deleting existing saved messages. End it manually or leave it to end on reload or logout.
- **This session** under **Privacy & history → History** keeps new messages private. Leaving this option selected at logout or reload also clears previously saved message history for the character. Previously saved Battle.net group messages stay on the account and are hidden when you log in with **This session** selected. When messages are at risk, iTell shows the count and asks you to confirm. Choose **Private session** to keep existing history.
- **History and privacy** on a conversation offers the global setting, one day or **Never save**. Confirming Never save excludes its existing and new messages from the next save. You can also suppress previews for that person.
- **Contact preferences are separate.** Pinning, favoriting, setting a nickname, muting, accepting a request or saving a per-person preference can store that contact's name or BattleTag even when messages are excluded. Contact notes, local groups, ignored identities, custom quick replies, saved profiles and keyword phrases can also persist independently of history. Drafts and numeric Battle.net routing IDs are never saved.
- **Group membership** persists even when message history is off. The group name, owner and roster are visible to members. Eligible history includes authors and reactions. Your privacy settings control your local copy. After leaving, iTell keeps the group ID and leave time for up to 90 days to answer membership checks from players who were offline.
- **Streamer mode** masks names and BattleTags in iTell, suppresses automatic window opening and hides previews. By default it also hides conversation text and drafts until **Reveal conversation**. Switching away or minimizing hides them again. This is a display preference. It does not change history retention or mask Blizzard chat, other add-ons, chat logs or text you enter yourself.

Restricted, secret and censored whisper events are skipped. The privacy setting in effect when you submit through iTell also applies to a matching delayed echo. Closing a tab before the echo arrives keeps it closed. Deleting a conversation discards its pending echo.

Spanish clients use localized navigation, common message actions and history labels. Untranslated strings use English.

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

Add a short bullet under **Unreleased** in `CHANGELOG.md` for each change. CI stamps the notes with the final version and UTC date, builds the in-game history and uses the latest entry for GitHub Releases.

CI updates the TOC and README, tests the versioned ZIP, pushes a release commit and matching `vX.Y.Z` tag together, and publishes the ZIP to GitHub Releases. Run `git pull --ff-only` after CI finishes to bring the release commit into a local checkout.

### CurseForge publishing

The workflow runs [BigWigs Packager](https://github.com/BigWigsMods/packager) for WoW Forever and compares the packaged files against the tagged source. GitHub releases work independently of CurseForge setup.

1. Create the iTell project on CurseForge. Save its numeric project ID as the [GitHub Actions variable](https://github.com/BillChirico/iTell/settings/variables/actions) `CF_PROJECT_ID`.
2. Generate a [CurseForge upload token](https://authors.curseforge.com/#/settings/api-tokens) and store it as the [GitHub Actions secret](https://github.com/BillChirico/iTell/settings/secrets/actions) `CF_API_KEY`. Keep it out of the repository.
3. Future releases upload automatically. To upload the current release once, open [CI/CD](https://github.com/BillChirico/iTell/actions/workflows/ci-cd.yml), select **Run workflow** on `main`, and check **Upload the current tagged main version to CurseForge**. This reuses the existing version. Leave the box unchecked for a test build.
