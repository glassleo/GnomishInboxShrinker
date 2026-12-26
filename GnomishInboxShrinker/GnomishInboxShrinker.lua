--[[
	CheckInbox() - when called with mailbox open -> MAIL_INBOX_UPDATE event when done, information then available anywhere in world
	GetInboxNumItems() - how many mails do we have
	GetInboxHeaderInfo(index) - info on mail
	GetInboxInvoiceInfo(index) - is this an auction hous invoice?
	TakeInboxMoney(index) - get the money
	TakeInboxItem(index, attachIndex)
--]]

local myname, ns = ...

local BetterInbox = LibStub("AceAddon-3.0"):NewAddon(myname, "AceEvent-3.0", "AceHook-3.0")

local L = LibStub("AceLocale-3.0"):GetLocale(myname)

local function GetMailIcon(index)
	local packageIcon, stationeryIcon, _, _, _, _, _, _, _, _, _, _, isGM = GetInboxHeaderInfo(index)
	return (not isGM and packageIcon) or stationeryIcon
end


-- Everything the replacement needs from Blizzard's UI, as dotted global names.
local REQUIRED = {
	["function"] = {
		"AutoLootMailItem", "BreakUpLargeNumbers", "GameTooltip.SetInboxItem", "GameTooltip_AddMoneyLine",
		"GetCVarBool", "GetInboxHeaderInfo", "GetInboxItem", "GetInboxItemLink", "GetInboxNumItems",
		"GetMoney", "GetMoneyString", "HideUIPanel", "InboxFrame.Update", "InboxItemCanDelete",
		"IsModifiedClick", "MailFrame.SetTitle",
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


function BetterInbox:OnInitialize()
	-- The inbox works with the default options if this fails.
	xpcall(ns.CreateSettingsPage, geterrorhandler(), function()
		if self.inboxList then
			self:ApplyLayout()
			self:MAIL_INBOX_UPDATE()
		end
	end)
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
		txt = txt .. " (".. ns.BreakUpNumber(numitems) .. "/".. ns.BreakUpNumber(totalitems) .. ")"
	elseif numitems > 0 then txt = txt .. " (".. ns.BreakUpNumber(numitems) .. ")" end
	if attachments > 0 then txt = txt .. " - ".. ns.BreakUpNumber(attachments) .. " Items" end
	if cash > 0 then txt = txt .. " - ".. ns.GetMoneyText(cash) end
	if InboxFrame:IsShown() then MailFrame:SetTitle(txt) end

	self:UpdateInboxScroll()
end


local rows = {}
function BetterInbox:UpdateInboxScroll()
	if self.scroll then
		local numitems = GetInboxNumItems()
		self.scroll:SetItemCount(numitems)
		local offset = self.scroll:GetValue()

		local visible = ns.GetLayout().rows
		for i,row in ipairs(rows) do
			local index = i + offset
			if i <= visible and index <= numitems then row:Update(index)
			else row:Hide() end
		end
		ns.AlignMoney(rows)
		self:UpdatePortrait()
	end
end


function BetterInbox:ApplyLayout()
	local layout = ns.GetLayout()
	self.scroll:SetRows(layout.rows, layout.step)
	for _,row in ipairs(rows) do row:SetLayout(layout) end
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
	f:SetHeight(ns.LIST_HEIGHT)


	local scroll = ns.tekScrollBar(f, 2)
	self.scroll = scroll
	function scroll.OnValueChanged(self, value)
		BetterInbox:UpdateInboxScroll()
	end

	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(self, val)
		scroll:SetValue(scroll:GetValue() - val * ns.GetLayout().wheel)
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
		local _, _, sender, subject, money, CODAmount, daysLeft, itemCount, wasRead = GetInboxHeaderInfo(i)
		local isOpen = InboxFrame.openMailID == i

		self.index = i
		self.hasItem = itemCount
		self.itemCount = itemCount
		self.cod = CODAmount > 0 and CODAmount or nil

		self:SetChecked(isOpen)
		self:SetMail({
			icon = GetMailIcon(i), sender = sender, subject = subject, money = money, cod = CODAmount,
			daysLeft = daysLeft, willReturn = not InboxItemCanDelete(i), isRead = wasRead, isOpen = isOpen,
		})

		if GameTooltip:IsOwned(self) then OnEnter(self) end
		self:Show()
	end


	for i=1,ns.MAX_ROWS do
		local row = ns.NewRow(f)

		if i == 1 then row:SetPoint("TOPLEFT")
		else row:SetPoint("TOPLEFT", rows[i-1], "BOTTOMLEFT") end
		row:SetPoint("RIGHT", scroll, "LEFT", -3, 0)

		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", OnClick)
		row:SetScript("OnEnter", OnEnter)
		row:SetScript("OnLeave", OnLeave)
		row.Update = Update

		rows[i] = row
	end

	self:ApplyLayout()
	scroll:SetItemCount(GetInboxNumItems())
	scroll:SetValue(0)

	-- The default inbox sets the portrait to the stationery icon when it updates.
	self:SecureHook(InboxFrame, "Update", "UpdatePortrait")

	self.inboxList = f
end