-- Generated from CHANGELOG.md by tools/changelog.lua.
local _, ns = ...
ns.changelog = {
    {version="1.30.0", date="2026-12-30", changes={
        "Click a player’s name in Party, Raid, Instance or Guild chat to open a whisper with them.",
    }},
    {version="1.29.0", date="2026-12-29", changes={
        "Instance chat appears alongside your other channels when you join an instance group and disappears when you leave.",
    }},
    {version="1.28.3", date="2026-12-29", changes={
        "Party, Raid and Guild now appear only while you belong to them. Split view gives whispers the full window when no channels are available.",
    }},
    {version="1.28.2", date="2026-12-29", changes={
        "Follow Party, Raid and Guild messages from your WoW chat windows in iTell when add-on replies are restricted. Use Open WoW chat to reply.",
    }},
    {version="1.28.1", date="2026-12-29", changes={
        "When WoW pauses add-on chat, use Open WoW chat in Party, Raid or Guild. iTell resumes automatically when the restriction ends.",
    }},
    {version="1.28.0", date="2026-12-29", changes={
        "Read and send Party, Raid and Guild messages from the sidebar. Each channel has its own draft and unread count for this session.",
        "Keep a channel and a whisper open together. Choose Split view under Window & layout → Layout → Conversation list.",
    }},
    {version="1.27.0", date="2026-12-23", changes={
        "Try the World of Warcraft Forever theme with navy panels, bronze replies and gold highlights. Search for Forever in /it options and click the three dots beside Color theme.",
    }},
    {version="1.26.0", date="2026-12-23", changes={
        "Find pinned chats and favorites together at the top of the sidebar. Click the split pane beside Tabs and privacy to switch to a slim rail of avatars or expand it again.",
    }},
    {version="1.25.0", date="2026-12-20", changes={
        "Click the X on a Favorite online alert to dismiss it without opening the conversation or marking messages read.",
    }},
    {version="1.24.0", date="2026-12-20", changes={
        "Right-click a whisper or group message and choose React to use the new Eggplant emoji.",
    }},
    {version="1.23.4", date="2026-12-19", changes={
        "Explore iTell’s redesigned listing with a feature table, a group chat screenshot and an animated sidebar conversation.",
    }},
    {version="1.23.3", date="2026-12-19", changes={
        "The add-on listing now explains how to use /it groups to start character and Battle.net group chats, invite friends and share reactions.",
    }},
    {version="1.23.2", date="2026-12-19", changes={
        "Fixed missing Battle.net group invitations when the inviter has multiple game sessions, the friend list is refreshing or an older invite is still open. Use /it debug to check delivery.",
    }},
    {version="1.23.1", date="2026-12-19", changes={
        "Group owners can now choose Retry or Remove beside an unconfirmed invitation in Group info for character and Battle.net chats.",
    }},
    {version="1.23.0", date="2026-12-19", changes={
        "Battle.net groups and saved messages now follow you across characters. Restart WoW, log in and out once on each character with existing groups, then use /it groups on any character.",
    }},
    {version="1.22.0", date="2026-12-19", changes={
        "The floating button now shows a red unread count with a pulsing halo by default. Turn off Pulse unread badge under Window & layout → Launcher for a steady count.",
    }},
    {version="1.21.0", date="2026-12-19", changes={
        "Open /it groups and choose Battle.net to create a permanent chat with up to ten iTell players. Members see full BattleTags. Everyone should be Battle.net friends with each other to exchange messages and reactions.",
    }},
    {version="1.20.1", date="2026-12-19", changes={
        "Group chat invitations now show a clickable alert even when iTell is minimized. Open the bell or /it groups to review invitations. Group owners can check delivery in Group info.",
    }},
    {version="1.20.0", date="2026-12-18", changes={
        "Restart WoW and open Group chats from the pencil or /it groups. Create a permanent chat for up to ten iTell characters, invite friends, see shared reactions and leave from Group info. Messages are live and independent of WoW parties.",
    }},
    {version="1.19.0", date="2026-12-18", changes={
        "Eight built-in quick replies now fill in names, location, level, class and group size. Click + or type /loc, /invite or /group in the iTell reply box and press Tab. Your custom replies and cleared slots stay as you left them.",
    }},
    {version="1.18.0", date="2026-12-18", changes={
        "Restart WoW after updating. Use /it popout to keep a conversation in its own window or /it compact for a smaller messenger. Drafts follow you between windows.",
        "Search shared websites and WoW links with /it links. Open the original message, copy a link or insert it into a draft.",
        "Open Follow-ups from the bell to find unanswered whispers, flag chats and snooze reminders. Turn on automatic reminders under Notifications → Schedule.",
        "Use /it outbox to review unconfirmed whispers. Restore one to an empty draft or dismiss it. An optional duplicate warning is under Chat & replies → Replies.",
        "Filter the sidebar, collapse sections, drag pins to reorder them and hover to close a chat. Window & layout → Sidebar includes compact rows and an option to keep unread chats open during bulk closes.",
        "Drag chats into folders or use Move to folder on a conversation. Open /it folders to set colors, mute a folder or browse its history.",
        "Open /it replies to search, name, group and reorder up to 24 quick replies. Insert fields like {zone} and {coords} or type /1 and press Tab in the main reply box.",
        "Double-click a message to start a quoted reply. Choose React, Star, Quote, Copy, Mark unread, Select or Off under Chat & replies → Messages.",
        "Try 14 new color themes under Appearance → General. Font settings now flag an unavailable saved font.",
        "Scroll over the floating button to cycle unread chats or middle-click for History. Customize the count, corner, opacity, lock and hover previews under Window & layout → Badge. Use /it icon for a local texture.",
        "Review the impact before switching to This session or deleting a conversation. Use /it undelete within 30 seconds to restore the last deleted message.",
        "Cycling unread chats now advances past long conversations. Reminders due together share an alert, late send confirmations preserve newer follow-ups and deleting an older message keeps an unsent notification reply.",
    }},
    {version="1.17.0", date="2026-12-18", changes={
        "Right-click any whisper with another iTell user and choose React, even in older history. iTell retries missed matches, checks recent messages in the background and explains when it cannot find a match. Update both copies for history matching.",
    }},
    {version="1.16.0", date="2026-12-18", changes={
        "Open /it options to browse seven sections, preview a sample chat and jump from search results to related settings. Choose Changed to review your edits. Restart WoW to load the new artwork.",
    }},
    {version="1.15.1", date="2026-12-18", changes={
        "Added side-by-side screenshots of shared reactions and typing indicators to the illustrated guide, plus an example of how to keep your typing status private.",
    }},
    {version="1.15.0", date="2026-12-18", changes={
        "See when another iTell user is typing in your chat or sidebar. Show typing indicators and Share my typing status are on by default under Integration. Player link and menu options moved to Shortcuts.",
    }},
    {version="1.14.1", date="2026-12-18", changes={
        "Removed the trailing B from the counters in the reply box and notification quick replies.",
    }},
    {version="1.14.0", date="2026-12-18", changes={
        "Right-click a whisper and choose React to share reactions with another iTell user. Turn them off under Integration → Message reactions. Friend and ignore actions moved to Contacts.",
    }},
    {version="1.13.1", date="2026-12-18", changes={
        "The reply box now shows a sending status only if a whisper fails or WoW takes more than ten seconds to confirm it.",
    }},
    {version="1.13.0", date="2026-12-18", changes={
        "What's New shows all the updates you've missed in one scrollable timeline, newest first.",
    }},
    {version="1.12.1", date="2026-12-18", changes={
        "Updated the illustrated iTell guide with group invites, link copying, combat reminders and a quick command reference.",
    }},
    {version="1.12.0", date="2026-12-18", changes={
        "Right-click a character in the sidebar or on a tab and choose Invite to group. To hide it, turn off Show group invite option under Contacts.",
    }},
    {version="1.11.0", date="2026-12-18", changes={
        "Click a web address in a whisper or right-click the message and choose Copy link for a web or WoW link. Press Ctrl+C to copy the selected link.",
    }},
    {version="1.10.0", date="2026-12-17", changes={
        "You can now drag anywhere on the top toolbar, including its buttons, to move the iTell window.",
    }},
    {version="1.9.2", date="2026-12-17", changes={
        "Chat → Keep typing after sending is now on by default. This update turns it on once for every character, even if you previously turned it off. iTell remembers any changes you make afterward.",
    }},
    {version="1.9.1", date="2026-12-17", changes={
        "Shift-click to insert links is now on by default for all characters. This update turns it on once even if you previously turned it off. You can switch it off again under + or Integration.",
    }},
    {version="1.9.0", date="2026-12-17", changes={
        "Choose + → Link equipped gear in a whisper to insert an item at the cursor. You can also turn on Shift-click to insert links from the same menu for gear in your bags or on your character.",
    }},
    {version="1.8.2", date="2026-12-17", changes={
        "Fixed a missed What's New popup after updates. It now waits for the game interface to appear after login or /reload.",
    }},
    {version="1.8.1", date="2026-12-17", changes={
        "Once you view the latest release notes, the What's New button disappears from the title bar. You can reopen the notes from the lower right of Settings.",
    }},
    {version="1.8.0", date="2026-12-17", changes={
        "Click What's New in the iTell title bar to read release notes without leaving your conversation.",
    }},
    {version="1.7.0", date="2026-12-17", changes={
        "iTell now shows release notes once per account after each update. If you log in during combat, the window waits until combat ends.",
        "Browse earlier releases with /itell changelog or Settings → Tools → Changelog.",
    }},
    {version="1.6.1", date="2026-12-17", changes={
        "Removed outdated upgrade instructions from the README.",
    }},
    {version="1.6.0", date="2026-12-17", changes={
        "Start a whisper from a player menu, Reply or /w to open the conversation in iTell.",
        "Right-click the floating button or its unread count to open settings.",
        "New characters see the floating button at all times and captured whispers in iTell only. Existing characters keep their settings.",
    }},
    {version="1.5.7", date="2026-12-16", changes={
        "Choosing a sidebar width now makes room for chat and applies the new width when you return from settings.",
    }},
    {version="1.5.6", date="2026-12-16", changes={
        "The sidebar now lists only open conversations. Middle-click a conversation to close it and keep its history and draft.",
    }},
    {version="1.5.5", date="2026-12-16", changes={
        "Class color stripes now appear only on incoming whispers.",
    }},
    {version="1.5.4", date="2026-12-16", changes={
        "Updated the add-on listing to introduce iTell with “Every whisper, one window.”",
    }},
    {version="1.5.3", date="2026-12-16", changes={
        "Updated the listing to show the sidebar and settings controls.",
    }},
    {version="1.5.2", date="2026-12-16", changes={
        "Sidebar names now show class colors for character and Battle.net conversations.",
        "Fixed clipped controls in the Spanish settings header.",
    }},
    {version="1.5.1", date="2026-12-16", changes={
        "New characters start with the sidebar. Existing characters keep their saved layout.",
        "Settings categories now share the available width evenly, and the search controls line up.",
    }},
    {version="1.5.0", date="2026-12-16", changes={
        "Find conversations in a searchable sidebar, bookmark messages and review saved history before cleanup.",
        "Reply to notifications, quote a message or split a long draft into separate whispers.",
        "Preview appearance changes, save settings profiles and transfer them between characters.",
        "Added Spanish navigation and common message actions.",
    }},
    {version="1.4.1", date="2026-12-16", changes={
        "The overlapping squares in the header now open Tabs and privacy.",
    }},
    {version="1.4.0", date="2026-12-16", changes={
        "Choose fonts provided by WoW and other add-ons under Appearance → Font.",
    }},
    {version="1.3.1", date="2026-12-16", changes={
        "Sending a whisper from WoW chat can now open the recipient’s conversation in iTell.",
    }},
    {version="1.2.1", date="2026-12-16", changes={
        "Updated the add-on listing to describe the new whisper features.",
    }},
    {version="1.2.0", date="2026-12-16", changes={
        "Start conversations from your contacts, pin tabs and save quick replies.",
        "Search within a conversation or filter individual messages in History.",
        "Added message requests, compact notifications, Do Not Disturb, private sessions and streamer mode.",
    }},
    {version="1.1.0", date="2026-12-16", changes={
        "Each character can hide the minimap entry independently of the floating button.",
    }},
    {version="1.0.1", date="2026-12-16", changes={
        "Restored the floating speech bubble and its unread count in the upper-right corner.",
    }},
    {version="1.0.0", date="2026-12-16", changes={
        "Restarted iTell’s version numbering at 1.0.0 while keeping previously published releases available.",
    }},
}
