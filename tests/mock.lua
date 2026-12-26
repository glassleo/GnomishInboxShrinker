-- A minimal stand-in for the parts of WoW's UI that the addon uses.
-- load_addon() loads the addon in a fresh environment, as the game would.

local ROOT = "GnomishInboxShrinker/"
local NAME = "GnomishInboxShrinker"

local function noop() end

local Frame = {}
-- Unknown methods do nothing, like most layout calls here. Fields stay nil.
local frame_meta = {__index = function(_, key)
	return Frame[key] or (type(key) == "string" and key:match("^[GSCERA]%l+%u") and noop) or nil
end}

local function new_env()
	local G = setmetatable({}, {__index = _G})
	G._G = G
	G.frames, G.errors, G.messages = {}, {}, {}

	function G.CreateFrame(_, name)
		local f = setmetatable({scripts = {}, events = {}, shown = true}, frame_meta)
		if name then G[name] = f end
		table.insert(G.frames, f)
		return f
	end

	function G.fire(event, ...)
		for _, f in ipairs(G.frames) do
			if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
		end
	end

	-- Lua additions and basics
	G.strmatch, G.strfind, G.gsub, G.format, G.floor = string.match, string.find, string.gsub, string.format, math.floor
	G.tinsert, G.tremove, G.tconcat = table.insert, table.remove, table.concat
	function G.wipe(t) for k in pairs(t) do t[k] = nil end return t end
	function G.strsplit(sep, s)
		local a, b = s:match("^(.-)%" .. sep .. "(.*)$")
		if a then return a, b end
		return s
	end
	function G.geterrorhandler() return function(e) table.insert(G.errors, tostring(e)) end end
	function G.securecallfunction(f, ...) return f(...) end
	function G.xpcall(f, handler, ...)
		local args, n = {...}, select("#", ...)
		return xpcall(function() return f(unpack(args, 1, n)) end, handler)
	end
	function G.hooksecurefunc(object, method, hook)
		local original = object[method]
		object[method] = function(...) original(...) hook(...) end
	end
	function G.issecurevariable() return false end
	function G.print(...) table.insert(G.messages, table.concat({...}, " ")) end

	function G.IsLoggedIn() return true end
	function G.GetLocale() return "enUS" end
	function G.GetTime() return 0 end
	G.C_AddOns = {IsAddOnLoaded = function() return true end}
	for _, f in ipairs({"UnitName", "UnitClass", "UnitRace", "UnitFactionGroup", "GetRealmName"}) do
		G[f] = function() return "x" end
	end

	-- Helpers and constants
	function G.CreateAtlasMarkup(atlas) return "<" .. atlas .. ">" end
	function G.BreakUpLargeNumbers(n)
		return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
	end
	function G.GetMoneyString(n) return math.floor(n / 10000) .. "[g] " .. math.floor(n / 100) % 100 .. "[s] " .. n % 100 .. "[c]" end
	function G.GetCVarBool(name) return name == "colorblindMode" and G.colorblind or false end
	for _, f in ipairs({"AutoLootMailItem", "GetInboxItem", "GetInboxItemLink", "HideUIPanel", "IsModifiedClick", "PlaySound", "ShowUIPanel"}) do
		G[f] = noop
	end
	G.ScrollBarMixin = {Event = {OnScroll = "OnScroll"}}
	G.INBOXITEMS_TO_DISPLAY, G.ATTACHMENTS_MAX_RECEIVE = 7, 16
	G.INBOX, G.COD_AMOUNT, G.MAIL_MULTIPLE_ITEMS = "Inbox", "COD Amount", "Multiple Items"
	G.AUCTION_SOLD_MAIL_SUBJECT = "Auction successful: %s"
	G.AUCTION_EXPIRED_MAIL_SUBJECT = "Auction expired: %s"
	G.AUCTION_WON_MAIL_SUBJECT = "Auction won: %s"
	G.NORMAL_FONT_COLOR, G.HIGHLIGHT_FONT_COLOR = {r = 1, g = 0.8, b = 0}, {r = 1, g = 1, b = 1}

	-- Player and mail. Tests change G.purse and G.mails.
	G.purse, G.mails = 0, {}
	function G.GetMoney() return G.purse end
	function G.GetInboxNumItems() return #G.mails, #G.mails end
	function G.GetInboxHeaderInfo(i)
		local m = G.mails[i]
		return m.item, "stationery" .. i, m.sender or "Bob-Realm", m.subject or "Hello", m.money or 0, m.cod or 0,
			m.days or 12.5, m.item and 1, m.read, nil, nil, nil, m.gm
	end

	function G.InboxItemCanDelete(i) return not G.mails[i].returns end

	-- Frames
	for _, name in ipairs({"MailFrame", "InboxFrame", "InboxFrameBg", "OpenMailFrame", "OpenMailFrameInset", "GameTooltip", "UIParent"}) do
		G.CreateFrame("Frame", name)
	end
	for i = 1, 7 do G.CreateFrame("Frame", "MailItem" .. i) end
	for _, key in ipairs({"PrevPageButton", "NextPageButton", "PageTurnIndicatorLeft", "PageTurnIndicatorRight"}) do
		G.InboxFrame[key] = G.CreateFrame("Button")
	end
	G.MailFrame.shown, G.MailFrame.width = false, 338
	function G.MailFrame:SetTitle(text) self.title = text end
	G.OpenMailFrame.Update = noop
	function G.OpenMailFrame:SetPortraitToAsset(asset) self.portrait = asset end
	-- Blizzard's inbox puts the stationery there for the mails on its page.
	function G.InboxFrame:Update()
		local id = self.openMailID
		if id and id >= 1 and id <= 7 then G.OpenMailFrame:SetPortraitToAsset("stationery" .. id) end
	end

	-- Settings page. G.settings holds the settings by their key in the saved table.
	G.settings, G.controls = {}, {}
	G.Settings = {}
	function G.Settings.RegisterVerticalLayoutCategory(name) return {name = name} end
	-- The page shows its elements when it opens.
	G.elements = {}
	function G.Settings.RegisterInitializer(_, initializer) table.insert(G.elements, initializer) end
	function G.Settings.CreateElementInitializer(template, data)
		assert(type(template) == "string" and data)
		return {}
	end
	function G.open_settings()
		for _, element in ipairs(G.elements) do
			if element.InitFrame then
				local frame = G.CreateFrame("EventFrame")
				frame.Label = frame:CreateFontString()
				element:InitFrame(frame)
				G.preview_container = frame
			end
		end
	end
	function G.CreateSettingsListSectionHeaderInitializer(name) return {name = name} end
	function G.Settings.RegisterAddOnCategory(category) G.settings_page = category.name end
	function G.Settings.RegisterAddOnSetting(_, variable, key, db, kind, name, default)
		assert(type(variable) == "string" and type(name) == "string" and type(default) == kind)
		if db[key] == nil then db[key] = default end
		local setting = {}
		function setting:SetValueChangedCallback(f) self.changed = f end
		function setting:SetValue(value)
			db[key] = value
			self.changed(self, value)
		end
		G.settings[key] = setting
		return setting
	end
	function G.Settings.CreateControlTextContainer()
		local data = {}
		return {
			Add = function(_, value, label) table.insert(data, {value = value, label = label}) end,
			GetData = function() return data end,
		}
	end
	function G.Settings.CreateCheckbox(_, setting) table.insert(G.controls, setting) end
	function G.Settings.CreateDropdown(_, setting, options)
		setting.options = options()
		table.insert(G.controls, setting)
	end

	G.tooltip = {}
	function G.GameTooltip:SetOwner() G.tooltip = {} end
	function G.GameTooltip:SetInboxItem() table.insert(G.tooltip, "item") end
	function G.GameTooltip:AddLine(text, r)
		assert(r == nil or type(r) == "number", "AddLine expects a number for red")
		table.insert(G.tooltip, text)
	end
	function G.GameTooltip_AddMoneyLine(_, money, red)
		table.insert(G.tooltip, money .. (red and " red" or " white"))
	end

	return G
end

function Frame:SetScript(name, f) self.scripts[name] = f end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:HasScript() return true end
function Frame:HookScript(name, hook)
	local original = self.scripts[name]
	self.scripts[name] = function(...)
		if original then original(...) end
		hook(...)
	end
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:Show()
	self.shown = true
	if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Frame:Hide()
	self.shown = false
	if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:IsShown() return self.shown end
Frame.IsVisible = Frame.IsShown
function Frame:IsOwned() return false end
function Frame:SetText(text) self.text = text end
function Frame:GetStringWidth() return #(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6 end
function Frame:SetFontObject(font) self.font = font end
function Frame:GetFont() return "font.ttf", 12, "" end
function Frame:GetWidth() return self.width or 0 end
function Frame:GetHeight() return self.height or 0 end
function Frame:SetHeight(height) self.height = height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetParent(parent) self.parent = parent end
function Frame:SetShown(shown) self.shown = shown end
function Frame:SetTexture(texture) self.texture = texture end
function Frame:SetTextColor(r, g, b) self.color = r .. "," .. g .. "," .. b end
function Frame:SetDesaturation(value) self.desaturation = value end
function Frame:SetChecked(checked) self.checked = checked end
function Frame:GetChecked() return self.checked end
function Frame:GetScrollPercentage() return self.scroll or 0 end
function Frame:RegisterCallback(_, callback) self.onScroll = callback end
function Frame:SetScrollPercentage(value)
	self.scroll = value
	if self.onScroll then self.onScroll() end
end
local function region() return setmetatable({scripts = {}, events = {}, shown = true}, frame_meta) end
Frame.CreateTexture, Frame.CreateFontString = region, region
Frame.GetHighlightTexture, Frame.GetCheckedTexture = region, region

-- prepare(G) runs before the addon loads, to set up mail or break something.
return function(prepare)
	local G, ns = new_env(), {}
	if prepare then prepare(G) end

	local function run(path)
		local chunk = assert(loadfile(ROOT .. path))
		setfenv(chunk, G)
		chunk(NAME, ns)
	end
	local function include(path)
		if not path:match("%.xml$") then return run(path) end
		local dir = path:match("^(.*/)") or ""
		local file = assert(io.open(ROOT .. path))
		local text = file:read("*a")
		file:close()
		for child in text:gmatch('file="(.-)"') do include(dir .. child:gsub("\\", "/")) end
	end
	for line in io.lines(ROOT .. NAME .. ".toc") do
		line = line:gsub("%s+$", ""):gsub("\\", "/")
		if line ~= "" and not line:match("^#") then include(line) end
	end

	G.fire("ADDON_LOADED", NAME)
	G.fire("PLAYER_LOGIN")

	function G.open_mailbox()
		G.MailFrame.shown = true
		G.fire("MAIL_SHOW")
	end
	-- What a row's money display says, without colors.
	function G.money(i)
		local money, parts = G.row(i).money, {}
		if money.label.text ~= "" then table.insert(parts, money.label.text) end
		if money.text.text ~= "" then table.insert(parts, money.text.text) end
		for n, unit in ipairs({"g", "s", "c"}) do
			local coin = money.coins[n]
			if coin.icon.shown then table.insert(parts, coin.text.text .. "[" .. unit .. "]") end
		end
		return (table.concat(parts, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	-- The visible list row that shows mail number i.
	function G.row(i)
		for _, f in ipairs(G.frames) do
			if f.index == i and f.shown then return f end
		end
	end
	function G.click(i)
		local row = G.row(i)
		row:SetChecked(not row:GetChecked())
		row.scripts.OnClick(row)
	end
	function G.hover(i)
		local row = G.row(i)
		row.scripts.OnEnter(row)
		row.scripts.OnLeave(row)
		return table.concat(G.tooltip, "|")
	end
	return G
end
