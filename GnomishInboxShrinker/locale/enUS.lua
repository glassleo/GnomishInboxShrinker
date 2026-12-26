local myname, ns = ...
local L = LibStub("AceLocale-3.0"):NewLocale(myname, "enUS", true)

if not L then return end

-- dropdown entries
L["All Mail"] = true
L["All Gold"] = true
L["All Items"] = true
L["Selected Mail"] = true
L["Selected Gold"] = true
L["Selected Items"] = true

-- inbox summary
L["%d items in %d stacks"] = true
L["Attachments:"] = true
L["Enclosed:"] = true
L["Pending:"] = true
L["Costs:"] = true

-- tooltip
L["CoD Costs"] = true
L["Delayed Money"] = true
L["Attachments"] = true

-- button
L["Open"] = true

-- compatibility
L["Using the default inbox, because this version of the game is not supported yet."] = true

-- settings
L["Appearance"] = true
L["Size"] = true
L["The size of the rows in the inbox list"] = true
L["Small"] = true
L["Medium"] = true
L["Large"] = true
L["Money format"] = true
L["How gold, silver and copper are shown"] = true
L["Large numbers"] = true
L["How thousands are separated in large numbers"] = true
L["Gray out read mail"] = true
L["Shows mail you have already opened in gray"] = true
L["Abbreviations"] = true
L["Shortens auction house and crafting order mail, such as AH for Auction House and Sold for Auction successful"] = true
L["Expiration warning icon"] = true
L["Marks mail that is deleted, not returned to the sender, when it expires"] = true
L["Realm names"] = true
L["Shows the realm after the name of senders from other realms"] = true
L["Preview"] = true
