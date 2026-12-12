
assert(BigWigs, "BigWigs not found!")

------------------------------
--      Are you local?      --
------------------------------

local L = AceLibrary("AceLocale-2.2"):new("BigWigsOptions")
local tablet = AceLibrary("Tablet-2.0")

----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function() return {
	["|cff00ff00Module running|r"] = true,
	["|cffeda55fClick|r to reset all running modules. |cffeda55fCtrl+Click|r to force reboot for everyone (Requires assistant or higher). |cffeda55fAlt+Click|r to disable them. |cffeda55fCtrl+Alt+Click|r to disable Big Wigs completely."] = true,
	["|cffeda55fClick|r to enable."] = true,
	["Big Wigs is currently disabled."] = true,
	["Active boss modules"] = true,
	["hidden"] = true,
	["shown"] = true,
	["minimap"] = true,
	["Minimap"] = true,
	["Toggle the minimap button."] = true,
	["All running modules have been reset."] = true,
	["All running modules have been rebooted for all raid members."] = true,
	["All running modules have been disabled."] = true,
	["%s reset."] = true,
	["%s disabled."] = true,
	["%s icon is now %s."] = true,
	["Show it again with /bw plugin minimap."] = true,
	["You need to be an assistant or raid leader to use this function."] = true,
} end)

L:RegisterTranslations("deDE", function() return {
	["|cff00ff00Module running|r"] = "|cff00ff00Modul aktiviert|r",
	["|cffeda55fClick|r to reset all running modules. |cffeda55fCtrl+Click|r to force reboot for everyone (Requires assistant or higher). |cffeda55fAlt+Click|r to disable them. |cffeda55fCtrl+Alt+Click|r to disable Big Wigs completely."] = "|cffeda55fKlicken|r, um alle laufenden Module zurückzusetzen. |cffeda55fStrg+Klick|r um Reset für jedermann zu erzwingen (Benötigt Assistent oder höher). |cffeda55fAlt+Klick|r um alle laufenden Module zu beenden. |cffeda55fStrg+Shift+Klick|r um BigWigs komplett zu beenden.",
	["|cffeda55fClick|r to enable."] = "|cffeda55fKlicken|r um zu aktivieren.",
	["Big Wigs is currently disabled."] = "Big Wigs ist momentan deaktiviert.",
	["Active boss modules"] = "Aktive Boss Module",
	["hidden"] = "versteckt",
	["shown"] = "angezeigt",
	-- ["minimap"] = true,
	["Minimap"] = "Minimap",
	["Toggle the minimap button."] = "Minimap Button anzeigen.",
	["All running modules have been reset."] = "Alle laufenden Module wurden zurückgesetzt.",
	["All running modules have been rebooted for all raid members."] = "Alle laufenden Module wurden für alle Schlachtzugsmitglieder neu gestartet.",
	["All running modules have been disabled."] = "Alle laufenden Module wurden beendet.",
	["%s reset."] = "%s zurückgesetzt.",
	["%s disabled."] = "%s beendet.",
	["%s icon is now %s."] = "%s Icon ist jetzt %s.",
	["You need to be an assistant or raid leader to use this function."] = "Du musst Schlachtzugsleiter oder Assistent sein, um diese Funktion zu benutzen.",
} end)

----------------------------------
--      Module Declaration      --
----------------------------------

local deuce = BigWigs:NewModule("Options Menu")
deuce.hasFuBar = IsAddOnLoaded("FuBar") and FuBar
deuce.consoleCmd = not deuce.hasFuBar and L["minimap"]
deuce.consoleOptions = not deuce.hasFuBar and {
	type = "toggle",
	name = L["Minimap"],
	desc = L["Toggle the minimap button."],
	get = function() return BigWigsOptions.minimapFrame and BigWigsOptions.minimapFrame:IsVisible() or false end,
	set = function(v)
		if v then
			BigWigsOptions:Show()
		else
			BigWigsOptions:Hide()
			BigWigs:Print(L["Show it again with /bw plugin minimap."])
		end
	end,
	map = {[false] = L["hidden"], [true] = L["shown"]},
	message = L["%s icon is now %s."],
	hidden = function() return deuce.hasFuBar end,
}

----------------------------
--      FuBar Plugin      --
----------------------------

BigWigsOptions = AceLibrary("AceAddon-2.0"):new("AceEvent-2.0", "AceConsole-2.0", "AceDB-2.0", "FuBarPlugin-2.0")
BigWigsOptions.name = "Big Wigs K5"
BigWigsOptions:RegisterDB("BigWigsK5FubarDB")

BigWigsOptions.hasNoColor = true
BigWigsOptions.hasIcon = "Interface\\AddOns\\Bigwigs-k5\\Icons\\core-enabled"
BigWigsOptions.defaultMinimapPosition = 180
BigWigsOptions.clickableTooltip = true
BigWigsOptions.hideWithoutStandby = true
--BigWigsOptions.hasNoText = true

-- XXX total hack
BigWigsOptions.OnMenuRequest = deuce.core.cmdtable
local args = AceLibrary("FuBarPlugin-2.0"):GetAceOptionsDataTable(BigWigsOptions)
for k,v in pairs(args) do
	if BigWigsOptions.OnMenuRequest.args[k] == nil then
		BigWigsOptions.OnMenuRequest.args[k] = v
	end
end
-- XXX end hack

-----------------------------
--      Icon Handling      --
-----------------------------

function BigWigsOptions:OnEnable()
	self:RegisterEvent("BigWigs_CoreEnabled", "CoreState")
	self:RegisterEvent("BigWigs_CoreDisabled", "CoreState")

	self:CoreState()
end

function BigWigsOptions:CoreState()
	if BigWigs:IsActive() then
		self:SetIcon("Interface\\AddOns\\Bigwigs-k5\\Icons\\core-enabled")
	else
		self:SetIcon("Interface\\AddOns\\Bigwigs-k5\\Icons\\core-disabled")
	end

	self:UpdateTooltip()
end

-----------------------------
--      FuBar Methods      --
-----------------------------

function BigWigsOptions:ModuleAction(module)
	if IsAltKeyDown() then
		deuce.core:ToggleModuleActive(module, false)
		self:Print(string.format(L["%s disabled."], module:ToString()))
	else
		deuce.core:BigWigs_RebootModule(module:ToString())
		self:Print(string.format(L["%s reset."], module:ToString()))
	end
	self:UpdateTooltip()
end

function BigWigsOptions:OnTooltipUpdate()
	if BigWigs:IsActive() then
		local cat = tablet:AddCategory("text", L["Active boss modules"])
		for name, module in deuce.core:IterateModules() do
			if module:IsBossModule() and deuce.core:IsModuleActive(module) then
				cat:AddLine("text", name, "func", function(mod) BigWigsOptions:ModuleAction(mod) end, "arg1", module)
			end
		end
		tablet:SetHint("|cffeda55fClick|r to open the options window. |cffeda55fShift-Right-Click|r to toggle config mode.")
	else
		-- use a text line for this, since the hint is not shown when we are
		-- detached.
		local cat = tablet:AddCategory("colums", 1)
		cat:AddLine("text", L["Big Wigs is currently disabled."], "func", function() BigWigs:ToggleActive(true) BigWigsOptions:UpdateTooltip() end)
		tablet:SetHint("|cffeda55fClick|r the line above to enable Big Wigs, or click the icon to open the options window.")
	end
end

-- FuBarPlugin-2.0.lua:381 UpdateTooltip refreshes Tablet on the minimap frame, which
-- C:FixMinimapButton unregistered from Tablet (flat tooltip instead): Tablet-2.0.lua:2718 then
-- errors "You cannot refresh tablet with an unregistered parent frame". On the minimap the
-- flat tooltip is refreshed instead; on a FuBar panel or with a detached tooltip (plugin frame,
-- still registered) the library version runs as before.
function BigWigsOptions:UpdateTooltip()
	local f = self.minimapFrame
	if f and f.k5tip and self:IsMinimapAttached() and not self:IsTooltipDetached() then
		if f.k5hover then self:K5ShowTip(f) end
		return
	end
	return AceLibrary("FuBarPlugin-2.0").UpdateTooltip(self)
end

-- Flat tooltip of the minimap icon (Gui\ConfigWindow.lua C.TipShow, hooked in C:FixMinimapButton).
-- Same content and click actions as OnTooltipUpdate above.
function BigWigsOptions:K5ShowTip(owner)
	local lines = {}
	local hint
	if BigWigs:IsActive() then
		table.insert(lines, {text = L["Active boss modules"], color = {0.55, 0.58, 0.66}})
		for name, module in deuce.core:IterateModules() do
			if module:IsBossModule() and deuce.core:IsModuleActive(module) then
				table.insert(lines, {text = name, func = function(mod) BigWigsOptions:ModuleAction(mod) BigWigsOptions:K5ShowTip(owner) end, arg = module})
			end
		end
		hint = "|cffeda55fClick|r: options window. |cffeda55fShift-Right-Click|r: config mode."
	else
		table.insert(lines, {text = L["Big Wigs is currently disabled."], func = function() BigWigs:ToggleActive(true) BigWigsOptions:K5ShowTip(owner) end})
		hint = "|cffeda55fClick|r the line above to enable Big Wigs."
	end
	BigWigsK5Config.TipShow(owner, "Big Wigs K5", lines, hint)
end

-- Left click on the minimap icon or the FuBar panel opens the options window (Gui\ConfigWindow.lua).
-- The reset, reboot and disable actions of the old click are on the window's General page.
function BigWigsOptions:OnClick()
	tablet:Close()
	BigWigsK5Config.TipHide()
	BigWigsK5Config:Toggle()
end

-- Right click calls plugin:OpenMenu (FuBarPlugin-2.0.lua MinimapContainer OnMouseDown). It opens the
-- options window instead of the Dewdrop menu.
function BigWigsOptions:OpenMenu()
	tablet:Close()
	BigWigsK5Config.TipHide()
	BigWigsK5Config:Toggle()
end

-- Shift + right click toggles config mode (Gui\Demo.lua). FuBarPlugin-2.0 calls plugin:OnMouseDown for
-- every press that is not a plain left or right click (FuBarPlugin-2.0.lua MinimapContainer and
-- panel OnMouseDown), on both clients.
function BigWigsOptions:OnMouseDown(button)
	if button ~= "RightButton" or not IsShiftKeyDown() then return end
	if not BigWigsK5Demo then return end
	tablet:Close()
	BigWigsK5Config.TipHide()
	BigWigsK5Demo:Toggle(not BigWigsK5Demo:IsRunning())
	BigWigsK5Config:Refresh()
end

