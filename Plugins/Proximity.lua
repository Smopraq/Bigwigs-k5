--[[
Backport from later versions by Dorann
https://github.com/xorann/BigWigs

This is a small plugin to show which raid members are in close range. This is useful for encounters like C'Thun.
Boss modules can override the following properties:
module.proximityRange = 11
module.proximitySilent = true

module.proximityRange is the lowest distance in yards for that fight: a lower number of your own is raised to it, a
higher one is kept; without it your own number is used.
module.proximitySilent allows you to configure whether a warning sound should be played, whenever a raid member is too close

/bwp opens and closes the frame by hand, /bwp <yards> opens it at that distance; a click on the distance on the frame
lets you type it, and the options page has a bar for it. It goes from 10 to 30 yards. What a client can measure:
- 1.14.2: the steps of the 1.14.2 BigWigs (BigWigs_Plugins Proximity.lua initRanges): CheckInteractDistance, and
  IsItemInRange with a bandage (18), Mistletoe (23) and Egan's Blaster (28).
- 1.12.1 with SuperWoW: UnitPosition gives the position of raid members, so every yard is exact.
- 1.12.1 without it: CheckInteractDistance only; WoW.exe has no IsItemInRange and no UnitPosition.
Any other number is shown as you set it and measured at the next step above it. CheckInteractDistance, centre to
centre in 3D:
1.12.1 WoW.exe CheckInteractDistance 0x48BA00 compares with the squared table at 0xB4E3CC (10, 11.11, 10, 30 yd);
1.14.2 WowClassic_ForCustomServers.exe 0x1415BDC30 compares with the squared table at 0x1427E07F8 (10, 11.11, 10, 30, 10 yd).
--]]


assert( BigWigs, "BigWigs not found!")

-----------------------------------------------------------------------
--      Are you local?
-----------------------------------------------------------------------

local L = AceLibrary("AceLocale-2.2"):new("BigWigsProximity")

local active = false
local activeModule = nil -- The module we're currently tracking proximity for.
local fightModule = nil -- the last boss module that asked for the frame; its lowest distance counts while it is engaged
local anchor = nil
local lastplayed = 0 -- When we last played an alarm sound for proximity.
local tooClose = {} -- List of players who are too close.
local hasDebuff = {} -- List of players who have the debuff.
local debuffTexture = nil
local debuffActive = false -- tracking a debuff instead of distance (StartDebuffTrack)
local sectionShown, sectionRows = false, 0 -- Frost Blast section (Plugins\FrostBlast.lua)
local manual = false -- opened with /bwp: stays open until /bwp or the close button, whatever boss modules do
local range = 11 -- distance in yards the list measures now (from FitRange)

local MIN_RANGE, MAX_RANGE = 10, 30 -- every client can measure both
-- The steps this client can measure (see the header): CheckInteractDistance index, or item id for IsItemInRange.
local RANGES = {10, 11, 30}
local RANGE_INDEX = {[10] = 3, [11] = 2, [30] = 4}
local RANGE_ITEM = {}
if IsItemInRange and not BigWigsK5Compat.isVanilla then
	RANGES = {10, 11, 18, 23, 28, 30}
	RANGE_ITEM = {[18] = 14530, [23] = 21519, [28] = 13289} -- Heavy Runecloth Bandage, Mistletoe, Egan's Blaster
end

-- 1.12.1 with SuperWoW: real positions.
local function Exact()
	return BigWigsK5Compat.isVanilla and SUPERWOW_VERSION and UnitPosition and true or false
end

-- true when this raid member is within r yards (r from FitRange).
local function InRange(unit, r)
	if Exact() then
		local x1, y1, z1 = UnitPosition("player")
		local x2, y2, z2 = UnitPosition(unit)
		if not x1 or not y1 or not z1 or not x2 or not y2 or not z2 then return false end
		local x, y, z = x2 - x1, y2 - y1, z2 - z1
		return x * x + y * y + z * z <= r * r
	end
	if RANGE_ITEM[r] then
		local near = IsItemInRange(RANGE_ITEM[r], unit)
		if near ~= nil then return near == true or near == 1 end
		r = 30 -- no answer (item data not loaded yet): too many names rather than none
	end
	return CheckInteractDistance(unit, RANGE_INDEX[r])
end

-- The distance that is measured for a number: the number itself, or the smallest step at or above it.
local function FitRange(n)
	if Exact() then return n end
	local i
	for i = 1, table.getn(RANGES) do
		if n <= RANGES[i] then return RANGES[i] end
	end
	return RANGES[table.getn(RANGES)]
end

-- The lowest distance that can be set now: that of the boss you are fighting, else 10.
local function Lowest()
	return fightModule and fightModule.engaged and fightModule.proximityRange or MIN_RANGE
end

-- A number as a distance that can be set now: whole yards, from Lowest() to 30.
local function Allowed(n)
	n = math.floor((tonumber(n) or MIN_RANGE) + 0.5)
	if n < Lowest() then n = Lowest() end
	if n > MAX_RANGE then n = MAX_RANGE end
	return n
end

-- The module has the "proximity" toggle option (Sapphiron, Kel'Thuzad); Ragnaros opens the frame without one.
local function HasToggle(module)
	if type(module.toggleoptions) ~= "table" then return false end
	local _, v
	for _, v in ipairs(module.toggleoptions) do
		if v == "proximity" then return true end
	end
	return false
end

-- Panel layout, in panel units (the panel scale applies on top). The panel has two sections that
-- show on their own: the list (close players, or players with a tracked debuff) and the Frost Blast
-- section with up to 4 health rows. The panel is shown while either is, and its height follows them.
local PAD = 10 -- side padding
local TITLE_H = 32 -- title bar; content starts this far below the top
local LIST_H = 80 -- list text: 5 lines of 12 pt names
local EMPTY_H = 20 -- one "Nobody" line
local SECTION_HEAD = 28 -- divider, icon and label above the Frost Blast rows
local ROW_H, ROW_GAP = 20, 2
local BOTTOM = 8
local GROW_SPEED = 14 -- height easing per second; settles in about 0.2 s

local OnOptionToggled = nil -- Function invoked when the proximity option is toggled on a module.

-- Sets the panel title: on the K5 title and, once the Oldskool look was built, on the old one (ApplySkin).
local function SetHeader(text)
	anchor.cheader:SetText(text)
	if anchor.oldheader then anchor.oldheader:SetText(text) end
end

local hexColors = {}

-- Function decToHex (renamed, updated): http://lua-users.org/lists/lua-l/2004-09/msg00054.html
local function decToHex(IN)
	local B,K,OUT,I,D=16,"0123456789ABCDEF","",0
	while IN>0 do
		I=I+1
		IN,D=math.floor(IN/B),(math.mod or math.fmod)(IN,B)+1
		OUT=string.sub(K,D,D)..OUT
	end
	return OUT
end
-- Function rgbToHex: http://gameon365.net/index.php
local function rgbToHex(r,g,b)
	local output = decToHex(r) .. decToHex(g) .. decToHex(b);
	return output
end

for k, v in pairs(RAID_CLASS_COLORS) do
	--hexColors[k] = "|cff" .. rgbToHex(v.r * 256, v.g * 256, v.b * 256)
	hexColors[k] = string.format("|cff%02x%02x%02x ", v.r * 255, v.g * 255, v.b * 255)
	--BigWigs:Print(hexColors[k] .. k .. " " .. v.r .. " " .. v.g .. " " .. v.b)
	--hexColors[k] = ("|cff%02x%02x%02x"):format(v.r * 255, v.g * 255, v.b * 255)
end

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
	["Proximity"] = true,
	["Close Players"] = true,
	["Options for the Proximity Display."] = true,
	["|cff777777Nobody|r"] = true,
	["Lock frame"] = true,
	["Lock the proximity frame."] = true,
	["Sound"] = true,
	["Play sound on proximity."] = true,
	["Disabled"] = true,
	["Disable the proximity display for all modules that use it."] = true,
	["The proximity display has been disabled for %s, please use the boss modules options to enable it again."] = true,

	["Has Debuff"] = true,
	["Frost Blast"] = true,

	proximity = "Proximity display",
	proximity_desc = "Show the proximity window when appropriate for this encounter, listing players who are standing too close to you.",

	font = "Fonts\\FRIZQT__.TTF",

	["Test"] = true,
	["Perform a Proximity test."] = true,
	["Distance"] = true,
	["Raid members closer than this many yards are listed. During Ragnaros (20), Sapphiron and Kel'Thuzad (11) it cannot be set lower than that. A distance your client cannot measure is checked at the next one it can."] = true,

	["Reset position"] = true,
	["Reset the anchor position, moving it to the center of your screen."] = true,
} end)

L:RegisterTranslations("deDE", function() return {
	["Proximity"] = "Nähe",
	["Close Players"] = "Zu nahe Spieler",
	["Options for the Proximity Display."] = "Optionen für die Nähe Anzeige.",
	["|cff777777Nobody|r"] = "|cff777777Niemand|r",
	["Sound"] = "Sound",
	["Play sound on proximity."] = "Spielt einen Sound bei Nähe ab.",
	["Disabled"] = "Deaktivieren",
	["Disable the proximity display for all modules that use it."] = "Deaktiviert die Nähe Anzeige für alle Module die sie benutzen.",
	["The proximity display has been disabled for %s, please use the boss modules options to enable it again."] = "Die Nähe Anzeige wurde deaktiviert für %s, bitte benutze die Boss Modul Optionen um sie wieder zu aktivieren.",

	proximity = "Nähe Anzeige",
	proximity_desc = "Zeigt das Nähe Fenster wenn benötigt passsend zu diesem Encounter an, auflistend die Spieler die dir zu Nahe stehn.",

	font = "Fonts\\FRIZQT__.TTF",

	["Test"] = "Test",
	["Perform a Proximity test."] = "Führe einen Nähe Test durch.",

	["Reset position"] = "Position zurücksetzen",
	["Reset the anchor position, moving it to the center of your screen."] = "Die Verankerungsposition zurücksetzen (bewegt das Fenster zur Ursprungsposition).",
} end)

-----------------------------------------------------------------------
--      Module Declaration
-----------------------------------------------------------------------

BigWigsProximity = BigWigs:NewModule("Proximity")
BigWigsProximity.revision = tonumber(string.sub("$Revision: 4744 $", 12, -3))
BigWigsProximity.defaultDB = {
	posx = nil,
	posy = nil,
	sound = true,
	disabled = nil,
	lock = false,
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	range = 11, -- yards, set on the frame, on the options page or with /bwp <yards>
}
--BigWigsProximity.external = true

BigWigsProximity.consoleCmd = L["Proximity"]
BigWigsProximity.consoleOptions = {
	type = "group",
	name = L["Proximity"],
	desc = L["Options for the Proximity Display."],
	--[[handler = BigWigsProximity,
	pass = true,]]
	get = function(key)
		return BigWigsProximity.db.profile[key]
	end,
	set = function(key, value)
		BigWigsProximity.db.profile[key] = value
		if key == "disabled" then
			if value then
				BigWigsProximity:CloseProximity()
			else
				BigWigsProximity:OpenProximity()
			end
		end
	end,
	args = {
		range = {
			type = "range",
			name = L["Distance"],
			desc = L["Raid members closer than this many yards are listed. During Ragnaros (20), Sapphiron and Kel'Thuzad (11) it cannot be set lower than that. A distance your client cannot measure is checked at the next one it can."],
			order = 1,
			min = MIN_RANGE,
			max = MAX_RANGE,
			step = 1,
			suffix = " yd",
			snap = Allowed,
			get = function() return Allowed(BigWigsProximity.db.profile.range) end,
			set = function(v) BigWigsProximity:SaveRange(v) end,
		},
		lock = {
			type = "toggle",
			name = L["Lock frame"],
			desc = L["Lock the proximity frame."],
			order = 99,
			get = function()
				return BigWigsProximity.db.profile.lock
			end,
			set = function(v)
				BigWigsProximity.db.profile.lock = v
				if v then
					BigWigsProximity:Lock()
				else
					BigWigsProximity:Unlock()
				end
			end,
		},
		sound = {
			type = "toggle",
			name = L["Sound"],
			desc = L["Play sound on proximity."],
			order = 100,
			get = function() return BigWigsProximity.db.profile.sound end,
			set = function(v) BigWigsProximity.db.profile.sound = v end,
		},
		enabled = {
			type = "toggle",
			name = "Show the proximity panel",
			desc = "Show the proximity panel, for all boss modules that use it.",
			order = 0.5,
			get = function() return not BigWigsProximity.db.profile.disabled end,
			set = function(v)
				BigWigsProximity.db.profile.disabled = not v
				if BigWigsProximity.db.profile.disabled then
					BigWigsProximity:CloseAndDisableProximity()
				end
			end,
		},
		reset = {
			type = "execute",
			name = L["Reset position"],
			desc = L["Reset the anchor position, moving it to the center of your screen."],
			danger = true,
			order = 105,
			func = function() BigWigsProximity:ResetAnchor() end,
		},
		spacer = {
			type = "header",
			name = " ",
			order = 103,
		},
		[L["Test"]] = {
			type = "execute",
			name = L["Test"],
			desc = L["Perform a Proximity test."],
			order = 104,
			handler = BigWigsProximity,
			func = "TestProximity",
		},
	}
}

-- The Frost Blast list is a section of this panel, so its options (Plugins\FrostBlast.lua, loaded
-- before this file by the .toc) are shown on this page under their own header.
if BigWigsFrostBlast and BigWigsFrostBlast.panelOptions then
	for k, v in pairs(BigWigsFrostBlast.panelOptions) do
		BigWigsProximity.consoleOptions.args[k] = v
	end
end

-- Row size of the Frost Blast section; Plugins\FrostBlast.lua builds its rows with these.
BigWigsProximity.SECTION_WIDTH = 200 - 2 * PAD
BigWigsProximity.SECTION_ROW_H = ROW_H
BigWigsProximity.SECTION_ROW_GAP = ROW_GAP

-----------------------------------------------------------------------
--      Initialization
-----------------------------------------------------------------------

function BigWigsProximity:OnRegister()
--BigWigs:RegisterBossOption("proximity", L["proximity"], L["proximity_desc"], OnOptionToggled)
end

function BigWigsProximity:OnEnable()
	self:RegisterEvent("Ace2_AddonDisabled")
	self:RegisterEvent("BigWigs_ShowProximity")
	self:RegisterEvent("BigWigs_HideProximity")
	self:RegisterEvent("BigWigs_StartDebuffTrack")
	self:RegisterEvent("BigWigs_StopDebuffTrack")
	-- loads the item data IsItemInRange needs
	local _, id
	for _, id in pairs(RANGE_ITEM) do GetItemInfo(id) end
end

function BigWigsProximity:OnDisable()
	self:CloseProximity()
end

-----------------------------------------------------------------------
--      Event Handlers
-----------------------------------------------------------------------
function BigWigsProximity:Lock()
	if anchor then
		anchor:EnableMouse(false)
		anchor:SetMovable(false)
	end
end

function BigWigsProximity:Unlock()
	if anchor then
		anchor:EnableMouse(true)
		anchor:SetMovable(true)
	end
end

function BigWigsProximity:BigWigs_ShowProximity(moduleName)
	--[[if active then
	error("The proximity module is already running for another boss module.")
	end]]
	if moduleName and BigWigs:HasModule(moduleName) then
		local module = BigWigs:GetModule(moduleName)
		fightModule = module
		self:OpenProximity(module)
	else
		self:OpenProximity()
	end
	BigWigsK5Config:Refresh() -- the distance bar follows the boss's lowest distance
end

function BigWigsProximity:BigWigs_HideProximity()
	if manual then
		-- A boss module is done with the frame, but it was opened by hand: it stays, at its own distance again.
		if activeModule then
			activeModule = nil
			self:UpdateRange()
		end
	else
		self:CloseProximity()
	end
	BigWigsK5Config:Refresh()
end

function BigWigsProximity:Ace2_AddonDisabled()
	self:BigWigs_HideProximity()
end

function BigWigsProximity:BigWigs_StartDebuffTrack(moduleName, debuff, title)
	if moduleName and debuff and BigWigs:HasModule(moduleName) then
		local module = BigWigs:GetModule(moduleName)
		self:StartDebuffTrack(module, debuff, title)
	end
end

function BigWigsProximity:BigWigs_StopDebuffTrack()
	self:StopDebuffTrack()
end

-----------------------------------------------------------------------
--      Util
-----------------------------------------------------------------------

function BigWigsProximity:CloseAndDisableProximity()
	local module = activeModule
	self:CloseProximity()

	if module and HasToggle(module) then
		module.db.profile.proximity = nil
		BigWigs:Print(string.format(L["The proximity display has been disabled for %s, please use the boss modules options to enable it again."], module:ToString()))
	end
end

function BigWigsProximity:CloseProximity()
	active = false
	manual = false
	activeModule = nil
	self:CancelScheduledEvent("bwproximityupdate")
	self:Layout()
end

function BigWigsProximity:OpenProximity(module)
	if self.db.profile.disabled then return end
	if module and HasToggle(module) and not module.db.profile.proximity then return end

	activeModule = module
	self:ShowList()
end

-- Shows the close players list, at the distance that counts now.
function BigWigsProximity:ShowList()
	active = true

	self:SetupFrames()
	self:UpdateRange()

	for k in pairs(tooClose) do tooClose[k] = nil end
	anchor.text:SetText(L["|cff777777Nobody|r"])

	SetHeader(L["Close Players"])
	anchor:SetBackdropBorderColor(0.0, 1.0, 0.0)
	self:Layout()
	if not self:IsEventScheduled("bwproximityupdate") then
		self:ScheduleRepeatingEvent("bwproximityupdate", self.UpdateProximity, .1, self)
	end
end

-- Measures at your own distance, or at the boss's lowest one when that is higher, and shows it on the badge.
function BigWigsProximity:UpdateRange()
	local n = Allowed(self.db.profile.range)
	range = FitRange(n)
	if anchor then anchor.rangebadge.text:SetText(n .. " yd") end
end

-- Saves the distance typed on the frame, set on the options page or given to /bwp. A number raised to the boss's
-- lowest distance does not replace a lower one of your own, which comes back after the fight.
function BigWigsProximity:SaveRange(n)
	n = Allowed(n)
	if n > Lowest() or self.db.profile.range > n then self.db.profile.range = n end
	self:UpdateRange()
end

-- /bwp opens the frame by hand and closes it again; /bwp <yards> opens it at that distance, or changes the
-- distance when it is open already.
function BigWigsProximity:Slash(msg)
	local n = tonumber(msg)
	if n then
		self:SaveRange(n)
		manual = true
		if not active then
			activeModule = nil
			self:ShowList()
		end
		BigWigsK5Config:Refresh()
	elseif active then
		self:CloseProximity()
	else
		manual = true
		activeModule = nil
		self:ShowList()
	end
end

function BigWigsProximity:TestProximity()
	--[[self:SetupFrames()

	anchor.text:SetText(L["|cff777777Nobody|r"])
	anchor.cheader:SetText(L["Close Players"])
	anchor:Show()]]
	self:BigWigs_ShowProximity()
end

local function tablelength(T)
	local count = 0
	for _ in pairs(T) do count = count + 1 end
	return count
end
local function proximityCheck(unit)
	return CheckInteractDistance(unit, 3)
end
function BigWigsProximity:UpdateProximity()
	--mod.proximityCheck = function( unit ) return CheckInteractDistance( unit, 3 ) end

	if not active then return end

	for k in pairs(tooClose) do tooClose[k] = nil end
	tooClose = {}

	local num = BigWigsK5Compat:GetRaidCount()

	for i = 1, num do
		local name = GetRaidRosterInfo(i)
		local unit = "raid"..i
		if UnitExists(unit) and not UnitIsDeadOrGhost(unit) and not UnitIsUnit(unit, "player") then
			if InRange(unit, range) then
				table.insert(tooClose, tostring(coloredNames[unit]))
			end
		end
		if tablelength(tooClose) > 4 then break end
	end

	if tablelength(tooClose) == 0 then
		anchor:SetBackdropBorderColor(0.0,1.0,0.0) --- green
		anchor.text:SetText(L["|cff777777Nobody|r"])
	else
		anchor:SetBackdropBorderColor(1.0,0.0,0.0) --- red
		local test = table.concat(tooClose, "\n");
		anchor.text:SetText(table.concat(tooClose, "\n"))
		--for k in pairs(tooClose) do tooClose[k] = nil end
		local t = time()
		if t > lastplayed + 1 then
			lastplayed = t
			if self.db.profile.sound and UnitAffectingCombat("player") then
				if activeModule then
					if not activeModule.proximitySilent then
						self:TriggerEvent("BigWigs_Sound", "Alarm")
					end
				else
					self:TriggerEvent("BigWigs_Sound", "Alarm")
				end
			end
		end
	end
end

------------------------------
--    Create the Anchor     --
------------------------------

function BigWigsProximity:SetupFrames()
	if anchor then return end

	-- Flat panel in the options window style (Gui\ConfigWindow.lua C.Panel). The state color
	-- (green nobody close, red someone close, white debuff tracking) goes on the accent line;
	-- SetBackdropBorderColor is kept as the name so the existing calls stay unchanged.
	local S = BigWigsK5Config
	-- The Oldskool skin draws a backdrop on the panel. 1.12.1 frames have SetBackdrop themselves; on 1.14.2 a frame
	-- needs the BackdropTemplate, which draws nothing until SetBackdrop is called (as in Plugins/Threat.lua).
	local frame = CreateFrame("Frame", "BigWigsProximityAnchor", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:Hide()

	frame:SetWidth(200)
	frame:SetHeight(120)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetMovable(true)
	if self.db.profile.lock then
		frame:EnableMouse(false)
		frame:SetMovable(false)
	end
	frame:SetScript("OnDragStart", function(frame) frame = frame or this frame:StartMoving() end)
	frame:SetScript("OnDragStop", function(frame)
		frame = frame or this
		frame:StopMovingOrSizing()
		self:SavePosition()
		-- Keep the top left corner as the anchor point, so the panel grows and shrinks downwards.
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
	end)
	-- Eases the panel height to the height Layout asked for.
	frame:SetScript("OnUpdate", function(a1, a2)
		local target = frame.targetHeight
		if not target then return end
		local cur = frame:GetHeight()
		local d = target - cur
		if d < 0.5 and d > -0.5 then
			if d ~= 0 then frame:SetHeight(target) end
			return
		end
		local k = (a2 or arg1 or 0) * GROW_SPEED
		if k > 1 then k = 1 end
		frame:SetHeight(cur + d * k)
	end)

	local cheader = S.Panel(frame, L["Proximity"])
	frame.cheader = cheader
	-- The frame's own border color function, for the Oldskool backdrop; the name is taken by the state color below.
	frame.BackdropBorder = frame.SetBackdropBorderColor
	frame.SetBackdropBorderColor = function(f, r, g, b)
		f.stateR, f.stateG, f.stateB = r, g, b
		if r == 1 and g == 1 and b == 1 then
			f:SetAccent(S.COLOR.accent[1], S.COLOR.accent[2], S.COLOR.accent[3])
		else
			f:SetAccent(r, g, b)
		end
		if f.oldOn then f.BackdropBorder(f, r, g, b, 1) end
	end

	local text = frame:CreateFontString(nil, "OVERLAY")
	text:ClearAllPoints()
	text:SetWidth( 200 - 2 * PAD )
	text:SetHeight( LIST_H )
	text:SetPoint( "TOP", frame, "TOP", 0, -TITLE_H )
	text:SetJustifyH("CENTER")
	text:SetJustifyV("TOP")
	text:SetFont(L["font"], 12)
	frame.text = text

	-- Frost Blast section: a hairline divider, the Frost Blast icon and a muted label, then the body
	-- that holds the rows (Plugins\FrostBlast.lua SetupRows). Layout places it and shows or hides it.
	local section = CreateFrame("Frame", nil, frame)
	section:SetWidth(200 - 2 * PAD)
	section:SetHeight(SECTION_HEAD)
	section:Hide()
	local head = CreateFrame("Frame", nil, section)
	head:SetPoint("TOPLEFT", section, "TOPLEFT", 0, 0)
	head:SetWidth(200 - 2 * PAD)
	head:SetHeight(SECTION_HEAD)
	local divider = S.Tex(head, "ARTWORK", S.COLOR.line, 0.12)
	divider:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -4)
	divider:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, -4)
	divider:SetHeight(1)
	local icon = head:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\Spell_Frost_FreezingBreath")
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:SetWidth(12)
	icon:SetHeight(12)
	icon:SetPoint("TOPLEFT", head, "TOPLEFT", 0, -11)
	local label = S.Text(head, GameFontNormalSmall)
	label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
	label:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
	label:SetText(L["Frost Blast"])
	section.head = head
	local body = CreateFrame("Frame", nil, section)
	body:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -SECTION_HEAD)
	body:SetWidth(200 - 2 * PAD)
	body:SetHeight(1)
	section.body = body
	frame.section = section

	-- Closes the whole panel: the list (and, as before, the proximity option of the boss module) and
	-- the Frost Blast section.
	frame.CloseAll = function()
		if BigWigsFrostBlast and BigWigsFrostBlast.FBClose then BigWigsFrostBlast:FBClose() end
		if debuffActive then self:StopDebuffTrack() end
		if active then self:CloseAndDisableProximity() end
	end
	frame.close = S.CloseButton(frame, frame.CloseAll)
	-- Distance badge at the bottom right of the list (clear of the names, which are centred, and of the Frost
	-- Blast rows below the list): the yards the list measures; a click opens a box to type it.
	-- Shown with the list only (Layout).
	local rb = CreateFrame("Button", nil, frame)
	rb:SetWidth(36)
	rb:SetHeight(16)
	rb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -(TITLE_H + LIST_H - 16))
	rb.bg = S.Tex(rb, "BACKGROUND", S.COLOR.control, 0.6)
	rb.bg:SetAllPoints(rb)
	rb.text = S.Text(rb, GameFontHighlightSmall)
	rb.text:SetPoint("CENTER", rb, "CENTER", 0, 0)
	rb.text:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
	-- Oldskool skin: white text without the flat background.
	rb.Paint = function(hover)
		if S.Oldskool() then
			local v = hover and 1 or 0.75
			S.Solid(rb.bg, S.COLOR.control[1], S.COLOR.control[2], S.COLOR.control[3], 0)
			rb.text:SetTextColor(v, v, v)
		elseif hover then
			S.Solid(rb.bg, S.COLOR.control[1], S.COLOR.control[2], S.COLOR.control[3], 1)
			rb.text:SetTextColor(S.COLOR.accent[1], S.COLOR.accent[2], S.COLOR.accent[3])
		else
			S.Solid(rb.bg, S.COLOR.control[1], S.COLOR.control[2], S.COLOR.control[3], 0.6)
			rb.text:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
		end
	end
	rb:SetScript("OnEnter", function() rb.Paint(true) end)
	rb:SetScript("OnLeave", function() rb.Paint(false) end)
	-- The box: Enter saves, Escape leaves the distance as it was.
	local eb = CreateFrame("EditBox", "BigWigsK5ProximityEdit", rb, "BigWigsK5EditBoxTemplate")
	eb:SetWidth(36)
	eb:SetHeight(16)
	eb:SetPoint("RIGHT", rb, "RIGHT", 0, 0)
	eb:SetFrameLevel(rb:GetFrameLevel() + 2)
	eb:SetTextInsets(6, 4, 0, 0)
	eb:SetNumeric(true)
	eb:SetMaxLetters(2)
	eb.bg = S.Tex(eb, "BACKGROUND", S.COLOR.control, 1)
	eb.bg:SetAllPoints(eb)
	S.Border(eb, S.COLOR.accent, 1)
	eb:Hide()
	eb:SetScript("OnEnterPressed", function()
		local n = tonumber(eb:GetText())
		eb:Hide()
		if n then
			self:SaveRange(n)
			S:Refresh()
		end
	end)
	eb:SetScript("OnEscapePressed", function() eb:Hide() end)
	eb:SetScript("OnEditFocusLost", function() eb:Hide() end)
	eb:SetScript("OnHide", function() eb:ClearFocus() eb:Hide() end) -- also when the panel itself hides
	rb:SetScript("OnClick", function()
		eb:SetText(tostring(Allowed(self.db.profile.range)))
		eb:Show()
		eb:SetFocus()
		eb:HighlightText()
	end)
	rb.text:SetText(range .. " yd")
	frame.rangebadge = rb
	-- In config mode the mouse wheel over the panel scales it; the badge left of the close button
	-- shows the scale (Gui/ConfigWindow.lua C.ScaleWheel).
	frame.scalebadge = S.ScaleWheel(frame,
		function() return self.db.profile.scale or 1 end,
		function(v) self.db.profile.scale = v self:ApplyScale() end, 28, true,
		function() return self:CurrentOpacity() end,
		function(v) self.db.profile.opacity = v self:ApplyOpacity() end)
	-- The panel can always be dragged; in config mode a drag grip left of the scale badge says so.
	-- Parented to the badge, so it shows and hides with it.
	frame.grip = S.DragGrip(frame)
	frame.grip:SetParent(frame.scalebadge)
	frame.grip:SetPoint("RIGHT", frame.scalebadge, "LEFT", -6, 0)

	anchor = frame

	self:ScaleFrames(self:CurrentScale())
	self:ApplyOpacity()
	self:ApplySkin()

	local x = self.db.profile.posx
	local y = self.db.profile.posy
	if x and y then
		local s = anchor:GetEffectiveScale()
		anchor:ClearAllPoints()
		anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		self:ResetAnchor()
	end
end

-- Oldskool skin (Gui\ConfigWindow.lua C.Oldskool): the panel as the original proximity window (BigWigs-Kronos
-- Plugins\Proximity.lua SetupFrames): tooltip background under the otravi title bar, which carries the state
-- color, a 12 pt title with a shadow, the otravi close icon and the list 35 under the top. The distance badge,
-- the Frost Blast section and the config mode scaling stay. The old parts are built the first time the skin is
-- on; a panel that never saw it stays exactly as SetupFrames built it.
local OLD_BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16,
	edgeFile = "Interface\\AddOns\\Bigwigs-k5\\Textures\\otravi-semi-full-border", edgeSize = 32,
	insets = {left = 1, right = 1, top = 20, bottom = 1},
}

function BigWigsProximity:ApplySkin()
	if not anchor then return end
	local f = anchor
	local on = BigWigsK5Config.Oldskool()
	if on and not f.oldparts then
		f:SetBackdrop(OLD_BACKDROP)
		local header = f:CreateFontString(nil, "OVERLAY")
		header:SetWidth(190)
		header:SetHeight(15)
		header:SetPoint("TOP", f, "TOP", 0, -14)
		header:SetFont(L["font"], 12)
		header:SetJustifyH("LEFT")
		header:SetText(f.cheader:GetText())
		header:SetShadowOffset(.8, -.8)
		header:SetShadowColor(0, 0, 0, 1)
		f.oldheader = header
		local close = f:CreateTexture(nil, "ARTWORK")
		close:SetTexture("Interface\\AddOns\\Bigwigs-k5\\Textures\\otravi-close")
		close:SetTexCoord(0, .625, 0, .9333)
		close:SetWidth(20)
		close:SetHeight(14)
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -7, -15)
		local closebutton = CreateFrame("Button", nil, f)
		closebutton:SetWidth(20)
		closebutton:SetHeight(14)
		closebutton:SetPoint("CENTER", close, "CENTER")
		closebutton:SetScript("OnClick", f.CloseAll)
		f.oldparts = {header, close, closebutton}
		-- the K5 parts: panel textures, title, X button and the drag grip
		f.k5parts = {f.cheader, f.close, f.grip}
		for i = 1, table.getn(f.k5panel) do table.insert(f.k5parts, f.k5panel[i]) end
	end
	if not f.oldparts then return end
	for i = 1, table.getn(f.k5parts) do
		if on then f.k5parts[i]:Hide() else f.k5parts[i]:Show() end
	end
	for i = 1, table.getn(f.oldparts) do
		if on then f.oldparts[i]:Show() else f.oldparts[i]:Hide() end
	end
	f.text:ClearAllPoints()
	if on then
		f:SetBackdropColor(24/255, 24/255, 24/255, 1)
		f.text:SetWidth(190)
		f.text:SetPoint("TOP", f, "TOP", 0, -35)
	else
		f:SetBackdropColor(0, 0, 0, 0)
		f.BackdropBorder(f, 0, 0, 0, 0)
		f.text:SetWidth(200 - 2 * PAD)
		f.text:SetPoint("TOP", f, "TOP", 0, -TITLE_H)
	end
	f.oldOn = on or nil
	-- the state color again, on the part that shows it in this look
	f:SetBackdropBorderColor(f.stateR or 1, f.stateG or 1, f.stateB or 1)
	f.rangebadge.Paint(false)
	f.scalebadge.old = on or nil
	f.scalebadge:Refresh()
end

-- Section scale x global scale (Gui\ConfigWindow.lua C.GlobalScale).
function BigWigsProximity:CurrentScale()
	return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale()
end

-- Panel opacity (Ctrl + mouse wheel over the panel in config mode, Gui\ConfigWindow.lua C.ScaleWheel). It is
-- the alpha of the panel frame, so the Frost Blast section and its row fades follow it; the scale badge and the
-- drag grip are not inside the panel and stay readable.
function BigWigsProximity:CurrentOpacity()
	local v = self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

function BigWigsProximity:ApplyOpacity()
	if anchor then anchor:SetAlpha(self:CurrentOpacity()) end
end

function BigWigsProximity:ScaleFrames(scale)
	if not anchor then return end
	anchor:SetScale(scale)
end

-- Applies a changed scale and keeps the panel's top left corner where it is on screen.
function BigWigsProximity:ApplyScale()
	if not anchor then return end
	local scale = self:CurrentScale()
	BigWigsK5Config.SetScaleKeepTopLeft(anchor, scale)
	self:ScaleFrames(scale)
	if self.db.profile.posx and self.db.profile.posy then self:SavePosition() end
end

function BigWigsProximity:ResetAnchor()
	if not anchor then self:SetupFrames() end
	anchor:ClearAllPoints()
	--anchor:SetPoint("CENTER", UIParent, "CENTER")
	anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 500)
	self.db.profile.posx = nil
	self.db.profile.posy = nil
end

function BigWigsProximity:SavePosition()
	if not anchor then self:SetupFrames() end

	local s = anchor:GetEffectiveScale()
	self.db.profile.posx = anchor:GetLeft() * s
	self.db.profile.posy = anchor:GetTop() * s
end

-- Body frame of the Frost Blast section; Plugins\FrostBlast.lua parents its rows to it.
function BigWigsProximity:GetSectionBody()
	self:SetupFrames()
	return anchor.section.body
end

-- Plugins\FrostBlast.lua: the section is open (shown) and shows this many rows.
function BigWigsProximity:SetSectionRows(shown, n)
	sectionShown = shown and true or false
	sectionRows = n or 0
	self:Layout()
end

local function RowsHeight(n)
	return n * ROW_H + (n - 1) * ROW_GAP
end

-- Shows the sections that are active and sets the panel height for them. A panel that was hidden
-- opens at its height; one already on screen eases to it (OnUpdate in SetupFrames).
function BigWigsProximity:Layout()
	if not anchor then return end
	local list = active or debuffActive
	if active then anchor.rangebadge:Show() else anchor.rangebadge:Hide() end
	if not list and not sectionShown then
		anchor.targetHeight = nil
		anchor:Hide()
		return
	end
	local rows = sectionShown and sectionRows or 0
	local section = anchor.section
	local h, sectionTop
	if list then
		anchor.text:SetHeight(LIST_H)
		anchor.text:Show()
		h = TITLE_H + LIST_H
		if rows > 0 then
			section.head:Show()
			sectionTop = h
			h = h + SECTION_HEAD + RowsHeight(rows)
		end
	else
		-- Frost Blast only (the list is off or disabled): the panel is the Frost Blast list.
		SetHeader(L["Frost Blast"])
		anchor:SetBackdropBorderColor(1.0, 1.0, 1.0)
		if rows > 0 then
			anchor.text:Hide()
			section.head:Hide()
			sectionTop = TITLE_H - SECTION_HEAD -- the body lands right under the title bar
			h = TITLE_H + RowsHeight(rows)
		else
			anchor.text:SetText(L["|cff777777Nobody|r"])
			anchor.text:SetHeight(EMPTY_H)
			anchor.text:Show()
			h = TITLE_H + EMPTY_H
		end
	end
	h = h + BOTTOM
	if sectionTop then
		section:ClearAllPoints()
		section:SetPoint("TOPLEFT", anchor, "TOPLEFT", PAD, -sectionTop)
		section:Show()
	else
		section:Hide()
	end
	anchor.targetHeight = h
	if not anchor:IsShown() then
		anchor:SetHeight(h)
		anchor:Show()
	end
end

function BigWigsProximity:StopDebuffTrack()
	debuffActive = false
	debuffTexture = nil
	self:CancelScheduledEvent("bwdebuffupdate")
	self:Layout()
end

function BigWigsProximity:StartDebuffTrack(module, debuff, title)
	if self.db.profile.disabled then return end
	if module and not module.db.profile.proximity then return end

	if module then
		activeModule = module
	end

	if not title then title = L["Has Debuff"] end

	active = false
	debuffActive = true
	debuffTexture = debuff
	self:CancelScheduledEvent("bwproximityupdate")

	self:SetupFrames()

	for k in pairs(hasDebuff) do hasDebuff[k] = nil end
	anchor.text:SetText(L["|cff777777Nobody|r"])

	SetHeader(title)
	anchor:SetBackdropBorderColor(1.0,1.0,1.0)
	self:Layout()

	if not self:IsEventScheduled("bwdebuffupdate") then
		self:ScheduleRepeatingEvent("bwdebuffupdate", self.UpdateDebuff, .1, self)
	end
end

function BigWigsProximity:UpdateDebuff()
	--mod.proximityCheck = function( unit ) return CheckInteractDistance( unit, 3 ) end

	if not debuffActive then return end

	for k in pairs(hasDebuff) do hasDebuff[k] = nil end
	hasDebuff = {}

	local num = BigWigsK5Compat:GetRaidCount()

	for i = 1, num do
		local name = GetRaidRosterInfo(i)
		local unit = "raid"..i
		if UnitExists(unit) and not UnitIsDeadOrGhost(unit) and not UnitIsUnit(unit, "player") then
			for a=1,16 do
				local t,c = BigWigsK5Compat:AuraIcon(unit, a, true);
				if(t == nil) then break; end;
				if(BigWigsK5Compat:SameIcon(t, debuffTexture))
				then
					table.insert(hasDebuff, tostring(coloredNames[unit]))
					break;
				end
			end
		end
		if tablelength(hasDebuff) > 4 then break end
	end

	if tablelength(hasDebuff) == 0 then
		anchor.text:SetText(L["|cff777777Nobody|r"])
	else
		local test = table.concat(hasDebuff, "\n");
		anchor.text:SetText(table.concat(hasDebuff, "\n"))
		local t = time()
	end
end

-- /bwp (a plain SlashCmdList entry; on 1.14.2 ChatEdit_ParseText imports SlashCmdList before every lookup).
SlashCmdList["BIGWIGSK5PROXIMITY"] = function(msg) BigWigsProximity:Slash(msg) end
setglobal("SLASH_BIGWIGSK5PROXIMITY1", "/bwp")
