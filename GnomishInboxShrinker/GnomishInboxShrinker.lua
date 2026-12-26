--[[
	CheckInbox() - when called with mailbox open -> MAIL_INBOX_UPDATE event when done, information then available anywhere in world
	GetInboxNumItems() - how many mails do we have
	GetInboxHeaderInfo(index) - info on mail
	GetInboxInvoiceInfo(index) - is this an auction hous invoice?
	TakeInboxMoney(index) - get the money
	TakeInboxItem(index, attachIndex)
--]]

local myname, ns = ...

local ICONSIZE, NUMROWS, ROW_HEIGHT = 17, 16, 20

local BetterInbox = LibStub("AceAddon-3.0"):NewAddon(myname, "AceEvent-3.0", "AceHook-3.0")

local L = LibStub("AceLocale-3.0"):GetLocale(myname)

local return_time_fmt     = "%s"
local delete_time_fmt     = "%s " .. CreateAtlasMarkup("services-icon-warning", 14, 14, 0, -1)
local _,_,auction_sold    = (_G.AUCTION_SOLD_MAIL_SUBJECT or ""):find("([^:]+)")
local _,_,auction_expired = (_G.AUCTION_EXPIRED_MAIL_SUBJECT or ""):find("([^:]+)")
local _,_,auction_won     = (_G.AUCTION_WON_MAIL_SUBJECT or ""):find("([^:]+)")

local coin_gold, coin_silver, coin_copper = CreateAtlasMarkup("auctionhouse-icon-coin-gold"), CreateAtlasMarkup("auctionhouse-icon-coin-silver"), CreateAtlasMarkup("auctionhouse-icon-coin-copper")
local icon_ah = CreateAtlasMarkup("Auctioneer", 20, 20)
local icon_ac = CreateAtlasMarkup("Professions-Crafting-Orders-Icon", 20, 20)

local function GSC(money)
	if not money then return end
	if money < 100 then
        money = money .. " " .. coin_copper
    elseif money < 10000 then
        local copper = money % 100
        money = floor(money / 100) .. " " .. coin_silver
        if copper > 0 then
            money = money .. "  " .. copper .. " " .. coin_copper
        end
    elseif money < 1000000 then
        local silver = floor((money % 10000) / 100)
        money = floor(money / 100 / 100) .. " " .. coin_gold
        if silver > 0 then
            money = money .. "  " .. silver .. " " .. coin_silver
        end
    else
        money = FormatLargeNumber(floor(money / 100 / 100)) .. " " .. coin_gold
    end
    return money
end


local function ShortTime(days, willDelete)
	local timeleft
	if days >= 1 then
		timeleft = math.floor(days).."d"
	elseif (days*24) >= 1 then
		timeleft = string.format("%.1fh", days*24)
	else
		timeleft = math.floor(days*24*60).."m"
	end
	if willDelete then
		timeleft = format(delete_time_fmt,timeleft)
	else
		timeleft = format(return_time_fmt,timeleft)
	end
	return timeleft
end


local function ExpandColor(c)
	return c.r, c.g, c.b
end


local function GetMailIcon(index)
	local packageIcon, stationeryIcon, _, _, _, _, _, _, _, _, _, _, isGM = GetInboxHeaderInfo(index)
	return (not isGM and packageIcon) or stationeryIcon
end


-- Everything the replacement needs from Blizzard's UI, as dotted global names.
local REQUIRED = {
	["function"] = {
		"AutoLootMailItem", "FormatLargeNumber", "GameTooltip.SetInboxItem", "GameTooltip_AddMoneyLine",
		"GetInboxHeaderInfo", "GetInboxItem", "GetInboxItemLink", "GetInboxNumItems", "GetMoney",
		"HideUIPanel", "InboxFrame.Update", "IsModifiedClick", "MailFrame.SetTitle",
		"OpenMailFrame.SetPortraitToAsset", "OpenMailFrame.Update", "PlaySound", "ShowUIPanel",
	},
	["number"] = {"ATTACHMENTS_MAX_RECEIVE", "INBOXITEMS_TO_DISPLAY"},
	["string"] = {
		"AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_WON_MAIL_SUBJECT",
		"COD_AMOUNT", "INBOX", "MAIL_MULTIPLE_ITEMS", "ScrollBarMixin.Event.OnScroll",
	},
	["table"] = {
		"HIGHLIGHT_FONT_COLOR", "InboxFrame.NextPageButton", "InboxFrame.PrevPageButton", "InboxFrameBg",
		"NORMAL_FONT_COLOR", "OpenMailFrameInset",
	},
}


local function FindGlobal(path)
	local value = _G
	for key in path:gmatch("[^.]+") do
		if type(value) ~= "table" then return nil end
		value = value[key]
	end
	return value
end


-- Returns the name of the first thing that is missing, or nil if all is well.
local function FindMissing()
	for expected, paths in pairs(REQUIRED) do
		for _, path in ipairs(paths) do
			if type(FindGlobal(path)) ~= expected then return path end
		end
	end
	for i = 1, INBOXITEMS_TO_DISPLAY do
		if not _G["MailItem"..i] then return "MailItem"..i end
	end
end


function BetterInbox:OnEnable()
	self:RegisterEvent("MAIL_SHOW")

	if MailFrame and MailFrame:IsVisible() then self:MAIL_SHOW() end
end


function BetterInbox:MAIL_SHOW()
	if self.SetupGUI and not self:Activate() then return end

	self:MAIL_INBOX_UPDATE()
	self:HideDefaultInbox()
	self.inboxList:Show()
end


-- Build the replacement. If that isn't possible, leave the default inbox alone.
function BetterInbox:Activate()
	local missing = FindMissing()
	if not missing then
		-- Errors still reach the error handler, so they can be reported.
		local ok = xpcall(function()
			self:SetupGUI()
			self:MAIL_INBOX_UPDATE()
		end, geterrorhandler())
		if ok then
			self:RegisterEvent("MAIL_INBOX_UPDATE")
			self:SecureHookScript(OpenMailFrame, "OnHide", "MAIL_INBOX_UPDATE")
			self.SetupGUI = nil
			return true
		end
	end

	self:UnhookAll()
	self:UnregisterAllEvents()
	print("|cff33ff99Gnomish Inbox Shrinker|r: " .. L["Using the default inbox, because this version of the game is not supported yet."]
		.. (missing and " (" .. missing .. ")" or ""))
end


function BetterInbox:HideDefaultInbox()
	for i = 1, INBOXITEMS_TO_DISPLAY do
		_G["MailItem"..i]:Hide()
	end
	InboxFrameBg:Hide()

	-- Blizzard shows page controls again when switching to or from gamepad mode.
	for _, key in ipairs({"PrevPageButton", "NextPageButton", "PageTurnIndicatorLeft", "PageTurnIndicatorRight"}) do
		local control = InboxFrame[key]
		if control then
			control:Hide()
			if not self:IsHooked(control, "OnShow") then
				self:SecureHookScript(control, "OnShow", control.Hide)
			end
		end
	end
end


function BetterInbox:MAIL_INBOX_UPDATE()
	-- Update title
	local numitems, totalitems = GetInboxNumItems()
	local numread, cash, attachments = 0, 0, 0
	for i=1,numitems do
		local _, _, _, _, money, _, _, itemCount, wasRead = GetInboxHeaderInfo(i)
		if wasRead then numread = numread + 1 end
		cash = cash + money
		if (itemCount or 0) > 0 then
			for j=1,ATTACHMENTS_MAX_RECEIVE do
				local name, itemID, itemTexture, count, quality, canUse = GetInboxItem(i,j)
				if name then attachments = attachments + count end
			end
		end
	end

	local txt = INBOX
	if totalitems > numitems then
		txt = txt .. " (".. FormatLargeNumber(numitems) .. "/".. FormatLargeNumber(totalitems) .. ")"
	elseif numitems > 0 then txt = txt .. " (".. FormatLargeNumber(numitems) .. ")" end
	if attachments > 0 then txt = txt .. " - ".. FormatLargeNumber(attachments) .. " Items" end
	if cash > 0 then txt = txt .. " - ".. GSC(cash) end
	if InboxFrame:IsShown() then MailFrame:SetTitle(txt) end

	self:UpdateInboxScroll()
end


local rows = {}
function BetterInbox:UpdateInboxScroll()
	if self.scroll then
		local numitems = GetInboxNumItems()
		self.scroll:SetItemCount(numitems)
		local offset = self.scroll:GetValue()

		for i,row in pairs(rows) do
			local index = i + offset
			if index <= numitems then row:Update(index)
			else row:Hide() end
		end
		self:UpdatePortrait()
	end
end


-- Show the open mail's list icon in the Open Mail window.
function BetterInbox:UpdatePortrait()
	local index = InboxFrame.openMailID
	if index and index > 0 and index <= GetInboxNumItems() then
		OpenMailFrame:SetPortraitToAsset(GetMailIcon(index))
	end
end


function BetterInbox:SetupGUI()
	local f = CreateFrame("Frame", nil, InboxFrame)
	f:Hide()
	f:SetPoint("TOPLEFT", 7, -61)
	f:SetPoint("TOPRIGHT", -13, -61)
	f:SetHeight(NUMROWS * ROW_HEIGHT) -- Match the full height of the visible mail rows.


	local scroll = ns.tekScrollBar(f, 2, 9, NUMROWS)
	self.scroll = scroll
	function scroll.OnValueChanged(self, value)
		BetterInbox:UpdateInboxScroll()
	end

	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(self, val)
		scroll:SetValue(scroll:GetValue() - val*3)
	end)


	local function OnEnter(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")

		if self.hasItem then
			if self.itemCount == 1 then GameTooltip:SetInboxItem(self.index)
			else
				GameTooltip:AddLine(MAIL_MULTIPLE_ITEMS.." ("..self.itemCount..")")
				GameTooltip:AddLine(" ")
				for j=1, ATTACHMENTS_MAX_RECEIVE do
					local name, itemID, itemTexture, count = GetInboxItem(self.index, j)
					if name then
						if count > 1 then
							GameTooltip:AddLine(GetInboxItemLink(self.index, j).. "x".. count)
						else
							GameTooltip:AddLine(GetInboxItemLink(self.index, j))
						end
					end
				end
			end
		end

		if self.cod then
			if self.hasItem then GameTooltip:AddLine(" ") end
			GameTooltip:AddLine(COD_AMOUNT)
			GameTooltip_AddMoneyLine(GameTooltip, self.cod, self.cod > GetMoney())
		end

		GameTooltip:Show()
	end

	local function OnLeave()
		GameTooltip:Hide()
	end

	local function OnClick(self, ...)
		if IsModifiedClick("MAILAUTOLOOTTOGGLE")
			and select(6, GetInboxHeaderInfo(self.index)) <= 0 then
			AutoLootMailItem(self.index)
		end

		if self:GetChecked() then
			InboxFrame.openMailID = self.index
			OpenMailFrame.updateButtonPositions = true
			OpenMailFrame:Update()
			ShowUIPanel(OpenMailFrame)
			OpenMailFrameInset:SetPoint("TOPLEFT", 4, -80)
			PlaySound(829)
		else
			InboxFrame.openMailID = 0
			HideUIPanel(OpenMailFrame)
		end
		BetterInbox:UpdateInboxScroll()
	end

	local function Update(self, i)
		local packageIcon, stationeryIcon, sender, subject, money, CODAmount,
			daysLeft, itemCount, wasRead, wasReturned, textCreated, canReply, isGM,
			itemQuantity = GetInboxHeaderInfo(i)

		-- Separate realm from sender name
		local senderRealm = ""

		if sender ~= "Great-father Winter" then
			sender, senderRealm = strsplit("-", sender or "", 2)
		end

		subject = subject:gsub(auction_sold, "Sold")
		subject = subject:gsub(auction_expired, "Failed")
		subject = subject:gsub(auction_won, "Won")

		self.subject:SetText(subject)
		self.icon:SetTexture(GetMailIcon(i))
		local sender, isAH = (sender or "|cff9d9d9dUnknown|r"):gsub("Auction House", "AH")
		sender = sender:gsub("Artisan's Consortium", icon_ac)
		isAH = isAH > 0
		self.sender:SetText(sender)
		self.money:SetText(
			money > 0 and GSC(money)
			or CODAmount > 0 and ("|cffff0000COD (".. GSC(CODAmount).. "|cffff0000)")
			or ""
		)

		-- Format expiration time
		self.expire:SetText(
			(daysLeft >= 1 and "|cff00ff00" or "|cffff0000")..
			ShortTime(daysLeft, (wasReturned or isGM or isAH))
		)

		self.index = i

		self.hasItem = itemCount
		self.itemCount = itemCount
		self.cod = CODAmount > 0 and CODAmount or nil

		-- SetItemButtonCount(button, itemQuantity)

		if InboxFrame.openMailID == i then
			self:SetChecked(true)
		else
			self:SetChecked(false)
		end

		if InboxFrame.openMailID == i then
			self.subject:SetTextColor(1,1,1)
			self.sender:SetTextColor(1,1,1)
			self.icon:SetDesaturation(0)
		elseif wasRead then
			self.subject:SetTextColor(0.75,0.75,0.75)
			self.sender:SetTextColor(0.75,0.75,0.75)
			self.icon:SetDesaturation(1)
		else
			self.subject:SetTextColor(ExpandColor(NORMAL_FONT_COLOR))
			self.sender:SetTextColor(ExpandColor(HIGHLIGHT_FONT_COLOR))
			self.icon:SetDesaturation(0)
		end

		if GameTooltip:IsOwned(self) then OnEnter(self) end
		self:Show()
	end


	local function cfs(parent, font)
		return parent:CreateFontString(nil, "BACKGROUND", font)
	end

	for i=1,NUMROWS do
		local row = CreateFrame("CheckButton", nil, f)
		row:SetHeight(ROW_HEIGHT)

		row:SetHighlightTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
		row:GetHighlightTexture():SetTexCoord(0, 1, 0, 0.578125)

		row:SetCheckedTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
		row:GetCheckedTexture():SetTexCoord(0, 1, 0, 0.578125)
		row:GetCheckedTexture():SetDrawLayer("BACKGROUND")

		if i == 1 then row:SetPoint("TOPLEFT")
		else row:SetPoint("TOPLEFT", rows[i-1], "BOTTOMLEFT") end
		row:SetPoint("RIGHT", scroll, "LEFT", -3, 0)

		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", OnClick)
		row:SetScript("OnEnter", OnEnter)
		row:SetScript("OnLeave", OnLeave)
		row.Update = Update

		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetWidth(ICONSIZE)
		icon:SetHeight(ICONSIZE)
		icon:SetPoint("LEFT", 4, 0)
		row.icon = icon

		local sender = cfs(row, "GameFontHighlightSmall")
		sender:SetPoint("LEFT", icon, "RIGHT", 6, 0)
		row.sender = sender

		local expire = cfs(row, "GameFontHighlightSmallRight")
		expire:SetPoint("RIGHT", -4, 0)
		row.expire = expire

		local money = cfs(row, "GameFontHighlightSmall")
		money:SetPoint("RIGHT", expire, "LEFT", -3, 0)
		row.money = money

		local subject = cfs(row, "GameFontHighlightSmall")
		subject:SetPoint("LEFT", sender, "RIGHT", 6, 0)
		subject:SetPoint("RIGHT", money, "LEFT", -6, 0)
		subject:SetJustifyH("LEFT")
		row.subject = subject

		rows[i] = row
	end

	scroll:SetItemCount(GetInboxNumItems())
	scroll:SetValue(0)

	-- The default inbox sets the portrait to the stationery icon when it updates.
	self:SecureHook(InboxFrame, "Update", "UpdatePortrait")

	self.inboxList = f
end