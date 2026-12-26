-- Run from the repository root: lua5.1 tests/run.lua

local load_addon = dofile("tests/mock.lua")

local function equal(actual, expected, what)
	if actual ~= expected then
		error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)), 2)
	end
end

local function healthy(G)
	equal(G.errors[1], nil, "error")
	equal(G.messages[1], nil, "chat message")
end

local function twenty_mails(G)
	for i = 1, 20 do G.mails[i] = {read = i % 2 == 0} end
end

local tests = {}
local function test(name, f) table.insert(tests, {name = name, run = f}) end


test("replaces the default inbox", function()
	local G = load_addon(function(G)
		twenty_mails(G)
		G.mails[1].money = 56789
	end)
	G.open_mailbox()
	healthy(G)
	equal(G.MailItem1.shown, false, "default row shown")
	equal(G.InboxFrameBg.shown, false, "default background shown")
	equal(G.row(16) ~= nil, true, "row 16 shown")
	equal(G.row(17), nil, "row 17")
	equal(G.MailFrame.title:match("^Inbox %(20%) %- 5 ") ~= nil, true, "title with count and gold")
end)

test("handles an empty inbox", function()
	local G = load_addon()
	G.open_mailbox()
	healthy(G)
	equal(G.row(1), nil, "row 1")
	equal(G.MailFrame.title, "Inbox", "title")
end)

test("scrolls to the last mail", function()
	local G = load_addon(twenty_mails)
	G.open_mailbox()
	for _, f in ipairs(G.frames) do
		if f.scripts.OnMouseWheel then
			f.scripts.OnMouseWheel(f, -1)
			f.scripts.OnMouseWheel(f, -1)
		end
	end
	healthy(G)
	equal(G.row(4), nil, "row 4")
	equal(G.row(20) ~= nil, true, "row 20 shown")
end)

test("shows the COD amount, in red when it is too expensive", function()
	local G = load_addon(function(G) G.mails = {{cod = 500}, {}} end)
	G.open_mailbox()
	G.purse = 100
	equal(G.hover(1), "COD Amount|500 red", "tooltip")
	G.purse = 1000
	equal(G.hover(1), "COD Amount|500 white", "tooltip")
	equal(G.hover(2), "", "tooltip without COD")
	healthy(G)
end)

test("greys out read mail, except while it is open", function()
	local G = load_addon(twenty_mails)
	G.open_mailbox()
	equal(G.row(1).icon.desaturation, 0, "unread")
	equal(G.row(2).icon.desaturation, 1, "read")
	G.click(2)
	equal(G.row(2).icon.desaturation, 0, "open")
	G.click(2)
	equal(G.row(2).icon.desaturation, 1, "closed")
	healthy(G)
end)

test("uses the list icon in the Open Mail window", function()
	local G = load_addon(function(G)
		twenty_mails(G)
		G.mails[3].item = "linen"
		G.mails[4].item, G.mails[4].gm = "gift", true
	end)
	G.open_mailbox()
	G.click(12)
	equal(G.OpenMailFrame.portrait, "stationery12", "mail below the default page")
	G.click(3)
	equal(G.OpenMailFrame.portrait, "linen", "mail with an item")
	G.InboxFrame:Update()
	equal(G.OpenMailFrame.portrait, "linen", "after Blizzard's update")
	G.click(4)
	equal(G.OpenMailFrame.portrait, "stationery4", "GM mail")
	healthy(G)
end)

test("keeps the default page controls hidden", function()
	local G = load_addon(twenty_mails)
	G.open_mailbox()
	for _, key in ipairs({"PrevPageButton", "NextPageButton", "PageTurnIndicatorLeft", "PageTurnIndicatorRight"}) do
		G.InboxFrame[key]:Show()
		equal(G.InboxFrame[key].shown, false, key .. " shown")
	end
	G.open_mailbox()
	healthy(G)
end)


-- Break one thing at a time. The default inbox must stay.
local breakages = {
	["a missing function"] = {"OpenMailFrame.Update", 0, function(G) G.OpenMailFrame.Update = nil end},
	["a missing string"] = {"AUCTION_WON_MAIL_SUBJECT", 0, function(G) G.AUCTION_WON_MAIL_SUBJECT = nil end},
	["a missing mail row"] = {"MailItem4", 0, function(G) G.MailItem4 = nil end},
	["a missing frame"] = {"OpenMailFrame", 0, function(G) G.OpenMailFrame = nil end},
	["a missing template"] = {"", 1, function(G)
		local create = G.CreateFrame
		function G.CreateFrame(kind, name, parent, template)
			assert(template ~= "MinimalScrollBar", "no such template")
			return create(kind, name, parent, template)
		end
	end},
	["changed mail data"] = {"", 1, function(G)
		function G.GetInboxHeaderInfo() error("changed") end
	end},
}
for name, case in pairs(breakages) do
	test("keeps the default inbox after " .. name, function()
		local G = load_addon(function(G)
			twenty_mails(G)
			case[3](G)
		end)
		G.open_mailbox()
		G.open_mailbox()
		G.fire("MAIL_INBOX_UPDATE")
		equal(G.MailItem1.shown, true, "default row shown")
		equal(G.InboxFrameBg.shown, true, "default background shown")
		equal(G.InboxFrame.NextPageButton.shown, true, "default page button shown")
		equal(#G.messages, 1, "chat messages")
		equal(G.messages[1]:find(case[1], 1, true) ~= nil, true, "message names " .. case[1])
		equal(#G.errors, case[2], "errors")
	end)
end


local failed = 0
for _, t in ipairs(tests) do
	local ok, err = xpcall(t.run, debug.traceback)
	print((ok and "ok    " or "FAIL  ") .. t.name)
	if not ok then
		failed = failed + 1
		print(err)
	end
end
print(("%d of %d passed"):format(#tests - failed, #tests))
os.exit(failed == 0 and 0 or 1)
