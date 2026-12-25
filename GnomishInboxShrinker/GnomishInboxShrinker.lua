--[[
	CheckInbox() - when called with mailbox open -> MAIL_INBOX_UPDATE event when done, information then available anywhere in world
	GetInboxNumItems() - how many mails do we have
	GetInboxHeaderInfo(index) - info on mail
	GetInboxInvoiceInfo(index) - is this an auction hous invoice?
	TakeInboxMoney(index) - get the money
	TakeInboxItem(index, attachIndex)
--]]

-- local function GetInboxNumItems() return 50, 200 end
-- local orig_GetInboxHeaderInfo = GetInboxHeaderInfo
-- local function GetInboxHeaderInfo(index)
-- 	return orig_GetInboxHeaderInfo(index % 2 + 1)
-- end
-- local function GetInboxHeaderInfo(index)
-- 	return orig_GetInboxHeaderInfo(1)
-- end
-- local function GetInboxHeaderInfo(index)
-- 	-- packageIcon, stationeryIcon, sender, subject, money, CODAmount, daysLeft, itemCount, wasRead, wasReturned, textCreated, canReply, isGM, itemQuantity
-- 	return nil, "Interface\\Icons\\INV_Scroll_03", "Alliance Auction House", "Auction successful: Rawr n stuff", 56789, 0, 29.123, nil,nil,nil, 1, nil,nil,nil
-- end


local myname, ns = ...

local ICONSIZE, NUMROWS, ROW_HEIGHT = 17, 16, 20

local BetterInbox = LibStub("AceAddon-3.0"):NewAddon(myname, "AceEvent-3.0", "AceHook-3.0", "AceTimer-3.0")

local L = LibStub("AceLocale-3.0"):GetLocale(myname)

local return_time_fmt     = "%s"
local delete_time_fmt     = "%s " .. CreateAtlasMarkup("services-icon-warning", 14, 14, 0, -1)
local _,_,auction_sold    = _G.AUCTION_SOLD_MAIL_SUBJECT:find("([^:]+)")
local _,_,auction_expired = _G.AUCTION_EXPIRED_MAIL_SUBJECT:find("([^:]+)")
local _,_,auction_won     = _G.AUCTION_WON_MAIL_SUBJECT:find("([^:]+)")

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


local function SetMoneyColor(color)
	SetMoneyFrameColor("GameTooltipMoneyFrame", color.r, color.g, color.b)
end


local function ExpandColor(c)
	return c.r, c.g, c.b
end


function BetterInbox:OnEnable()
	self:RegisterEvent("MAIL_SHOW")
	self:RegisterEvent("MAIL_INBOX_UPDATE")

	self:SecureHookScript(OpenMailFrame, "OnHide", "MAIL_INBOX_UPDATE")

	if MailFrame:IsVisible() then self:MAIL_SHOW() end
end


function BetterInbox:MAIL_SHOW()
	-- Check the replacement's dependencies before hiding the default inbox.
	if not InboxFrame.PrevPageButton or not InboxFrame.NextPageButton
		or not InboxFrameBg or type(OpenMailFrame.Update) ~= "function" then
		return
	end
	for i = 1, INBOXITEMS_TO_DISPLAY do
		if not _G["MailItem"..i] then return end
	end

	if self.SetupGUI then self:SetupGUI() end
	self:MAIL_INBOX_UPDATE()

	for i = 1, INBOXITEMS_TO_DISPLAY do
		_G["MailItem"..i]:Hide()
	end
	InboxFrame.PrevPageButton:Hide()
	InboxFrame.NextPageButton:Hide()
	InboxFrameBg:Hide()
	self.inboxList:Show()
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
		local offset = self.scroll:GetValue()

		self.scroll:SetMinMaxValues(0, math.max(0, numitems-NUMROWS))

		for i,row in pairs(rows) do
			local index = i + offset
			if index <= numitems then row:Update(index)
			else row:Hide() end
		end
	end
end


function BetterInbox:SetupGUI()
	local f = CreateFrame("Frame", nil, InboxFrame)
	f:Hide()
	f:SetPoint("TOPLEFT", 7, -61)
	f:SetPoint("TOPRIGHT", -13, -61)
	f:SetHeight(NUMROWS * ROW_HEIGHT) -- Match the full height of the visible mail rows.


	local scroll = ns.tekScrollBar(f, 2, 9)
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
			GameTooltip:AddLine(COD_AMOUNT, "", 1, 1, 1)
			SetTooltipMoney(GameTooltip, self.cod)
			if self.cod > GetMoney() then SetMoneyColor(RED_FONT_COLOR)
			else SetMoneyColor(HIGHLIGHT_FONT_COLOR) end
		end

		GameTooltip:Show()
	end

	local function OnLeave()
		GameTooltip:Hide()
		SetMoneyColor(HIGHLIGHT_FONT_COLOR)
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
		self.icon:SetTexture((not isGM and packageIcon) or stationeryIcon)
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

		-- SetItemButtonCount(button, itemQuantity)

		if InboxFrame.openMailID == i then
			self:SetChecked(true)
			--SetPortraitToTexture(OpenMailFrameIcon, stationeryIcon)
		else
			self:SetChecked(false)
		end

		if InboxFrame.openMailID == i then
			self.subject:SetTextColor(1,1,1)
			self.sender:SetTextColor(1,1,1)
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

	scroll:SetMinMaxValues(0, GetInboxNumItems())
	scroll:SetValue(0)

	self.inboxList = f
	self.SetupGUI = nil
end