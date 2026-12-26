# Testing

## Automated

Every pull request runs a syntax check and loads the addon in a mock mailbox. To run the mock tests yourself, install Lua 5.1 and run this from the repository root:

    lua5.1 tests/run.lua

The mock only knows the parts of WoW's UI that the addon uses, as they were when the tests were written. It can't tell you what a new patch changed, so go through the list below before each release.

## In game

Turn on Lua errors with `/console scriptErrors 1`, or use BugSack. `/reload` picks up changed files; restart the game if files were added.

- [ ] Open an empty mailbox and one with more than 16 mails. No Lua errors and no chat message from the addon.
- [ ] Scroll with the mouse wheel and by dragging the scrollbar.
- [ ] Open and close read and unread mails, including one below the seventh. The round icon matches the list.
- [ ] Take gold and items, one at a time and with Open All.
- [ ] Shift-click a mail (or your auto loot key) to loot it.
- [ ] Hover over a mail with several items and a cash on delivery mail.
- [ ] Switch between Inbox and Send Mail, then close and reopen the mailbox.
- [ ] If you have a gamepad, switch to it and back with the mailbox open.
- [ ] Try it with Postal enabled.
