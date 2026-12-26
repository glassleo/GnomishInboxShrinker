local myname, ns = ...

-- The rows of the inbox list, also used for the preview on the settings page.

-- The rows always fill the same height, so larger rows means fewer of them.
-- `step` is how far the scrollbar's arrows move, `wheel` is for the mouse wheel.
ns.LIST_HEIGHT = 320
local LAYOUTS = {
	small = {
		rows = 16, icon = 17, step = 9, wheel = 3, lines = 2,
		font = "GameFontNormalSmall", moneyFont = "NumberFontNormal",
	},
	medium = {
		rows = 11, icon = 24, step = 6, wheel = 2, lines = 2,
		font = "GameFontNormalSmall2", moneyFont = "NumberFontNormal",
	},
	large = {
		rows = 8, icon = 34, step = 4, wheel = 2, lines = 3,
		font = "GameFontNormal", moneyFont = "NumberFontNormalLarge",
	},
}
ns.MAX_ROWS = LAYOUTS.small.rows

function ns.GetLayout()
	return LAYOUTS[ns.GetOption("rowSize")] or LAYOUTS[ns.defaults.rowSize]
end

local return_time_fmt     = "%s"
local delete_time_fmt     = "%s " .. CreateAtlasMarkup("services-icon-warning", 14, 14, 0, -1)
-- The start of the auction house's subjects, and what to show instead.
local SHORT_SUBJECTS = {
	AUCTION_SOLD_MAIL_SUBJECT = "Sold",
	AUCTION_EXPIRED_MAIL_SUBJECT = "Failed",
	AUCTION_WON_MAIL_SUBJECT = "Won",
}

local icon_ac = CreateAtlasMarkup("Professions-Crafting-Orders-Icon", 20, 20)


local function ShortTime(days, willDelete)
	local timeleft
	if days >= 1 then
		timeleft = math.floor(days).."d"
	elseif (days*24) >= 1 then
		timeleft = string.format("%.1fh", days*24)
	else
		timeleft = math.floor(days*24*60).."m"
	end
	if willDelete and ns.GetOption("expirationWarning") then
		timeleft = format(delete_time_fmt,timeleft)
	else
		timeleft = format(return_time_fmt,timeleft)
	end
	return timeleft
end


local function ExpandColor(c)
	return c.r, c.g, c.b
end


local function SetLayout(self, layout)
	self:SetHeight(ns.LIST_HEIGHT / layout.rows)
	self.icon:SetSize(layout.icon, layout.icon)
	self.sender:SetFontObject(layout.font)
	self.subject:SetFontObject(layout.font)
	self.subject:SetMaxLines(layout.lines)
	self.expire:SetFontObject(layout.font)
	self.money:SetFont(layout.moneyFont)
end


-- mail has icon, sender, subject, money, cod, daysLeft, willDelete, isRead and isOpen.
local function SetMail(self, mail)
	-- Separate realm from sender name
	local sender, realm = mail.sender or "|cff9d9d9dUnknown|r", nil
	if sender ~= "Great-father Winter" then
		sender, realm = strsplit("-", sender, 2)
	end

	local isAH = sender:find("Auction House", 1, true)
	local abbreviate = ns.GetOption("abbreviate")
	if abbreviate then
		sender = sender:gsub("Auction House", "AH"):gsub("Artisan's Consortium", icon_ac)
	end
	if ns.GetOption("showRealm") and (realm or "") ~= "" then
		sender = sender .. "|cff9d9d9d-" .. realm .. "|r"
	end
	self.sender:SetText(sender)

	local subject = mail.subject
	if abbreviate then
		for name, short in pairs(SHORT_SUBJECTS) do
			local start = _G[name] and _G[name]:match("[^:]+")
			if start then subject = subject:gsub(start, short) end
		end
	end
	self.subject:SetText(subject)

	self.icon:SetTexture(mail.icon)
	self.money:SetMoney(mail.money > 0 and mail.money or mail.cod, mail.money <= 0)
	self.expire:SetText(
		(mail.daysLeft >= 1 and "|cff00ff00" or "|cffff0000")..
		ShortTime(mail.daysLeft, mail.willDelete or isAH)
	)

	local grayOut = mail.isRead and not mail.isOpen and ns.GetOption("grayOutRead")
	if mail.isOpen then
		self.subject:SetTextColor(1,1,1)
		self.sender:SetTextColor(1,1,1)
	elseif grayOut then
		self.subject:SetTextColor(0.75,0.75,0.75)
		self.sender:SetTextColor(0.75,0.75,0.75)
	else
		self.subject:SetTextColor(ExpandColor(NORMAL_FONT_COLOR))
		self.sender:SetTextColor(ExpandColor(HIGHLIGHT_FONT_COLOR))
	end
	self.icon:SetDesaturation(grayOut and 1 or 0)
end


-- Leave the same room for the time on every row, so the coins line up.
function ns.AlignMoney(rows)
	local width = 0
	for _, row in ipairs(rows) do
		if row:IsShown() then width = math.max(width, row.expire:GetStringWidth()) end
	end
	for _, row in ipairs(rows) do
		row.money:SetPoint("RIGHT", -(width + 10), 0)
	end
end


function ns.NewRow(parent)
	local row = CreateFrame("CheckButton", nil, parent)

	row:SetHighlightTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
	row:GetHighlightTexture():SetTexCoord(0, 1, 0, 0.578125)

	row:SetCheckedTexture("Interface\\HelpFrame\\HelpFrameButton-Highlight")
	row:GetCheckedTexture():SetTexCoord(0, 1, 0, 0.578125)
	row:GetCheckedTexture():SetDrawLayer("BACKGROUND")

	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("LEFT", 4, 0)
	row.icon = icon

	local sender = row:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	sender:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	row.sender = sender

	local expire = row:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	expire:SetPoint("RIGHT", -4, 0)
	row.expire = expire

	local money = ns.NewMoneyFrame(row, "NumberFontNormal")
	row.money = money

	local subject = row:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
	subject:SetPoint("LEFT", sender, "RIGHT", 6, 0)
	subject:SetPoint("RIGHT", money, "LEFT", -6, 0)
	subject:SetJustifyH("LEFT")
	row.subject = subject

	row.SetLayout = SetLayout
	row.SetMail = SetMail

	return row
end
