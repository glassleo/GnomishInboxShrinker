local myname, ns = ...

local L = LibStub("AceLocale-3.0"):GetLocale(myname)

local PADDING = 4

local function AuctionSubject(subject, item)
	return (subject or "%s"):format(item)
end

local MAILS = {
	{
		icon = "Interface\\Icons\\INV_Misc_Coin_01", sender = "Auction House",
		subject = AuctionSubject(AUCTION_SOLD_MAIL_SUBJECT, "Linen Cloth"),
		money = 123456789, cod = 0, daysLeft = 29.5,
	},
	{
		icon = "Interface\\Icons\\INV_Fabric_Silk_03", sender = "Auction House",
		subject = AuctionSubject(AUCTION_WON_MAIL_SUBJECT, "Bolt of Silk Cloth"),
		money = 0, cod = 0, daysLeft = 0.5,
	},
	{
		icon = "Interface\\Icons\\INV_Potion_54", sender = "Jaina-Proudmoore",
		subject = "The potions you asked for, and a few extra",
		money = 0, cod = 25075, daysLeft = 2.5, willReturn = true,
	},
	{
		icon = "Interface\\Icons\\INV_Letter_15", sender = "Thrall",
		subject = "Thank you!",
		money = 1200, cod = 0, daysLeft = 12.5, isRead = true,
	},
}


-- Updates the rows to the current options.
local function Update(self)
	local layout = ns.GetLayout()
	for i, row in ipairs(self.rows) do
		row:SetLayout(layout)
		row:SetMail(MAILS[i])
	end
	ns.AlignMoney(self.rows)
	self:SetHeight(ns.LIST_HEIGHT / layout.rows * #MAILS + PADDING * 2)
end


-- Rows like the ones in the inbox, but with sample mails and no clicking.
local function NewPreview()
	local frame = CreateFrame("Frame", nil, UIParent, "InsetFrameTemplate")
	frame:SetSize(MailFrame:GetWidth(), 1) -- as wide as the mail window

	frame.rows = {}
	for i in ipairs(MAILS) do
		local row = ns.NewRow(frame)
		row:EnableMouse(false)

		if i == 1 then row:SetPoint("TOPLEFT", PADDING, -PADDING)
		else row:SetPoint("TOPLEFT", frame.rows[i-1], "BOTTOMLEFT") end
		row:SetPoint("RIGHT", -PADDING, 0)

		frame.rows[i] = row
	end

	frame.Update = Update
	frame:Update()

	return frame
end


-- Adds the preview to the settings page. Returns a function that updates it.
function ns.AddPreview(category)
	local preview = NewPreview()
	preview:Hide()

	local initializer = Settings.CreateElementInitializer("GnomishInboxShrinkerPreviewTemplate", {name = L["Preview"]})

	function initializer:GetExtent()
		return preview:GetHeight()
	end

	local container
	function initializer:InitFrame(frame)
		container = frame
		frame.Label:SetText(L["Preview"])
		preview:SetParent(frame)
		preview:ClearAllPoints()
		preview:SetPoint("TOPLEFT", frame, "TOP", -46, 0)
		preview:Show()
	end

	Settings.RegisterInitializer(category, initializer)

	return function()
		preview:Update()
		if container then container:SetHeight(preview:GetHeight()) end
	end
end
