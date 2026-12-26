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
	equal(G.MailFrame.title:match("^Inbox %(20%) %- 5%[g%] ") ~= nil, true, "title with count and gold")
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

test("can keep read mail from being grayed out", function()
	local G = load_addon(twenty_mails)
	G.open_mailbox()
	equal(G.row(2).subject.color, "0.75,0.75,0.75", "read subject by default")
	G.settings.grayOutRead:SetValue(false)
	equal(G.row(2).icon.desaturation, 0, "read icon")
	equal(G.row(2).subject.color, G.row(1).subject.color, "read subject")
	equal(G.row(2).sender.color, G.row(1).sender.color, "read sender")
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


test("adds a settings page with the defaults", function()
	local G = load_addon()
	healthy(G)
	equal(G.settings_page, "Gnomish Inbox Shrinker", "page")
	equal(#G.controls, 7, "controls")
	equal(#G.settings.rowSize.options, 3, "row sizes")
	equal(#G.settings.moneyFormat.options, 4, "money formats")
	equal(G.settings.separator.options[2].label, "1 234 567", "separator sample")
	equal(G.GnomishInboxShrinkerDB.rowSize, "small", "row size")
	equal(G.GnomishInboxShrinkerDB.moneyFormat, "short", "money format")
	equal(G.GnomishInboxShrinkerDB.expirationWarning, true, "expiration warning")
	equal(G.GnomishInboxShrinkerDB.showRealm, false, "realm names")
end)

test("changes the money format right away", function()
	local G = load_addon(function(G)
		G.mails = {{money = 1234567}, {money = 12340000}, {money = 5}, {money = 250}, {cod = 12099}, {}, {money = 999999}}
	end)
	G.open_mailbox()
	local function shows(format, expected)
		if format then G.settings.moneyFormat:SetValue(format) end
		for i, text in ipairs(expected) do equal(G.money(i), text, (format or "default") .. " " .. i) end
	end
	shows(nil, {"123[g]", "1,234[g]", "5[c]", "2[s] 50[c]", "COD 1[g] 20[s]", "", "99[g] 99[s]"})
	shows("coins", {"123[g] 45[s] 67[c]", "1,234[g]", "5[c]", "2[s] 50[c]", "COD 1[g] 20[s] 99[c]", "", "99[g] 99[s] 99[c]"})
	shows("numbers", {"123.45.67", "1,234", "5", "2.50", "COD 1.20.99", "", "99.99.99"})
	shows("labels", {"123g 45s 67c", "1,234g", "5c", "2s 50c", "COD 1g 20s 99c", "", "99g 99s 99c"})
	G.settings.separator:SetValue("space")
	equal(G.money(2), "1 234g", "separator")
	equal((G.MailFrame.title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), "Inbox (7) - 1 457g 48s 21c", "title")
	healthy(G)
end)

test("uses letters for money in colorblind mode", function()
	local G = load_addon(function(G)
		G.mails, G.colorblind = {{money = 1234567}}, true
		G.GnomishInboxShrinkerDB = {moneyFormat = "coins"}
	end)
	G.open_mailbox()
	equal(G.money(1), "123[g] 45[s] 67[c]", "text from GetMoneyString")
	equal(G.row(1).money.coins[1].icon.shown, false, "coin icon shown")
	healthy(G)
end)

test("changes the row size right away", function()
	local G = load_addon(twenty_mails)
	G.open_mailbox()
	for size, expected in pairs({medium = {11, 24}, large = {8, 34}, small = {16, 17}}) do
		G.settings.rowSize:SetValue(size)
		equal(G.row(expected[1]) ~= nil, true, size .. " last row shown")
		equal(G.row(expected[1] + 1), nil, size .. " row after it")
		equal(math.floor(G.row(1).height * expected[1] + 0.5), 320, size .. " total height")
		equal(G.row(1).icon.width, expected[2], size .. " icon")
	end

	-- The last mail stays reachable, and the list doesn't scroll past it.
	G.settings.rowSize:SetValue("large")
	for _, f in ipairs(G.frames) do
		if f.scripts.OnMouseWheel then
			for _ = 1, 10 do f.scripts.OnMouseWheel(f, -1) end
		end
	end
	equal(G.row(13) ~= nil and G.row(20) ~= nil, true, "rows 13 to 20 shown")
	G.settings.rowSize:SetValue("small")
	equal(G.row(5) ~= nil and G.row(20) ~= nil, true, "rows 5 to 20 shown")
	healthy(G)
end)

test("previews the settings", function()
	local G = load_addon()
	G.open_settings()
	local preview
	for _, f in ipairs(G.frames) do
		if f.parent == G.preview_container then preview = f end
	end
	equal(preview.shown, true, "preview shown")
	equal(preview.rows[1].subject.text, "Sold: Linen Cloth", "subject")
	equal(preview.width, 338, "width")
	equal(preview.height, 88, "small height")
	G.settings.rowSize:SetValue("large")
	equal(preview.height, 168, "large height")
	equal(G.preview_container.height, 168, "container height")
	G.settings.moneyFormat:SetValue("labels")
	equal(preview.rows[3].money.text.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "2g 50s 75c", "COD")
	equal(preview.rows[3].sender.text, "Jaina", "sender")
	G.settings.showRealm:SetValue(true)
	equal(preview.rows[3].sender.text, "Jaina|cff9d9d9d-Proudmoore|r", "sender with realm")
	healthy(G)
	G.open_mailbox()
	healthy(G)
end)

test("can hide the expiration warning icon", function()
	local G = load_addon(function(G) G.mails = {{sender = "Alliance Auction House"}, {}} end)
	G.open_mailbox()
	equal(G.row(1).expire.text:find("warning", 1, true) ~= nil, true, "icon by default")
	equal(G.row(2).expire.text:find("warning", 1, true), nil, "icon on returnable mail")
	G.settings.expirationWarning:SetValue(false)
	equal(G.row(1).expire.text:find("warning", 1, true), nil, "icon when turned off")
	healthy(G)
end)

test("can turn off abbreviations", function()
	local G = load_addon(function(G)
		G.mails = {
			{sender = "Auction House", subject = "Auction successful: Linen Cloth"},
			{sender = "Artisan's Consortium"},
		}
	end)
	G.open_mailbox()
	equal(G.row(1).sender.text, "AH", "auction house by default")
	equal(G.row(1).subject.text, "Sold: Linen Cloth", "subject by default")
	equal(G.row(2).sender.text, "<Professions-Crafting-Orders-Icon>", "consortium by default")
	G.settings.abbreviate:SetValue(false)
	equal(G.row(1).sender.text, "Auction House", "auction house")
	equal(G.row(1).subject.text, "Auction successful: Linen Cloth", "subject")
	equal(G.row(2).sender.text, "Artisan's Consortium", "consortium")
	equal(G.row(1).expire.text:find("warning", 1, true) ~= nil, true, "expiration warning")
	healthy(G)
end)

test("can show realm names", function()
	local G = load_addon(function(G) G.mails = {{sender = "Bob-Azjol-Nerub"}, {sender = "Ann"}} end)
	G.open_mailbox()
	equal(G.row(1).sender.text, "Bob", "by default")
	G.settings.showRealm:SetValue(true)
	equal(G.row(1).sender.text, "Bob|cff9d9d9d-Azjol-Nerub|r", "other realm")
	equal(G.row(2).sender.text, "Ann", "own realm")
	healthy(G)
end)

test("uses saved settings", function()
	local G = load_addon(function(G)
		G.mails = {{}}
		G.GnomishInboxShrinkerDB = {showRealm = true}
	end)
	G.open_mailbox()
	equal(G.row(1).sender.text, "Bob|cff9d9d9d-Realm|r", "sender")
	equal(G.GnomishInboxShrinkerDB.moneyFormat, "short", "missing setting")
	healthy(G)
end)

test("keeps the options if the preview fails", function()
	local G = load_addon(function(G)
		G.mails = {{}}
		G.Settings.CreateElementInitializer = nil
	end)
	equal(#G.errors, 1, "errors")
	equal(G.settings_page, "Gnomish Inbox Shrinker", "page")
	G.open_mailbox()
	G.settings.showRealm:SetValue(true)
	equal(G.row(1).sender.text, "Bob|cff9d9d9d-Realm|r", "sender")
	equal(#G.errors, 1, "errors")
end)

test("works without a settings page", function()
	local G = load_addon(function(G)
		twenty_mails(G)
		G.Settings = nil
	end)
	equal(#G.errors, 1, "errors")
	G.open_mailbox()
	equal(G.MailItem1.shown, false, "default row shown")
	equal(G.row(1).sender.text, "Bob", "sender")
	equal(#G.messages, 0, "chat messages")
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
