local myname, ns = ...

-- Money display, with the same formats as Gnomish Vendor Shrinker.

local COIN_GAP, NUMBER_GAP = 2, 4
local COINS = {
	{atlas = "coin-gold", value = 10000},
	{atlas = "coin-silver", value = 100},
	{atlas = "coin-copper", value = 1},
}
local G, S, C = "|cffffd700", "|cffc7c7cf", "|cffeda55f"


-- Like BreakUpLargeNumbers, but with spaces: 1 234 567
local function BreakUpWithSpaces(amount)
	local text = format("%d", amount)
	local first = (#text - 1) % 3 + 1
	return text:sub(1, first) .. text:sub(first + 1):gsub("%d%d%d", " %0")
end


-- The separator defaults to the one picked in the options.
function ns.BreakUpNumber(amount, separator)
	if (separator or ns.GetOption("separator")) == "space" then return BreakUpWithSpaces(amount) end
	return BreakUpLargeNumbers(amount)
end


local function Split(money)
	return floor(money / 10000), floor(money / 100) % 100, money % 100
end


-- 1,234.56.78, without silver and copper on very large amounts
local function Numbers(money)
	local g, s, c = Split(money)
	local gold = G .. ns.BreakUpNumber(g)
	local full = GetCVarBool("colorblindMode")

	if g > 0 then
		if not full and (g > 99999 or (s == 0 and c == 0)) then return gold .. "|r" end
		if not full and c == 0 then return format("%s.%s%02d|r", gold, S, s) end
		return format("%s.%s%02d.%s%02d|r", gold, S, s, C, c)
	elseif s > 0 then
		if not full and c == 0 then return format("%s.%s%02d|r", gold, S, s) end
		return format("%s%d.%s%02d|r", S, s, C, c)
	end
	return format("%s%d|r", C, c)
end


-- 1,234g 56s 78c, without silver and copper on very large amounts
local function Labels(money)
	local g, s, c = Split(money)
	if g > 99999 then s, c = 0, 0 end

	local parts = {}
	if g > 0 then tinsert(parts, G .. ns.BreakUpNumber(g) .. "g|r") end
	if s > 0 then tinsert(parts, S .. s .. "s|r") end
	if c > 0 then tinsert(parts, C .. c .. "c|r") end
	return table.concat(parts, " ")
end


-- Rounds to whole gold, or to whole silver below 1 gold. Money you receive is
-- rounded down and money you pay is rounded up, so neither looks better than it is.
local function Round(money, up)
	local unit = money >= 10000 and 10000 or money >= 100 and 100 or 1
	return (up and math.ceil or floor)(money / unit) * unit
end


-- The formats with `text` are drawn as that text, the others with coins.
local FORMATS = {
	coins = {},
	rounded = {round = true},
	numbers = {text = Numbers},
	labels = {text = Labels},
}


local function GetFormat(name)
	return FORMATS[name or ns.GetOption("moneyFormat")] or FORMATS[ns.defaults.moneyFormat]
end


-- Returns money as text, with the coins as icons in it (or letters in colorblind mode).
function ns.GetMoneyText(money, name, up)
	local style = GetFormat(name)
	if style.round then money = Round(money, up) end
	if style.text then return style.text(money) end

	-- The first number is the only one that can be large.
	local text = GetMoneyString(money):gsub("^%d+", function(amount)
		return ns.BreakUpNumber(tonumber(amount))
	end)
	return text
end


-- The coins are separate textures. The game measures text with icons inside it
-- wrong, and the coins wouldn't line up from row to row.
local function SetCoins(self, money)
	local x, last = 0, 0
	for i = 3, 1, -1 do
		local coin, value = self.coins[i], COINS[i].value
		local amount = floor(money / value)
		if i > 1 then amount = amount % 100 end

		coin.icon:SetShown(amount > 0)
		coin.text:SetShown(amount > 0)
		if amount > 0 then
			if x > 0 then x = x + NUMBER_GAP end
			coin.icon:SetPoint("RIGHT", -x, 0)
			x = x + self.coinSize + COIN_GAP

			-- Reserve two digits, so the next coin is in the same place on every row.
			coin.text:SetText("00")
			local width = coin.text:GetStringWidth()
			coin.text:SetText(ns.BreakUpNumber(amount))
			coin.text:SetPoint("RIGHT", -x, 0)

			last = x + coin.text:GetStringWidth()
			x = x + math.max(width, coin.text:GetStringWidth())
		end
	end
	return last
end


local function SetMoney(self, money, isCOD)
	for _, coin in ipairs(self.coins) do
		coin.icon:Hide()
		coin.text:Hide()
	end
	self.text:SetText("")
	self.label:SetText("")

	local width = 0
	if money > 0 then
		local style = GetFormat()
		if style.text or GetCVarBool("colorblindMode") then
			self.text:SetText(ns.GetMoneyText(money, nil, isCOD))
			width = self.text:GetStringWidth()
		else
			if style.round then money = Round(money, isCOD) end
			width = SetCoins(self, money)
		end

		if isCOD then
			self.label:SetText("|cffff0000COD|r")
			self.label:SetPoint("RIGHT", -(width + NUMBER_GAP), 0)
			width = width + NUMBER_GAP + self.label:GetStringWidth()
		end
	end
	self:SetWidth(math.max(width, 1))
end


local function SetFont(self, font)
	self.text:SetFontObject(font)
	self.label:SetFontObject(font)
	local _, height = self.text:GetFont()
	self.coinSize = floor(height + 0.5) - 1
	for _, coin in ipairs(self.coins) do
		coin.text:SetFontObject(font)
		coin.icon:SetSize(self.coinSize, self.coinSize)
	end
end


function ns.NewMoneyFrame(parent, font)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(1, 16)

	frame.text = frame:CreateFontString(nil, "ARTWORK", font)
	frame.text:SetPoint("RIGHT")
	frame.label = frame:CreateFontString(nil, "ARTWORK", font)

	frame.coins = {}
	for i, info in ipairs(COINS) do
		local icon = frame:CreateTexture(nil, "ARTWORK")
		icon:SetAtlas(info.atlas)
		frame.coins[i] = {icon = icon, text = frame:CreateFontString(nil, "ARTWORK", font)}
	end

	frame.SetFont = SetFont
	frame.SetMoney = SetMoney
	frame:SetFont(font)

	return frame
end
