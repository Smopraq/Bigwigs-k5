
assert( BigWigs, "BigWigs not found!")

-----------------------------------------------------------------------
--      Are you local?
-----------------------------------------------------------------------

local L = AceLibrary("AceLocale-2.2"):new("BigWigsFrostBlast")

-- The Frost Blast list is a section of the Proximity panel (Plugins\Proximity.lua): the rows below
-- live in that panel's section body, which places them, scales them and grows the panel to fit.
local rows = nil -- the 4 target rows, created on first use
local shown = false -- FBShow, a target or a test opened the section
local FrostblastTargets = {}
local FADE_TIME = 0.25 -- a row fades in over this many seconds while the panel grows to fit it

local hexColors = {}

for k, v in pairs(RAID_CLASS_COLORS) do
	hexColors[k] = string.format("|cff%02x%02x%02x ", v.r * 255, v.g * 255, v.b * 255)
end

-- Row colors: the fill is the class (or health) color dimmed so the white
-- outlined text stays readable; a 3px strip on the left shows the full color.
local HEALTH_COLOR = {r = 0.30, g = 0.85, b = 0.40}
local FILL_DIM = 0.45
local OLD_HEALTH = {r = 0, g = 1, b = 0} -- Oldskool skin: the green of the original bars

-- Helper table to cache colored player names.
local coloredNames = setmetatable({}, {__index =
	function(self, unit)
		if type(unit) == "nil" then return nil end
		local _, class = UnitClass(unit)
		local name, _ = UnitName(unit)
		if class then
			self[name] = hexColors[class] .. name .. "|r"
			return self[name]
		else
			return name
		end
	end
})

-----------------------------------------------------------------------
--      Localization
-----------------------------------------------------------------------

L:RegisterTranslations("enUS", function() return {
	["FrostBlast"] = true,
	["Frost Blast"] = true,

	font = "Fonts\\FRIZQT__.TTF",

	["Frost Blast targets"] = true,
	["During Kel'Thuzad phase 2, list Frost Blasted players with their health in the proximity panel."] = true,
	["Color Names"] = true,
	["Class colored names."] = true,
	["Color Bars"] = true,
	["Class colored bars."] = true,

	["Test Frost Blast"] = true,
	["Show test Frost Blast rows in the proximity panel."] = true,

	["Offline"] = true,
	["Dead"] = true,
} end)

-----------------------------------------------------------------------
--      Module Declaration
-----------------------------------------------------------------------

BigWigsFrostBlast = BigWigs:NewModule("FrostBlast")
BigWigsFrostBlast.revision = 20002
-- Position, lock and scale belong to the Proximity panel now (BigWigsProximity profile).
BigWigsFrostBlast.defaultDB = {
	disabled = false,
	names = false,
	bars = true,
}
BigWigsFrostBlast.external = true

-- No option group of its own: Plugins\Proximity.lua adds these to the Proximity page, under a
-- Frost Blast header, because the list is a section of that panel.
BigWigsFrostBlast.panelOptions = {
	fbheader = {
		type = "header",
		name = L["Frost Blast"],
		order = 110,
	},
	fbshow = {
		type = "toggle",
		name = L["Frost Blast targets"],
		desc = L["During Kel'Thuzad phase 2, list Frost Blasted players with their health in the proximity panel."],
		order = 111,
		get = function() return not BigWigsFrostBlast.db.profile.disabled end,
		set = function(v)
			BigWigsFrostBlast.db.profile.disabled = not v
			if not v then BigWigsFrostBlast:FBClose() end
		end,
	},
	fbnames = {
		type = "toggle",
		name = L["Color Names"],
		guiName = "Class colored names",
		desc = L["Class colored names."],
		order = 112,
		get = function() return BigWigsFrostBlast.db.profile.names end,
		set = function(v) BigWigsFrostBlast.db.profile.names = v end,
	},
	fbbars = {
		type = "toggle",
		name = L["Color Bars"],
		guiName = "Class colored bars",
		desc = L["Class colored bars."],
		order = 113,
		get = function() return BigWigsFrostBlast.db.profile.bars end,
		set = function(v) BigWigsFrostBlast.db.profile.bars = v end,
	},
	fbtest = {
		type = "execute",
		name = L["Test Frost Blast"],
		desc = L["Show test Frost Blast rows in the proximity panel."],
		order = 114,
		func = function() BigWigsFrostBlast:TestFBFrame() end,
	},
}

-----------------------------------------------------------------------
--      Initialization
-----------------------------------------------------------------------

function BigWigsFrostBlast:OnRegister()
end

function BigWigsFrostBlast:OnEnable()
	self:RegisterEvent("Ace2_AddonDisabled")
end

function BigWigsFrostBlast:OnDisable()
	self:FBClose()
end

-----------------------------------------------------------------------
--      Event Handlers
-----------------------------------------------------------------------

function BigWigsFrostBlast:Ace2_AddonDisabled()
	self:FBClose()
end

-----------------------------------------------------------------------
--      Util
-----------------------------------------------------------------------

-- Tells the Proximity panel whether the section is open and how many rows it shows.
function BigWigsFrostBlast:Refresh()
	local n = 0
	if rows then
		for i = 1, 4 do
			if rows[i]:IsShown() then n = n + 1 end
		end
	end
	if BigWigsProximity and BigWigsProximity.SetSectionRows then
		BigWigsProximity:SetSectionRows(shown, n)
	end
end

local function ShowRow(bar, unit)
	if not bar:IsShown() then
		bar.fade = 0
		bar:SetAlpha(0)
	end
	bar.unit = unit
	bar.status:SetScript("OnUpdate", BigWigsFrostBlast.OnUpdate)
	bar:Show()
end

local function HideRow(bar)
	bar.unit = nil
	bar.status:SetScript("OnUpdate", nil)
	bar:Hide()
end

function BigWigsFrostBlast:FBClose()
	self:CancelScheduledEvent("bwStopFrostBlastUpdate")
	shown = false
	self:StopFrostBlastUpdate()
end

function BigWigsFrostBlast:FBShow()
	if not BigWigsFrostBlast.db.profile.disabled then
		self:SetupRows()
		shown = true
		self:Refresh()
	end
end

-- Four test rows on the player. In config mode (Gui\Demo.lua) they stay until config mode ends,
-- so the panel can be placed and scaled at its full size; otherwise they go after 6 seconds.
function BigWigsFrostBlast:TestFBFrame(persist)
	self:SetupRows()
	shown = true
	for i = 1, 4 do ShowRow(rows[i], "player") end
	self:Refresh()
	if persist or (BigWigsK5Demo and BigWigsK5Demo:IsRunning()) then
		self:CancelScheduledEvent("bwStopFrostBlastUpdate")
	else
		self:ScheduleEvent("bwStopFrostBlastUpdate", self.StopFrostBlastUpdate, 6, self)
	end
end

function BigWigsFrostBlast:FindPlayerUnitByName(name)
	if UnitExists("player") and (UnitName("player")==name) then
		return "player";
	end
	if BigWigsK5Compat:GetRaidCount()==0 then
		return nil
	end
	for i=1,BigWigsK5Compat:GetRaidCount() do
		if UnitExists("raid"..i) and (UnitName("raid"..i)==name) then
			return "raid"..i;
		end
	end
	return nil;
end

function BigWigsFrostBlast:AddFrostBlastTarget(name)
	if not BigWigsFrostBlast.db.profile.disabled then
		local check
		-- pairs: iterating a table directly is Lua 5.0 only; 1.14.2 (Lua 5.1) raises an error.
		for k, v in pairs(FrostblastTargets) do
			if UnitName(v) == name then
				check = true
			end
		end
		if not check then
			local unit = self:FindPlayerUnitByName(name)
			if unit then
				table.insert(FrostblastTargets, unit)
				self:FrostBlastUpdate()
			end
		end
		self:ScheduleEvent("bwStopFrostBlastUpdate", self.StopFrostBlastUpdate, 6, self)
	end
end

function BigWigsFrostBlast:FrostBlastUpdate()
	if not BigWigsFrostBlast.db.profile.disabled then
		self:SetupRows()
		shown = true
		local numEntries = table.getn(FrostblastTargets)
		for i=1,4 do
			if i<=numEntries then
				ShowRow(rows[i], FrostblastTargets[i])
			else
				HideRow(rows[i])
			end
		end
		self:Refresh()
	end
end

-- Clears the targets; the section collapses and the panel shrinks back.
function BigWigsFrostBlast:StopFrostBlastUpdate()
	if rows then
		for i=1,4 do HideRow(rows[i]) end
	end
	FrostblastTargets = {}
	self:Refresh()
end

-- StatusBar OnUpdate: 1.14.2 passes the bar and the elapsed time, 1.12.1 sets this and arg1.
function BigWigsFrostBlast.OnUpdate(frame, elapsed)
	local this = frame or this
	local row = this:GetParent()
	if row.fade and row.fade < 1 then
		row.fade = row.fade + (elapsed or arg1 or 0) / FADE_TIME
		if row.fade > 1 then row.fade = 1 end
		row:SetAlpha(row.fade)
	end
	local unit = row.unit
	if unit then
		if not UnitIsConnected(unit) then
			this:SetValue(0)
			row.textVal:SetText(L["Offline"])
		elseif UnitIsDeadOrGhost(unit) then
			this:SetValue(0)
			row.textVal:SetText(L["Dead"])
		else
			local percent = UnitHealth(unit) / UnitHealthMax(unit) * 100
			percent = math.floor(percent + 0.5)
			this:SetValue(percent)
			row.textVal:SetText(percent)
		end
		if BigWigsFrostBlast.db.profile.names then
			row.text:SetText(tostring(coloredNames[unit]))
		else
			row.text:SetText(UnitName(unit))
		end
		local _,class = UnitClass(unit)
		local c = class and RAID_CLASS_COLORS[class]
		if not (BigWigsFrostBlast.db.profile.bars and c) then c = row.old and OLD_HEALTH or HEALTH_COLOR end
		local dim = row.old and 1 or FILL_DIM -- Oldskool skin: the full color, as the original bars
		this:SetStatusBarColor(c.r * dim, c.g * dim, c.b * dim)
		row.accent:SetVertexColor(c.r, c.g, c.b)
	end
end

------------------------------
--    Create the rows       --
------------------------------

-- The rows go into the Proximity panel's section body (BigWigsProximity:GetSectionBody), so they
-- move, lock and scale with that panel. Row size and gap come from Plugins\Proximity.lua, which
-- sizes the panel from the same numbers.
function BigWigsFrostBlast:SetupRows()
	if rows then return end

	local S = BigWigsK5Config
	local P = BigWigsProximity
	local body = P:GetSectionBody()
	local w, h, gap = P.SECTION_WIDTH, P.SECTION_ROW_H, P.SECTION_ROW_GAP

	rows = {}
	for i=1, 4 do
		local bar = CreateFrame("Button", "FBTargetBar_"..i, body)
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(i - 1) * (h + gap))
		bar:SetWidth(w)
		bar:SetHeight(h)
		bar.unit = nil
		-- 1.14.2: TargetUnit is protected; addon calls are blocked (ADDON_ACTION_BLOCKED). Click-to-target
		-- only on 1.12. On 1.14.2 the row takes no mouse, so dragging over it moves the panel.
		if BigWigsK5Compat and BigWigsK5Compat.isVanilla then
			bar:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp", "Button4Up", "Button5Up")
			bar:SetScript("OnClick", function(frame) frame = frame or this if frame.unit then TargetUnit(frame.unit) end end)
		else
			bar:EnableMouse(false)
		end
		bar.status = CreateFrame("StatusBar",nil, bar)
		bar.status:ClearAllPoints()
		bar.status:SetPoint("CENTER", bar)
		bar.status:SetStatusBarTexture("Interface\\AddOns\\Bigwigs-k5\\Textures\\k5flat")
		bar.status:SetMinMaxValues(0, 100)
		bar.status:SetValue(100)
		bar.status:SetWidth(w - 2)
		bar.status:SetHeight(h - 2)
		bar.status:SetStatusBarColor(HEALTH_COLOR.r * FILL_DIM, HEALTH_COLOR.g * FILL_DIM, HEALTH_COLOR.b * FILL_DIM)
		bar.status:SetScript("OnUpdate", nil)
		bar.text = bar.status:CreateFontString(nil, "OVERLAY")
		bar.text:ClearAllPoints()
		bar.text:SetPoint("LEFT", bar, "LEFT",8,0)
		bar.text:SetShadowOffset(0, 0)
		bar.text:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
		bar.text:SetJustifyH("LEFT")
		bar.text:SetFont(L["font"], 12, "OUTLINE")
		bar.text:SetText("None")
		bar.textVal = bar.status:CreateFontString(nil, "OVERLAY")
		bar.textVal:ClearAllPoints()
		bar.textVal:SetPoint("RIGHT", bar, "RIGHT",-5,0)
		bar.textVal:SetShadowOffset(0, 0)
		bar.textVal:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
		bar.textVal:SetJustifyH("RIGHT")
		bar.textVal:SetFont(L["font"], 12, "OUTLINE")
		bar.textVal:SetText(100)
		-- Flat row background with a 1px black border (no backdrop).
		bar.bg = CreateFrame("Frame", nil, bar)
		bar.bg:SetAllPoints(bar)
		bar.bg:SetFrameLevel(bar.status:GetFrameLevel() - 1)
		local bgt = S.Tex(bar.bg, "BACKGROUND", S.COLOR.control)
		bgt:SetAllPoints(bar.bg)
		S.Border(bar.bg, {0, 0, 0}, 1)
		-- Full-color strip on the row's left edge (recolored in OnUpdate).
		bar.accent = bar.status:CreateTexture(nil, "OVERLAY")
		bar.accent:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
		bar.accent:SetPoint("TOPLEFT", bar.status, "TOPLEFT", 0, 0)
		bar.accent:SetPoint("BOTTOMLEFT", bar.status, "BOTTOMLEFT", 0, 0)
		bar.accent:SetWidth(3)
		bar.accent:SetVertexColor(HEALTH_COLOR.r, HEALTH_COLOR.g, HEALTH_COLOR.b)

		bar.k5text, bar.k5val = bar.text, bar.textVal
		rows[i] = bar
		bar:Hide()
	end
	self:ApplySkin()
end

-- Oldskool skin (Gui\ConfigWindow.lua C.Oldskool): the rows as the bars of the original Frost Blast window
-- (BigWigs-Kronos Plugins\FrostBlast.lua SetupFrames): smooth texture in the full class color (or green), white
-- 12 pt text with a shadow, grey tooltip background with a light 1px edge. The old parts are built the first
-- time the skin is on; rows that never saw it stay exactly as SetupRows built them.
function BigWigsFrostBlast:ApplySkin()
	if not rows then return end
	local P = BigWigsProximity
	local w, h = P.SECTION_WIDTH, P.SECTION_ROW_H
	local on = BigWigsK5Config.Oldskool()
	for i = 1, 4 do
		local bar = rows[i]
		if on and not bar.oldbg then
			bar.oldtext = bar.status:CreateFontString(nil, "OVERLAY")
			bar.oldtext:SetPoint("LEFT", bar, "LEFT", 4, 0)
			bar.oldtext:SetShadowOffset(1, -1)
			bar.oldtext:SetShadowColor(0, 0, 0)
			bar.oldtext:SetTextColor(1, 1, 1, 0.9)
			bar.oldtext:SetJustifyH("LEFT")
			bar.oldtext:SetFont(L["font"], 12)
			bar.oldval = bar.status:CreateFontString(nil, "OVERLAY")
			bar.oldval:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
			bar.oldval:SetShadowOffset(1, -1)
			bar.oldval:SetShadowColor(0, 0, 0)
			bar.oldval:SetTextColor(1, 1, 1, 0.9)
			bar.oldval:SetJustifyH("RIGHT")
			bar.oldval:SetFont(L["font"], 12)
			-- 1.14.2: SetBackdrop needs the BackdropTemplate (BackdropTemplateMixin is nil on 1.12.1).
			bar.oldbg = CreateFrame("Frame", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
			bar.oldbg:SetPoint("CENTER", bar, "CENTER")
			bar.oldbg:SetWidth(w)
			bar.oldbg:SetHeight(h + 2)
			bar.oldbg:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16,
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeSize = 1,
				insets = {left = -1, right = -1, top = -1, bottom = -1},
			})
			bar.oldbg:SetFrameLevel(bar.status:GetFrameLevel() - 1)
			bar.oldbg:SetBackdropBorderColor(0.9, 0.9, 0.9, 0.6)
			bar.oldbg:SetBackdropColor(0.3, 0.3, 0.3, 0.6)
		end
		if bar.oldbg then
			bar.old = on or nil
			if on then
				bar.k5text:Hide() bar.k5val:Hide() bar.bg:Hide() bar.accent:Hide()
				bar.oldtext:Show() bar.oldval:Show() bar.oldbg:Show()
				bar.text, bar.textVal = bar.oldtext, bar.oldval
				bar.status:SetStatusBarTexture("Interface\\AddOns\\Bigwigs-k5\\Textures\\smooth")
				bar.status:SetHeight(h)
			else
				bar.oldtext:Hide() bar.oldval:Hide() bar.oldbg:Hide()
				bar.k5text:Show() bar.k5val:Show() bar.bg:Show() bar.accent:Show()
				bar.text, bar.textVal = bar.k5text, bar.k5val
				bar.status:SetStatusBarTexture("Interface\\AddOns\\Bigwigs-k5\\Textures\\k5flat")
				bar.status:SetHeight(h - 2)
			end
		end
	end
end
