local myname, ns = ...

local L = LibStub("AceLocale-3.0"):GetLocale(myname)

ns.defaults = {
	rowSize = "small",
	moneyFormat = "coins",
	separator = "comma",
	grayOutRead = true,
	abbreviate = true,
	expirationWarning = true,
	showRealm = false,
}

-- The money formats are shown as this amount in the dropdown. It's too small to
-- have a separator, since that is a setting of its own.
local SAMPLE_MONEY = 1234567
local MONEY_FORMATS = {"coins", "rounded", "numbers", "labels"}

local SAMPLE_NUMBER = 1234567
local SEPARATORS = {"comma", "space"}


-- Read an option. Works before the settings page exists, and without one.
function ns.GetOption(key)
	local db = GnomishInboxShrinkerDB
	if type(db) == "table" and db[key] ~= nil then return db[key] end
	return ns.defaults[key]
end


-- Add a page under Options > AddOns. onChanged runs after every change.
function ns.CreateSettingsPage(onChanged)
	if type(GnomishInboxShrinkerDB) ~= "table" then GnomishInboxShrinkerDB = {} end

	local UpdatePreview
	local function OnChanged()
		onChanged()
		if UpdatePreview then UpdatePreview() end
	end

	local category = Settings.RegisterVerticalLayoutCategory("Gnomish Inbox Shrinker")

	local function Register(key, name)
		local default = ns.defaults[key]
		local setting = Settings.RegisterAddOnSetting(category, myname .. "_" .. key, key,
			GnomishInboxShrinkerDB, type(default), name, default)
		setting:SetValueChangedCallback(OnChanged)
		return setting
	end

	-- choices is a list of {value, label} pairs.
	local function AddDropdown(key, name, tooltip, choices)
		Settings.CreateDropdown(category, Register(key, name), function()
			local container = Settings.CreateControlTextContainer()
			for _, choice in ipairs(choices) do container:Add(choice[1], choice[2]) end
			return container:GetData()
		end, tooltip)
	end

	local function AddCheckbox(key, name, tooltip)
		Settings.CreateCheckbox(category, Register(key, name), tooltip)
	end

	Settings.RegisterInitializer(category, CreateSettingsListSectionHeaderInitializer(L["Appearance"]))
	AddDropdown("rowSize", L["Size"], L["The size of the rows in the inbox list"],
		{{"small", L["Small"]}, {"medium", L["Medium"]}, {"large", L["Large"]}})

	local formats = {}
	for _, name in ipairs(MONEY_FORMATS) do
		tinsert(formats, {name, ns.GetMoneyText(SAMPLE_MONEY, name)})
	end
	AddDropdown("moneyFormat", L["Money format"], L["How gold, silver and copper are shown"], formats)

	local separators = {}
	for _, separator in ipairs(SEPARATORS) do
		tinsert(separators, {separator, ns.BreakUpNumber(SAMPLE_NUMBER, separator)})
	end
	AddDropdown("separator", L["Large numbers"], L["How thousands are separated in large numbers"], separators)

	AddCheckbox("grayOutRead", L["Gray out read mail"],
		L["Shows mail you have already opened in gray"])
	AddCheckbox("abbreviate", L["Abbreviations"],
		L["Shortens auction house and crafting order mail, such as AH for Auction House and Sold for Auction successful"])
	AddCheckbox("expirationWarning", L["Expiration warning icon"],
		L["Marks mail that is deleted, not returned to the sender, when it expires"])
	AddCheckbox("showRealm", L["Realm names"],
		L["Shows the realm after the name of senders from other realms"])

	-- The options still work if the preview fails.
	xpcall(function() UpdatePreview = ns.AddPreview(category) end, geterrorhandler())

	Settings.RegisterAddOnCategory(category)
end
