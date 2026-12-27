-- Bigwigs-k5: "Unnoticed pulls" of the Threat page, off by default. Shows "<mob> is on <player>" when an elite or boss
-- in a raid zone fights a raid member while neither the raid leader nor any assistant has that mob targeted.
-- Only the raid leader and the assistants see it, each on the own screen; nothing is sent.
-- Plugins\Threat.lua holds the option and calls P:Tick next to T:Tick, so it also works without the threat panel.
--
-- How a mob is found:
--   Units: the target of every raid member and the unit under the mouse, on 1.14.2 also the nameplates. The mob must
--   be in combat with a raid member as its target.
--   Combat log: a melee swing of the mob at a raid member, for a mob that no unit shows. The log does not tell that a
--   mob is an elite, so this counts only for names that a unit showed as elite or boss before.
-- The mob must stay unnoticed for WAIT seconds, so a pull that the leader is just about to target gives no message.
--
-- Once per mob, by its id (ThreatCount.lua, Mobs). 1.12.1 without SuperWoW has no ids: there it is once per name until
-- nobody in the raid is in combat. Two units can still be compared there (UnitIsUnit), but a line in the combat log
-- can not: it is skipped while the leader or an assistant has any mob with that name targeted.
-- Lua 5.0 syntax only.

BigWigsK5ThreatPull = {}
local P = BigWigsK5ThreatPull
local C = BigWigsK5ThreatCount
local Compat = BigWigsK5Compat
local BZ = AceLibrary("Babble-Zone-2.2")

local SCAN = 0.5 -- seconds between two looks at the units
local WAIT = 2   -- seconds a mob must stay unnoticed
local KEEP = 4   -- seconds without a sign of the mob after which it is forgotten (longer than a slow swing)

local ZONES = {
	[BZ["Molten Core"]] = true,
	[BZ["Onyxia's Lair"]] = true,
	[BZ["Blackwing Lair"]] = true,
	[BZ["Zul'Gurub"]] = true,
	[BZ["Ruins of Ahn'Qiraj"]] = true,
	[BZ["Ahn'Qiraj"]] = true,
	[BZ["Naxxramas"]] = true,
}
local STRONG = {elite = true, rareelite = true, worldboss = true}

local on = false    -- option on, raid zone, and you are the leader or an assistant of a raid
local zone          -- the zone the tables below belong to
local lastScan = 0
local strong = {}   -- [mob name] = true: seen as elite or boss
local open = {}     -- [mob key] = {since, last, who, unit}: fights a raid member and is not called out yet;
                    -- unit: when a unit last showed it
local called = {}   -- [mob key] = true
local noticed = {}  -- [mob key] = true: a target of the leader or an assistant, at the last look
local eyes = {}     -- the units of those targets
local parsers = {}

local function Wipe(t)
	for k in pairs(t) do t[k] = nil end
end

-- a living mob that can be attacked, as Living in Threat.lua
local function Mob(unit)
	return UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDead(unit) and not UnitIsPlayer(unit)
end

local function Sign(key, who, now)
	if called[key] then return end
	local e = open[key]
	if not e then
		e = {since = now}
		open[key] = e
	end
	e.last, e.who = now, who
	return e
end

local function Seen(unit)
	if C.exact then return noticed[C.UnitKey(unit)] end
	local i
	for i = 1, table.getn(eyes) do
		if UnitIsUnit(unit, eyes[i]) then return true end
	end
	return false
end

local function Look(unit, now)
	if not Mob(unit) or not STRONG[UnitClassification(unit)] then return end
	local name = UnitName(unit)
	if not name then return end
	strong[name] = true
	if not UnitAffectingCombat(unit) or not UnitIsPlayer(unit .. "target") then return end
	local who = UnitName(unit .. "target")
	if who and C.Roster[who] and not Seen(unit) then
		local e = Sign(C.UnitKey(unit), who, now)
		if e then e.unit = now end
	end
end

local function Scan(now)
	local n = Compat:GetRaidCount()
	local fight = false
	local i
	Wipe(noticed)
	eyes = {}
	for i = 1, n do
		local _, rank = GetRaidRosterInfo(i)
		local unit = "raid" .. i .. "target"
		if rank and rank > 0 and Mob(unit) then
			noticed[C.UnitKey(unit)] = true
			table.insert(eyes, unit)
		end
		if UnitAffectingCombat("raid" .. i) then fight = true end
	end
	if not fight then
		Wipe(open)
		if not C.exact then Wipe(called) end
	end
	for i = 1, n do Look("raid" .. i .. "target", now) end
	Look("mouseover", now)
	if not Compat.isVanilla then
		for i = 1, 40 do Look("nameplate" .. i, now) end
	end
	local key, e
	for key, e in pairs(open) do
		-- noticed; one that a unit showed in this look is not (1.12.1: another mob with the same name)
		if noticed[key] and e.unit ~= now or now - e.last > KEEP then
			open[key] = nil
		elseif now - e.since >= WAIT then
			open[key] = nil
			called[key] = true
			BigWigsThreat:Message(C.Name(key) .. " is on " .. e.who, "Attention", true)
		end
	end
end

-- four times per second, also while the panel is hidden (the driver frame in Threat.lua SetupFrames)
function P:Tick(now)
	on = C.active and BigWigsThreat.db.profile.pullMsg and Compat:GetRaidCount() > 0 and ZONES[GetRealZoneText()]
		and Compat:IsRaidLeaderOrOfficer() and true or false
	if not on then
		if next(open) then Wipe(open) end
		return
	end
	if zone ~= GetRealZoneText() then
		zone = GetRealZoneText()
		Wipe(open)
		Wipe(called)
	end
	if now - lastScan < SCAN then return end
	lastScan = now
	Scan(now)
end

function P:Died(key) open[key] = nil end

------------------------------
--        Combat log        --
------------------------------

local function Swing(name, key, who)
	if key and strong[name] and C.Roster[who] and not C.Roster[name] then Sign(key, who, GetTime()) end
end

-- 1.14.2: the fields of COMBAT_LOG_EVENT_UNFILTERED (Threat.lua TauntWatch)
function P.Log(sub, sGUID, src, dst)
	if not on or sub ~= "SWING_DAMAGE" and sub ~= "SWING_MISSED" then return end
	local id = C.Id(sGUID)
	if id then Swing(src, src .. "#" .. id, dst) end
end

-- 1.12.1: the combat text
local H = {}
function H.other(mob, who) Swing(mob, C.Key(mob), who) end
function H.me(mob) Swing(mob, C.Key(mob), UnitName("player")) end

local HITS = {"other", "COMBATHITOTHEROTHER", "other", "COMBATHITCRITOTHEROTHER",
	"other", "COMBATHITSCHOOLOTHEROTHER", "other", "COMBATHITCRITSCHOOLOTHEROTHER"}
local MISSES = {"other", "MISSEDOTHEROTHER", "other", "VSDODGEOTHEROTHER", "other", "VSPARRYOTHEROTHER",
	"other", "VSBLOCKOTHEROTHER", "other", "VSABSORBOTHEROTHER", "other", "VSRESISTOTHEROTHER", "other", "VSIMMUNEOTHEROTHER"}
P.events = {
	COMBAT_CREATURE_VS_SELF_HITS = {"me", "COMBATHITOTHERSELF", "me", "COMBATHITCRITOTHERSELF",
		"me", "COMBATHITSCHOOLOTHERSELF", "me", "COMBATHITCRITSCHOOLOTHERSELF"},
	COMBAT_CREATURE_VS_SELF_MISSES = {"me", "MISSEDOTHERSELF", "me", "VSDODGEOTHERSELF", "me", "VSPARRYOTHERSELF",
		"me", "VSBLOCKOTHERSELF", "me", "VSABSORBOTHERSELF", "me", "VSRESISTOTHERSELF", "me", "VSIMMUNEOTHERSELF"},
	COMBAT_CREATURE_VS_PARTY_HITS = HITS, COMBAT_CREATURE_VS_CREATURE_HITS = HITS,
	COMBAT_CREATURE_VS_PARTY_MISSES = MISSES, COMBAT_CREATURE_VS_CREATURE_MISSES = MISSES,
}

function P:Setup() parsers = Compat.isVanilla and C.Parsers(self.events) or {} end

function P:Text(ev, text)
	if on and parsers[ev] then C.Parse(parsers[ev], H, text) end
end
