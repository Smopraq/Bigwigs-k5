-- Bigwigs-k5 raid target bar: the raid icons that are on mobs, how many group members target each of them, a left
-- click to target that mob and a right click to put that icon on your own target. Off by default.
--
-- The raid leader and the assistants (in a party: the leader) can show all 8 icons to set marks; everybody else
-- sees only the icons that are on a mob. Only they may set an icon (vmangos GroupHandler.cpp
-- HandleRaidTargetUpdateOpcode). A second option marks the enemy under the mouse with the next free icon, always or
-- only while a key is held. The order of the icons, which are used and how many mobs get one are the settings of the
-- automarker (Plugins\AddMarks.lua Icons).
--
-- A third option, off by default, shows the bar and lets it mark without a group too. 1.14.2 marks the normal way
-- there. 1.12.1 needs SuperWoW: its SetRaidTarget has a third argument that puts the icon on the own client only
-- (SuperWoW wiki, Features). The Mark button stays raid only.
--
-- How the bar knows who has an icon: the game has no function for it, only GetRaidTargetIndex(unit). So it reads
-- the own target, the unit under the mouse and the target of every group member; on 1.14.2 also the nameplates and
-- the raid flags of the combat log (COMBATLOG_OBJECT_RAIDTARGET1-8 = 1, 2, 4 ... 128). A mob that was seen with an
-- icon keeps it on the bar until it dies, is seen without it, the icon shows on somebody else, the zone changes, or
-- nothing was seen of it for FORGET seconds. A mark given with the mouse is on nobody's target, so its client tells
-- the raid: sync BWK5Mark<icon> <GUID or -> <name>.
--
-- The click on 1.12.1: addons may target there. A group member's target that shows the icon is targeted directly;
-- else by name and then through the nearest enemies, until the target has the icon.
--
-- The click on 1.14.2: only the game's secure buttons may target, and in combat an addon cannot move, show, hide or
-- change them. The code that may run in them in combat has no function that reads a raid icon (1.14.2 framexml
-- restrictedenvironment.lua:77-98), and there is no macro condition for one. So:
--   The buttons sit on the eight places of the bar on their own frame, and the icons drawn under them are plain
--   textures that change at any time. In combat an icon keeps its place, so a click never lands on another one.
--   With a proxy that has the exact targeting mod (Libs\BossSlot\BossSlot.lua) the mob of the icon under the mouse
--   goes in boss slot 1 and the button targets "boss1": the exact mob, also in combat. This is how
--   EnemyFramesKronos does it (Targeting.lua), which uses the same slot; the mouse is on one of the two at a time.
--   Without it a button targets, out of combat, through the group member who has that mob as target, and else and in
--   combat by the name the place had when the fight began (the nearest mob with that name). An icon that comes on
--   the bar in combat goes to a place with its own name or an empty one; when its place cannot target it, it is
--   drawn faded.
-- Setting an icon is not protected on 1.14.2.
--
-- The strip under the icons, for the raid leader and the assistants in a raid: the boss with adds or the trash pack
-- the raid is at, the mobs that get an icon, and the Mark button that starts the marking by hand. What is detected and
-- the marking itself are in Plugins\AddMarks.lua (Detect, Press). The button says "Mark", and "Active" while marking
-- runs: a click then turns it off. The button is a plain one: it works in combat.
-- Lua 5.0 syntax only (no "#", no "...", no "%" operator).

local Compat = BigWigsK5Compat
local vanilla = Compat.isVanilla

BigWigsRaidTargets = BigWigs:NewModule("RaidTargets")
local M = BigWigsRaidTargets
M.revision = 1
M.consoleCmd = "raidtargets"

M.defaultDB = {
	enabled = false,
	solo = false, -- also without a group
	showall = true,
	mouseover = false,
	mousekey = "None", -- "Ctrl", "Alt", "Shift": mark under the mouse only while this key is held
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	posx = nil,
	posy = nil,
}

-- 1.12.1 can mark without a group only with SuperWoW.
local soloWorks = not vanilla or SUPERWOW_VERSION ~= nil

M.consoleOptions = {
	type = "group",
	name = "Raid target bar",
	desc = "The raid icons that are on mobs, with the number of group members targeting each.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Show the raid target bar",
			desc = "In a group: shows each raid icon that is on a mob and how many group members target that mob. Left-click targets it. Right-click puts that icon on your target (raid leader and assistants). Under the icons, the raid leader and assistants see the boss with adds or the trash pack the raid is at. Mark puts icons on those mobs, also with automatic marking off.",
			get = function() return M.db.profile.enabled end,
			set = function(v) M.db.profile.enabled = v M:Toggled() end,
		},
		solo = {
			type = "toggle", order = 1.5,
			name = soloWorks and "Also without a group" or "Also without a group (needs SuperWoW)",
			desc = soloWorks and "Shows the bar and lets you mark enemies with it when you are not in a party or raid."
				or "Marking enemies when you are not in a party or raid needs SuperWoW on this client.",
			get = function() return soloWorks and M.db.profile.solo end,
			set = function(v) M.db.profile.solo = v M:Refresh() end,
			disabled = function() return not soloWorks or not M.db.profile.enabled end,
		},
		showall = {
			type = "toggle", order = 2,
			name = "Show all 8 icons (leader and assistants)",
			desc = "As raid leader or assistant you see all 8 icons, so you can set marks from the bar. Everybody else sees only the icons that are on a mob.",
			get = function() return M.db.profile.showall end,
			set = function(v) M.db.profile.showall = v M:Refresh() end,
			disabled = function() return not M.db.profile.enabled end,
		},
		mouseover = {
			type = "toggle", order = 3,
			name = "Mark enemies under the mouse",
			desc = "As raid leader or assistant: moving the mouse over an enemy without a raid icon gives it the next free one, in the icon order of the automarker below. A mob that has an icon keeps it, and an icon in use is not taken away. Needs the raid target bar.",
			get = function() return M.db.profile.mouseover end,
			set = function(v) M.db.profile.mouseover = v end,
			disabled = function() return not M.db.profile.enabled end,
		},
		mousekey = {
			type = "text", order = 4,
			name = "Mark under the mouse only while held",
			desc = "Enemies under the mouse are marked only while you hold this key. None: always.",
			get = function() return M.db.profile.mousekey end,
			set = function(v) M.db.profile.mousekey = v end,
			validate = {"None", "Ctrl", "Alt", "Shift"},
			disabled = function() return not M.db.profile.enabled or not M.db.profile.mouseover end,
		},
		-- 1.14.2: is the optional proxy patch active (Libs\BossSlot\BossSlot.lua)
		exact = Compat:ExactTargetingLine(5),
	},
}

local SCAN = 0.25    -- seconds between two looks at the units
local FORGET = 300   -- seconds until an icon goes when nothing was seen of its mob
local KILLED = 3     -- 1.12.1: a death line belongs to a marked mob seen this many seconds ago at most
local WAIT = 1       -- seconds a mark waits for the server's answer
local TRIES = 15     -- 1.12.1: how many nearest enemies a click tries
local SYNC = "BWK5Mark"
local ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local PAD = 8
local TITLE_H = 28
local CELL_W, CELL_H, CELL_GAP = 32, 46, 3
local ICON_SIZE = 24
local STRIP_H = 36
local DEMO_COUNT = {1, 0, 2, 3, 5, 4, 9, 18} -- config mode: a number for each icon, star to skull

local held = {}      -- [icon] = {id, name, player, seen, unit}: who has the icon. id: the GUID on 1.14.2; on 1.12.1
                     -- the name of a player and false for a mob. unit: a group member's target that is this mob now
local count = {}     -- [icon] = group members targeting its mob
local place = {}     -- [place on the bar, 1 to 8] = icon
local fixed = {}     -- 1.14.2: [place] = the mob name its button targets, nil when it goes through boss1
local pending = nil  -- the mark given with the mouse that waits: {icon, id, name, at}
local all = false    -- the bar shows all 8 icons
local demo = false
local started = false
local grouped = false -- in a group at the last look
local anchor, cells
local strip          -- the row under the icons with the Mark button
local header, buttons -- 1.14.2: the secure frame and its eight buttons
local lib = nil      -- 1.14.2: the BossSlot library
local exact = false  -- 1.14.2: the proxy answered
local hover = nil    -- the place under the mouse
local inSlot = nil   -- the GUID this bar put in boss slot 1

local function InCombat()
	if vanilla then return UnitAffectingCombat("player") and true or false end
	return InCombatLockdown() and true or false
end

local function InGroup() return Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0 end

-- Without a group, and the option for that is on.
local function Solo() return soloWorks and M.db.profile.solo and not InGroup() and true or false end

local function CanMark()
	if Compat:GetRaidCount() > 0 then return Compat:IsRaidLeaderOrOfficer() and true or false end
	if Compat:GetPartyCount() == 0 then return Solo() end
	if vanilla then return IsPartyLeader() and true or false end
	return UnitIsGroupLeader("player") and true or false
end

local function Bare(name)
	if not name then return nil end
	local dash = string.find(name, "-", 1, true)
	if dash then return string.sub(name, 1, dash - 1) end
	return name
end

------------------------------
--      Who has an icon     --
------------------------------

-- The mob with this icon, or nil (nobody, or a player has it).
local function Mob(icon)
	local h = icon and held[icon]
	if h and not h.player then return h end
	return nil
end

local function Drop(id, keep)
	if not id then return end
	local i
	for i = 1, 8 do
		if i ~= keep and held[i] and held[i].id == id then held[i] = nil end
	end
end

local function Put(icon, id, name, player, now)
	Drop(id, icon)
	local h = held[icon]
	if h and h.name == name and h.player == player and (h.id == id or not id) then
		h.seen = now
	else
		held[icon] = {id = id, name = name, player = player, seen = now}
	end
end

-- Reads one unit. Returns the icon when it is on a living mob.
local function Look(unit, now)
	if not UnitExists(unit) then return nil end
	local name = UnitName(unit)
	if not name then return nil end
	local player = UnitIsPlayer(unit) and true or false
	local id
	if vanilla then
		id = player and name or false
	else
		id = UnitGUID(unit) or false
	end
	local icon = GetRaidTargetIndex(unit)
	if not icon or icon < 1 or icon > 8 then
		Drop(id)
		return nil
	end
	if not player and UnitIsDead(unit) then
		held[icon] = nil
		return nil
	end
	Put(icon, id, name, player, now)
	if player then return nil end
	return icon
end

-- A group member's target: it counts for its icon, and it is a unit the click can use.
local function LookTarget(unit, now)
	local icon = Look(unit, now)
	if icon then
		count[icon] = count[icon] + 1
		held[icon].unit = unit
	end
end

local function Scan(now)
	local i
	for i = 1, 8 do
		count[i] = 0
		if held[i] then held[i].unit = nil end
	end
	Look("mouseover", now)
	if not vanilla then
		for i = 1, 40 do Look("nameplate" .. i, now) end
	end
	local n = Compat:GetRaidCount()
	if n > 0 then
		for i = 1, n do
			Look("raid" .. i, now)
			LookTarget("raid" .. i .. "target", now)
		end
	else
		Look("player", now)
		LookTarget("target", now)
		for i = 1, Compat:GetPartyCount() do
			Look("party" .. i, now)
			LookTarget("party" .. i .. "target", now)
		end
	end
	for i = 1, 8 do
		if held[i] and now - held[i].seen > FORGET then held[i] = nil end
	end
end

------------------------------
--      Places on the bar   --
------------------------------

-- Which icon is on which place. Skull first and without gaps, but while a fight runs or the mouse is on the bar
-- nothing moves: an icon that goes leaves its place empty and a new one takes an empty place.
local function Arrange()
	local frozen = InCombat() or hover ~= nil
	local k, i
	if not frozen or demo then
		all = demo or (M.db.profile.showall and CanMark()) or false
	end
	if all then
		for k = 1, 8 do place[k] = 9 - k end
		return
	end
	if not frozen then
		k = 0
		for i = 8, 1, -1 do
			if Mob(i) then
				k = k + 1
				place[k] = i
			end
		end
		for i = k + 1, 8 do place[i] = nil end
		return
	end
	local on = {}
	for k = 1, 8 do
		if place[k] then
			if Mob(place[k]) then on[place[k]] = true else place[k] = nil end
		end
	end
	for i = 8, 1, -1 do
		local h = Mob(i)
		if h and not on[i] then
			local best
			for k = 8, 1, -1 do
				if not place[k] then
					-- the place whose button has this mob's name, else one without a name, else any
					local rank = fixed[k] == h.name and 3 or not fixed[k] and 2 or 1
					if not best or rank >= best.rank then best = {k = k, rank = rank} end
				end
			end
			if best then place[best.k] = i end
		end
	end
end

------------------------------
--      1.14.2: the clicks  --
------------------------------

-- The mob of the icon under the mouse goes in boss slot 1. entered: the mouse just came on the place, so it is sent
-- even if it was the last one (EnemyFramesKronos can have used the slot since).
local function SendSlot(entered)
	if not exact then return end
	local h = hover and Mob(place[hover])
	local id = h and h.id or nil
	if id == inSlot and not (entered and id) then return end
	inSlot = id
	if id then lib.Set(1, id) else lib.Clear(1) end
end

local function Enter(k)
	hover = k
	cells[k].hl:Show()
	if exact and BigWigsAddMarks and BigWigsAddMarks.FreeSlot then BigWigsAddMarks:FreeSlot() end
	SendSlot(true)
end

local function Leave(k)
	cells[k].hl:Hide()
	if hover ~= k then return end
	hover = nil
	SendSlot()
end

local function CheckProxy()
	if exact or not lib or not lib.IsReady() then return end
	exact = true
	if BigWigsAddMarks and BigWigsAddMarks.HideBossFrames then BigWigsAddMarks.HideBossFrames() end
	lib.Clear(1)
end

local function CellX(k) return PAD + (k - 1) * (CELL_W + CELL_GAP) end

local function SetupButtons()
	header = CreateFrame("Frame", "BigWigsRaidTargetsClicks", UIParent, "SecureFrameTemplate")
	header:SetFrameStrata("MEDIUM")
	header:SetFrameLevel(anchor:GetFrameLevel() + 10)
	header:SetWidth(anchor:GetWidth())
	header:SetHeight(anchor:GetHeight())
	buttons = {}
	local n
	for n = 1, 8 do
		local k = n
		local b = CreateFrame("Button", "BigWigsRaidTargetsClick" .. k, header, "SecureActionButtonTemplate")
		b:SetWidth(CELL_W)
		b:SetHeight(CELL_H)
		b:SetPoint("TOPLEFT", header, "TOPLEFT", CellX(k), -TITLE_H)
		b:RegisterForClicks("AnyUp")
		b:SetAttribute("type1", "macro")
		b:SetScript("OnEnter", function() Enter(k) end)
		b:SetScript("OnLeave", function() Leave(k) end)
		b:SetScript("OnHide", function() Leave(k) end)
		-- right button: no secure action
		b:SetScript("PostClick", function(_, button)
			if button == "RightButton" then M:Mark(k) end
		end)
		b:Hide()
		buttons[k] = b
	end
end

-- Out of combat: puts the buttons over the bar and gives each the macro for the icon on its place. fight: a fight
-- begins, so every place gets its button, also the empty ones an icon can come on later.
local function PlaceButtons(show, fight)
	if vanilla or InCombatLockdown() then return end
	if not header then
		if not show then return end
		SetupButtons()
	end
	local left, top, scale = anchor:GetLeft(), anchor:GetTop(), anchor:GetScale()
	if left and top and (header.x ~= left or header.y ~= top or header.s ~= scale) then
		header.x, header.y, header.s = left, top, scale
		header:SetScale(scale)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
	local k
	for k = 1, 8 do
		local b = buttons[k]
		local h = Mob(place[k])
		local macro = ""
		fixed[k] = nil
		if exact then
			macro = "/target [@boss1,exists]"
		elseif h then
			if h.unit then
				macro = "/target [nocombat,@" .. h.unit .. ",exists]\n/stopmacro [nocombat,@" .. h.unit .. ",exists]\n"
			end
			macro = macro .. "/targetexact " .. h.name .. "\n/cleartarget [dead]"
			fixed[k] = h.name
		end
		if b.macro ~= macro then
			b.macro = macro
			b:SetAttribute("macrotext", macro)
		end
		if show and (fight or (place[k] and not demo)) then b:Show() else b:Hide() end
	end
end

------------------------------
--      1.12.1: the click   --
------------------------------

local function TargetIcon(icon)
	Scan(GetTime())
	local h = Mob(icon)
	if not h then return end
	if h.unit then
		TargetUnit(h.unit)
		return
	end
	Compat:TargetByName(h.name)
	if GetRaidTargetIndex("target") == icon then return end
	local i
	for i = 1, TRIES do
		TargetNearestEnemy()
		if GetRaidTargetIndex("target") == icon then return end
	end
	ClearTarget() -- never leave another mob targeted
end

------------------------------
--      Marking             --
------------------------------

local function SetIcon(unit, icon)
	if vanilla and not InGroup() then
		SetRaidTarget(unit, icon, true) -- SuperWoW: on the own client only
	else
		SetRaidTarget(unit, icon)
	end
end

-- Right click: this icon on the own target.
function M:Mark(k)
	local icon = place[k]
	if demo or not icon or not CanMark() or not UnitExists("target") then return end
	SetIcon("target", icon)
end

-- The key of the option "Mark under the mouse only while held" is held, or there is none.
local function KeyHeld()
	local key = M.db.profile.mousekey
	if key == "Ctrl" then return IsControlKeyDown() end
	if key == "Alt" then return IsAltKeyDown() end
	if key == "Shift" then return IsShiftKeyDown() end
	return true
end

-- The enemy under the mouse gets the next free icon. One mark at a time: the next one goes when the server's answer
-- came, so the same mob never gets two.
function M:MouseOver()
	if not started or not self.db.profile.mouseover or pending or not KeyHeld() or not CanMark() then return end
	if not UnitExists("mouseover") or UnitIsPlayer("mouseover") or UnitPlayerControlled("mouseover") then return end
	if UnitIsDead("mouseover") or not UnitIsEnemy("player", "mouseover") or not UnitCanAttack("player", "mouseover") then return end
	local icon = GetRaidTargetIndex("mouseover")
	if icon and icon > 0 then return end
	local name = UnitName("mouseover")
	if not name then return end
	-- a mob that the automarker takes care of
	if BigWigsAddMarks and BigWigsAddMarks.Wants and BigWigsAddMarks:Wants(name) then return end
	local now = GetTime()
	Scan(now)
	local list, max = BigWigsAddMarks:Icons()
	local marked = 0
	local i
	for i = 1, 8 do
		if Mob(i) then marked = marked + 1 end
	end
	if marked >= max then return end
	for i = 1, table.getn(list) do
		local free = list[i]
		if not held[free] then
			pending = {icon = free, id = not vanilla and UnitGUID("mouseover") or false, name = name, at = now}
			SetIcon("mouseover", free)
			-- without a group the icon can be there at once: then there is no answer to wait for
			if pending and Solo() and GetRaidTargetIndex("mouseover") == free then
				Put(free, pending.id, name, false, now)
				pending = nil
				self:Refresh()
			end
			return
		end
	end
end

-- An icon in the raid changed.
function M:RAID_TARGET_UPDATE()
	local now = GetTime()
	local i
	if vanilla then
		-- a mob has no id there: the unit that showed the icon at the last look tells that it lost it
		for i = 1, 8 do
			local h = Mob(i)
			if h and h.unit and UnitName(h.unit) == h.name and GetRaidTargetIndex(h.unit) ~= i then held[i] = nil end
		end
	end
	local p = pending
	if p then
		pending = nil
		Put(p.icon, p.id, p.name, false, now)
		if Compat:GetRaidCount() > 0 then
			self:TriggerEvent("BigWigs_SendSync", SYNC .. p.icon .. " " .. (p.id or "-") .. " " .. p.name)
		end
	end
	self:Refresh()
	if p then self:MouseOver() end
end

-- Another client gave this icon with the mouse. Only from a player in sight: the sync reaches every zone.
function M:BigWigs_RecvSync(sync, rest, nick)
	local _, _, icon = string.find(sync, "^" .. SYNC .. "([1-8])$")
	nick = Bare(nick)
	if not icon or not rest or not nick or nick == UnitName("player") then return end
	local _, _, id, name = string.find(rest, "^(%S+) (.+)$")
	if not id then return end
	if vanilla or id == "-" then id = false end
	local i
	for i = 1, Compat:GetRaidCount() do
		if Bare(UnitName("raid" .. i)) == nick then
			if UnitIsVisible("raid" .. i) then
				Put(tonumber(icon), id, name, false, GetTime())
				self:Refresh()
			end
			return
		end
	end
end

------------------------------
--      Combat log          --
------------------------------

-- 1.14.2: the raid flags of a combat log line show the icon of the mob, also when nobody targets it.
local function Logged(id, name, flags, now)
	if not id or not name or type(flags) ~= "number" or not string.find(id, "^Creature%-") then return end
	local low = flags - math.floor(flags / 256) * 256
	local i, flag = 1, 1
	while i <= 8 do
		if low == flag then
			Put(i, id, name, false, now)
			return
		end
		i, flag = i + 1, flag * 2
	end
	Drop(id)
end

function M:COMBAT_LOG_EVENT_UNFILTERED()
	if not InGroup() and not Solo() then return end
	local _, sub, _, sGUID, sName, _, sRaidFlags, dGUID, dName, _, dRaidFlags = CombatLogGetCurrentEventInfo()
	if sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" or sub == "UNIT_DISSIPATES" then
		if dGUID and not string.find(dGUID, "^Player%-") then Drop(dGUID) end
		return
	end
	local now = GetTime()
	Logged(sGUID, sName, sRaidFlags, now)
	Logged(dGUID, dName, dRaidFlags, now)
end

-- 1.12.1: the line has only the name (UNITDIESOTHER "%s dies.", SELFKILLOTHER "You have slain %s!",
-- UNITDESTROYEDOTHER "%s is destroyed."). Of the marked mobs with that name that are not in sight alive, the one
-- seen last is the one that died, when that was a moment ago: a mob that is being killed is somebody's target.
function M:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	local now = GetTime()
	Scan(now)
	local best, i
	for i = 1, 8 do
		local h = Mob(i)
		if h and h.seen ~= now and now - h.seen <= KILLED and (not best or h.seen > held[best].seen)
			and (msg == string.format(UNITDIESOTHER, h.name) or msg == string.format(SELFKILLOTHER, h.name)
			or msg == string.format(UNITDESTROYEDOTHER, h.name)) then
			best = i
		end
	end
	if best then held[best] = nil end
	self:Refresh()
end

------------------------------
--          Bar             --
------------------------------

function M:SetupFrames()
	if anchor then return end
	local S = BigWigsK5Config
	local f = CreateFrame("Frame", "BigWigsRaidTargetsAnchor", UIParent)
	f:Hide()
	f:SetWidth(2 * PAD + 8 * CELL_W + 7 * CELL_GAP)
	f:SetHeight(TITLE_H + CELL_H + CELL_GAP + STRIP_H + PAD)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function()
		-- 1.14.2: the buttons cannot follow in combat
		if vanilla or not InCombatLockdown() then f:StartMoving() end
	end)
	f:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local left, top = f:GetLeft(), f:GetTop()
		if left and top then
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		M:SavePosition()
	end)
	-- the panel around the icons shows in config mode only
	f.title = S.Panel(f, "Raid target bar")
	f.scalebadge = S.ScaleWheel(f,
		function() return M.db.profile.scale or 1 end,
		function(v)
			if not vanilla and InCombatLockdown() then return end
			M.db.profile.scale = v
			M:ApplyScale()
		end, 8, true,
		function() return M:CurrentOpacity() end,
		function(v) M.db.profile.opacity = v M:ApplyOpacity() end)
	f.grip = S.DragGrip(f)
	f.grip:SetParent(f.scalebadge)
	f.grip:SetPoint("RIGHT", f.scalebadge, "LEFT", -6, 0)
	cells = {}
	local n
	for n = 1, 8 do
		local k = n
		local c = CreateFrame("Button", nil, f)
		cells[k] = c
		c:SetWidth(CELL_W)
		c:SetHeight(CELL_H)
		c:SetPoint("TOPLEFT", f, "TOPLEFT", CellX(k), -TITLE_H)
		c.bg = S.Tex(c, "BACKGROUND", S.COLOR.bg, 0.8)
		c.bg:SetAllPoints(c)
		local b1, b2, b3, b4 = S.Border(c, S.COLOR.line, 0.12)
		c.k5 = {c.bg, b1, b2, b3, b4}
		c.icon = c:CreateTexture(nil, "ARTWORK")
		c.icon:SetTexture(ICONS)
		c.icon:SetWidth(ICON_SIZE)
		c.icon:SetHeight(ICON_SIZE)
		c.icon:SetPoint("BOTTOM", c, "BOTTOM", 0, 4)
		c.text = S.Text(c, GameFontHighlight)
		c.text:SetJustifyH("CENTER")
		c.text:SetPoint("TOP", c, "TOP", 0, -4)
		c.hl = S.Tex(c, "OVERLAY", {1, 1, 1}, 0.1)
		c.hl:SetAllPoints(c)
		c.hl:Hide()
		if vanilla then
			c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			c:SetScript("OnEnter", function() Enter(k) end)
			c:SetScript("OnLeave", function() Leave(k) end)
			c:SetScript("OnHide", function() Leave(k) end)
			c:SetScript("OnClick", function()
				if arg1 == "RightButton" then
					M:Mark(k)
				elseif place[k] and not demo then
					TargetIcon(place[k])
				end
			end)
		else
			c:EnableMouse(false) -- the secure button over it takes the mouse
		end
		c:Hide()
	end
	anchor = f
	self:SetupStrip()
	self:ConfigLook()
	f:SetScale(self:CurrentScale())
	self:ApplyOpacity()
	local x, y = self.db.profile.posx, self.db.profile.posy
	if x and y then
		local s = f:GetEffectiveScale()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 600)
	end
end

function M:SetupStrip()
	local S = BigWigsK5Config
	local s = CreateFrame("Frame", nil, anchor)
	strip = s
	s:SetWidth(8 * CELL_W + 7 * CELL_GAP)
	s:SetHeight(STRIP_H)
	s:SetPoint("TOPLEFT", anchor, "TOPLEFT", PAD, -TITLE_H - CELL_H - CELL_GAP)
	s.bg = S.Tex(s, "BACKGROUND", S.COLOR.bg, 0.8)
	s.bg:SetAllPoints(s)
	local b1, b2, b3, b4 = S.Border(s, S.COLOR.line, 0.12)
	s.k5 = {s.bg, b1, b2, b3, b4}
	s.run = S.Tex(s, "ARTWORK", S.COLOR.accent) -- blue edge while it marks
	s.run:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
	s.run:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 0, 0)
	s.run:SetWidth(2)
	-- a fixed width and height keep each text on one line; the tooltip of the button has all the names
	s.title = S.Text(s, GameFontHighlight)
	s.title:SetPoint("TOPLEFT", s, "TOPLEFT", 8, -4)
	s.title:SetWidth(8 * CELL_W + 7 * CELL_GAP - 82)
	s.title:SetHeight(14)
	s.mobs = S.Text(s, GameFontHighlightSmall)
	s.mobs:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 8, 5)
	s.mobs:SetWidth(8 * CELL_W + 7 * CELL_GAP - 82)
	s.mobs:SetHeight(12)
	local function Click()
		if demo or not BigWigsAddMarks then return end
		BigWigsAddMarks:Press()
		M:Refresh()
	end
	s.button = S.WindowButton(s, 62, 24, "Mark", "accent")
	s.button:SetPoint("RIGHT", s, "RIGHT", -6, 0)
	s.button:SetScript("OnClick", Click)
	-- Oldskool skin: the game's red button
	s.oldbutton = CreateFrame("Button", "BigWigsRaidTargetsMark", s, "UIPanelButtonTemplate")
	s.oldbutton:SetWidth(62)
	s.oldbutton:SetHeight(24)
	s.oldbutton:SetPoint("RIGHT", s, "RIGHT", -6, 0)
	s.oldbutton:SetText("Mark")
	s.oldbutton:SetScript("OnClick", Click)
	s:Hide()
end

-- The strip shows the boss or trash pack, or that there is nothing to mark. Config mode: a sample.
function M:PaintStrip()
	local S = BigWigsK5Config
	local old = S.Oldskool()
	local found, marking, auto
	if demo then
		found = {title = "Trash pack", list = {"Molten Giant", "Molten Destroyer"}}
	elseif Compat:GetRaidCount() > 0 and CanMark() and BigWigsAddMarks and BigWigs:IsModuleActive(BigWigsAddMarks) then
		found, marking, auto = BigWigsAddMarks:Detect()
	else
		strip:Hide()
		if strip.old then strip.old:Hide() end
		return
	end
	local dim = found and 1 or 0.7
	local title, mobs = S.COLOR.text, S.COLOR.muted
	local names = found and table.concat(found.list, ", ") or "Target a boss with adds or trash"
	strip.title:SetText(found and found.title or "Nothing to mark")
	strip.mobs:SetText(names)
	if old then
		strip.title:SetTextColor(1, 0.8, 0, dim)
		strip.mobs:SetTextColor(1, 1, 1, dim)
	else
		strip.title:SetTextColor(title[1], title[2], title[3], dim)
		strip.mobs:SetTextColor(mobs[1] + 0.1, mobs[2] + 0.1, mobs[3] + 0.1, dim)
	end
	S.Solid(strip.bg, S.COLOR.bg[1], S.COLOR.bg[2], S.COLOR.bg[3], found and 0.8 or 0.45)
	if marking and not old then strip.run:Show() else strip.run:Hide() end
	local button, other = strip.button, strip.oldbutton
	if old then button, other = other, button end
	other:Hide()
	button:Show()
	-- the button never goes away: "Mark" starts the marking, "Active" turns it off
	strip.button.text:SetText(marking and "Active" or "Mark")
	strip.oldbutton:SetText(marking and "Active" or "Mark")
	button:SetAlpha(found and 1 or 0.35)
	button:EnableMouse(found and not demo and true or false)
	strip.button.tipTitle = found and found.title or nil
	strip.button.tipText = found and "Puts raid icons on: " .. names .. "."
		.. (auto and " Click to turn it off, and automatic marking too." or marking and " Click to turn it off." or "") or nil
	strip:SetAlpha(demo and not self.db.profile.enabled and 0.35 or 1)
	strip:Show()
	if strip.old then
		if old then strip.old:Show() else strip.old:Hide() end
	end
end

-- The panel around the icons and the mouse of the bar: config mode only, so in play nothing but the icons takes a
-- click. An option that is off shows as "Raid target bar off" in red over faded icons (as the res panel).
function M:ConfigLook()
	local S = BigWigsK5Config
	local f = anchor
	local old = S.Oldskool()
	local off = demo and not self.db.profile.enabled
	local k
	f:EnableMouse(demo)
	for k = 1, table.getn(f.k5panel) do
		if demo and not old then f.k5panel[k]:Show() else f.k5panel[k]:Hide() end
	end
	if f.oldbox then
		if demo and old then f.oldbox:Show() else f.oldbox:Hide() end
	end
	if demo then f.title:Show() else f.title:Hide() end
	f.title:SetText(off and "Raid target bar off" or "Raid target bar")
	if off then
		f.title:SetTextColor(1, 0.3, 0.3)
	elseif old then
		f.title:SetTextColor(1, 0.8, 0)
	else
		f.title:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
	end
	for k = 1, 8 do
		if vanilla then cells[k]:EnableMouse(not demo) end
	end
end

-- Oldskool skin (Gui\ConfigWindow.lua C.Oldskool): tooltip boxes with a grey border and yellow numbers, and the
-- dialog box of the original anchors in config mode. Built the first time the skin is on.
local OLD_CELL = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16,
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
	insets = {left = 2, right = 2, top = 2, bottom = 2},
}
local OLD_BOX = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", tile = true, tileSize = 16,
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
	insets = {left = 4, right = 4, top = 4, bottom = 4},
}

-- A backdrop frame behind the parts of parent. 1.14.2 needs the template for SetBackdrop, 1.12.1 has none.
local function OldBack(parent, level, backdrop)
	local o = CreateFrame("Frame", nil, anchor, BackdropTemplateMixin and "BackdropTemplate" or nil)
	o:SetAllPoints(parent)
	o:SetFrameLevel(level)
	o:SetBackdrop(backdrop)
	o:SetBackdropColor(0, 0, 0, 0.8)
	o:SetBackdropBorderColor(.5, .5, .5)
	return o
end

function M:ApplySkin()
	if not anchor then return end
	local on = BigWigsK5Config.Oldskool()
	local k, i
	if on and not anchor.oldbox then
		local level = anchor:GetFrameLevel()
		anchor.oldbox = OldBack(anchor, level, OLD_BOX)
		for k = 1, 8 do
			cells[k]:SetFrameLevel(level + 3)
			cells[k].old = OldBack(cells[k], level + 2, OLD_CELL)
		end
		strip:SetFrameLevel(level + 3)
		strip.button:SetFrameLevel(level + 4)
		strip.oldbutton:SetFrameLevel(level + 4)
		strip.old = OldBack(strip, level + 2, OLD_CELL)
	end
	for k = 1, 8 do
		local c = cells[k]
		for i = 1, table.getn(c.k5) do
			if on then c.k5[i]:Hide() else c.k5[i]:Show() end
		end
	end
	for i = 1, table.getn(strip.k5) do
		if on then strip.k5[i]:Hide() else strip.k5[i]:Show() end
	end
	anchor.scalebadge.old = on or nil
	anchor.scalebadge:Refresh()
	self:ConfigLook()
	self:Paint()
end

function M:CurrentScale() return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale() end

function M:CurrentOpacity()
	local v = self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

function M:ApplyOpacity() if anchor then anchor:SetAlpha(self:CurrentOpacity()) end end

function M:ApplyScale()
	-- 1.14.2 in combat: the buttons cannot follow; PLAYER_REGEN_ENABLED calls this again
	if not anchor or (not vanilla and InCombatLockdown()) then return end
	BigWigsK5Config.SetScaleKeepTopLeft(anchor, self:CurrentScale())
	if self.db.profile.posx and self.db.profile.posy then self:SavePosition() end
end

function M:SavePosition()
	if not anchor or not anchor:GetLeft() then return end
	local s = anchor:GetEffectiveScale()
	self.db.profile.posx = anchor:GetLeft() * s
	self.db.profile.posy = anchor:GetTop() * s
end

function M:Paint()
	local S = BigWigsK5Config
	local old = S.Oldskool()
	local off = demo and not self.db.profile.enabled
	local k
	for k = 1, 8 do
		local c = cells[k]
		local icon = place[k]
		if icon and (demo or all or Mob(icon)) then
			local h = Mob(icon)
			local n = demo and DEMO_COUNT[icon] or count[icon] or 0
			local col = math.floor((icon - 1) / 4)
			local x = icon - 1 - col * 4
			c.icon:SetTexCoord(x / 4, (x + 1) / 4, col / 4, (col + 1) / 4)
			if demo or h then
				c.text:SetText(n)
				if n == 0 then
					c.text:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
				elseif old then
					c.text:SetTextColor(1, 0.8, 0)
				else
					c.text:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
				end
			else
				c.text:SetText("")
			end
			-- an icon on nobody is faded; so is one whose button has another name (1.14.2 without the proxy mod)
			local a = 1
			if off or (not demo and not h) then
				a = 0.35
			elseif not demo and not vanilla and not exact and InCombatLockdown() and fixed[k] ~= h.name then
				a = 0.6
			end
			c:SetAlpha(a)
			c:Show()
			if c.old then
				if old then c.old:Show() else c.old:Hide() end
			end
		else
			c:Hide()
			if c.old then c.old:Hide() end
		end
	end
	self:PaintStrip()
end

function M:Refresh(fight)
	if not anchor then return end
	local group = InGroup()
	local on = started and (group or Solo())
	local now = GetTime()
	if pending and now - pending.at > WAIT then pending = nil end
	if not on or group ~= grouped then held, pending = {}, nil end -- the icons of a group are not those without one
	grouped = group
	if on then
		CheckProxy()
		Scan(now)
	end
	if on or demo then
		Arrange()
		self:Paint()
		anchor:Show()
	else
		anchor:Hide()
	end
	PlaceButtons(on, fight == true)
	if hover then SendSlot() end
end

------------------------------
--      On and off          --
------------------------------

-- With a key set, the mouse can be on the enemy already when the key goes down, and 1.12.1 has no event for a key.
function M:Tick()
	self:Refresh()
	if self.db.profile.mousekey ~= "None" then self:MouseOver() end
end

-- Config mode (Gui\Demo.lua): all icons with sample numbers in a panel that can be moved and scaled
function M:SetDemo(on)
	demo = on and true or false
	if not demo then all = false end
	self:SetupFrames()
	self:ConfigLook()
	self:Refresh()
end

function M:Forget()
	held, pending = {}, nil
	self:Refresh()
end

function M:PLAYER_REGEN_DISABLED()
	self:Refresh(true)
end

function M:PLAYER_REGEN_ENABLED()
	if exact and BigWigsAddMarks and BigWigsAddMarks.HideBossFrames then BigWigsAddMarks.HideBossFrames() end
	self:ApplyScale()
	self:Refresh()
end

local EVENTS = {"RAID_TARGET_UPDATE", "BigWigs_RecvSync", "UPDATE_MOUSEOVER_UNIT", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	vanilla and "CHAT_MSG_COMBAT_HOSTILE_DEATH" or "COMBAT_LOG_EVENT_UNFILTERED"}
local HANDLERS = {"RAID_TARGET_UPDATE", "BigWigs_RecvSync", "MouseOver", "Forget",
	"Forget", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	vanilla and "CHAT_MSG_COMBAT_HOSTILE_DEATH" or "COMBAT_LOG_EVENT_UNFILTERED"}

function M:Start()
	if started then return end
	started = true
	if not vanilla then lib = Compat:BossSlot() end
	local i
	for i = 1, table.getn(EVENTS) do self:RegisterEvent(EVENTS[i], HANDLERS[i]) end
	self:ScheduleRepeatingEvent("BigWigsRaidTargetsScan", self.Tick, SCAN, self)
	self:Refresh()
end

function M:Stop()
	if not started then return end
	started = false
	local i
	for i = 1, table.getn(EVENTS) do
		-- PLAYER_REGEN_ENABLED stays: in combat the buttons cannot be hidden before the fight ends
		if EVENTS[i] ~= "PLAYER_REGEN_ENABLED" and self:IsEventRegistered(EVENTS[i]) then self:UnregisterEvent(EVENTS[i]) end
	end
	self:CancelScheduledEvent("BigWigsRaidTargetsScan")
	hover = nil
	SendSlot()
	held, pending = {}, nil
	self:Refresh()
end

-- the option changed
function M:Toggled()
	if self.db.profile.enabled and BigWigs:IsModuleActive(self) then self:Start() else self:Stop() end
	if anchor then self:ConfigLook() end
	self:Refresh()
end

-- The automarker leaves the boss slots alone while the mouse is on the bar
function M:UsesSlot() return exact and hover ~= nil end

function M:OnEnable()
	self:SetupFrames()
	self:ApplySkin()
	if self.db.profile.enabled then self:Start() end
end

function M:OnDisable()
	self:Stop()
end
