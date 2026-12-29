-- Bigwigs-k5 threat meter.
-- A flat panel (same look as the Proximity panel) with the threat of every group member on your current
-- target, plus a warning when you come close to pulling aggro.
-- Every player's client counts its own threat (Plugins\ThreatCount.lua) and sends it to the group the way
-- KLH Threat Meter does. All panels show the number that player sent, so all panels agree.
-- Every mob has its own numbers, also when mobs share a name: a mob is "name#id" (ThreatCount.lua, Mobs).
-- Players who send nothing, and players whose meter cannot say which mob a number is for, are counted by one Big
-- Wigs player per mob (Plugins\ThreatWatch.lua), who sends the result to all.
-- Alerts follow the mob and are only for you: "Aggro on you!" when a boss turns to you (from the target of your
-- target, not on trash), and "High threat: 92%" before you pull aggro of an elite or boss, measured against the threat that
-- pulls aggro on the server (110% of the holder's threat in melee, 130% at range).
-- Three more alerts, each off until switched on: "Aggro in 4s" (when you will pull aggro within 5 seconds at
-- the current gains), a failed Taunt or Growl, and a Salvation check on a ready check (Alliance groups).
-- "Unnoticed pulls" (off until switched on), for the raid leader and assistants: Plugins\ThreatPull.lua.
-- In a party or raid the panel stays on screen the whole time, also without a fight or numbers (T:Stays, T:Idle).
-- The title bar shows the mob and, after it, a signal icon for the kind of numbers on the panel (Signal, SetSignal).
-- A right-click on the panel opens the options window on the Threat page (T:OpenOptions).
-- Lua 5.0 syntax only.

BigWigsThreat = BigWigs:NewModule("Threat")
local T = BigWigsThreat
T.revision = 1
T.consoleCmd = "threatmeter"

T.defaultDB = {
	enabled = true,
	rows = 6,
	warn = true,
	warnAt = 90, -- percent of the threat that pulls aggro (110% melee, 130% ranged of the holder's threat)
	switchMsg = true, -- "Aggro on you!" when a boss turns to you
	otherMsg = false, -- also when a boss turns to another player (a new key: no old saved setting turns it on)
	countdown = false, -- "Aggro in 4s": when you pull aggro at the current rates of gain (new key, starts off)
	tauntFail = false, -- a failed Taunt or Growl: yours, and a group member's on your target (new key, starts off)
	salvation = false, -- ready check, Alliance with a paladin: Salvation on tanks, and who has none (new key, starts off)
	pullMsg = false, -- "Molten Giant is on Bob": a mob the leader and assistants have not targeted (Plugins\ThreatPull.lua)
	log = false, -- record every raid boss fight (Plugins\ThreatLog.lua)
	warnSound = true,
	allMobs = false, -- one row per player and mob, for every mob (OmenClassic Overview)
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	skin = "K5", -- panel look: "K5" or "KTM" (KLH Threat Meter style), switched on the panel in config mode
	posx = nil,
	posy = nil,
}

local Compat = BigWigsK5Compat
local C = BigWigsK5ThreatCount
local W = BigWigsK5ThreatWatch
local P = BigWigsK5ThreatPull
local PAD = 10
local TITLE_H = 30
local ROW_H = 16
local ROW_GAP = 2
local WIDTH = 200
local MAX_ROWS = 10
local REFRESH = 0.25
local WARN_GAP = 5 -- seconds between two warnings

local roster = {}  -- [name] = unit
-- "mob" below is a mob key: "name#id", or the name alone from a client that does not know ids
local sync = {}    -- [player name] = {t = time, v = last number, mob = mob it is for, on = {[mob] = number}}
local shared = {}  -- [mob] = {t = time, from = sender, v = {[player name] = number}, est = {[player name] = true}}
local pin          -- 1.12.1 without SuperWoW: the mob you have targeted, told by a player who knows the ids
local ids = {}     -- [player name] = true: a Big Wigs player whose client knows mob ids
local late = {}    -- [player name] = true: loaded Big Wigs during this fight, so missed a part of it
local peers = {}   -- [player name] = time a Big Wigs threat message came from that player
local heard = {}   -- [player name] = time that player last sent a number
local hurt = {}    -- [mob] = true once that mob was seen below full health (to spot a reset)
local lastRoster = 0
-- KLHTM master target: set raid-wide by an officer ("target <mob>" / "cleartarget"), not per player.
-- While it is set, every KLH Threat Meter counts threat on that mob only (KTM_MasterTarget.lua targetismaster).
local klhMaster
local masterBoss = false -- the master target is a world boss (KTM_MasterTarget.lua:184-189 isworldboss)
local masterTime = -100 -- last time it was set or cleared (KTM lastmttime)
local masterAuthor -- who set or cleared it last (KTM lastmtauthor)
local pollAt = 0
local tank = {} -- your target and the player it attacked, a quarter second ago at most
local lastHolder
local lastMob -- the target the holder belongs to
local SYNC_AGE = 60 -- seconds a sent number stays valid (KTMClassic sends only changes)
local HEARD_AGE = 600 -- a player who sent a number this recently has a threat meter
local resetAt = -100 -- time of the last threat reset of the whole group
local FIGHT_AGE = 10 -- seconds a number from a player out of sight shows that the group still fights
local SHARE_AGE = 12 -- seconds a shared number of a silent player stays valid
local anchor, rows
local accum = 0
local lastWarn = 0
local lastAggro = -100 -- time of the last "Aggro on you!"
local warned = false
local demo = false
local active = false -- in combat

T.consoleOptions = {
	type = "group",
	name = "Threat meter",
	desc = "Threat of the group on your target and a warning before you pull aggro. Every player sends their own number, also to and from KLH Threat Meter users.",
	args = {
		enabled = {
			type = "toggle", order = 1.5,
			name = "Show the threat meter",
			desc = "Show the panel while you are in a party or raid. Right-click the panel for these options.",
			-- off while the panel is closed with its X, so one click brings it back at once (the saved option stays on)
			get = function() return T.db.profile.enabled and not T.panelHidden end,
			set = function(v) T.db.profile.enabled = v T.panelHidden = false T:Refresh() end,
		},
		panelHeader = {type = "header", order = 1, name = "Panel"},
		rows = {
			type = "range", order = 2,
			name = "Rows",
			desc = "How many players the list shows. You are always shown.",
			min = 3, max = MAX_ROWS, step = 1,
			get = function() return T.db.profile.rows end,
			set = function(v) T.db.profile.rows = v T:Refresh() end,
		},
		warn = {
			type = "toggle", order = 5,
			name = "Aggro warning",
			desc = "Warn you when your threat comes close to the threat of the player who has aggro. Elites and bosses only.",
			get = function() return T.db.profile.warn end,
			set = function(v) T.db.profile.warn = v end,
		},
		warnAt = {
			type = "range", order = 5.1,
			name = "Warn at (percent)",
			desc = "Warn when your threat reaches this percent of the threat that pulls aggro: 110% of the holder's threat in melee, 130% at range.",
			min = 50, max = 100, step = 5,
			get = function() return T.db.profile.warnAt end,
			set = function(v) T.db.profile.warnAt = v end,
			disabled = function() return not T.db.profile.warn end,
		},
		switchMsg = {
			type = "toggle", order = 6,
			name = "Aggro on you",
			desc = "Show \"Aggro on you!\" when a boss turns to you. Trash gets no such message.",
			get = function() return T.db.profile.switchMsg end,
			set = function(v) T.db.profile.switchMsg = v end,
		},
		otherMsg = {
			type = "toggle", order = 7,
			name = "Aggro on others",
			desc = "Also show a message when a boss turns to another player. Trash gets no such message.",
			get = function() return T.db.profile.otherMsg end,
			set = function(v) T.db.profile.otherMsg = v end,
		},
		countdown = {
			type = "toggle", order = 7.1,
			name = "Aggro countdown",
			desc = "Show \"Aggro in 4s\" when you will pull aggro within 5 seconds, at your and the holder's threat gain of the last 5 seconds. Elites and bosses only. Only for you, never sent to the raid.",
			get = function() return T.db.profile.countdown end,
			set = function(v) T.db.profile.countdown = v end,
		},
		tauntFail = {
			type = "toggle", order = 7.3,
			name = "Failed taunt",
			desc = "Show a message when your Taunt or Growl is resisted (or immune, evaded, missed, dodged, parried), and when a group member's taunt on your target fails. Only for you, never sent to the raid.",
			get = function() return T.db.profile.tauntFail end,
			set = function(v) T.db.profile.tauntFail = v end,
		},
		salvation = {
			type = "toggle", order = 7.4,
			name = "Salvation check",
			desc = "On a ready check, in an Alliance group with a paladin: lists in your chat who has Blessing of Salvation while in Defensive Stance, Bear Form or Righteous Fury, and who has no Salvation. Only for you, never sent to the raid.",
			get = function() return T.db.profile.salvation end,
			set = function(v) T.db.profile.salvation = v end,
		},
		pullHeader = {type = "header", order = 8, name = "Unnoticed pulls"},
		pullMsg = {
			type = "toggle", order = 8.1,
			name = "Unnoticed pull alert",
			desc = "Show \"Molten Giant is on Bob\" when an elite or boss in a raid zone fights a raid member and neither the raid leader nor an assistant has it targeted. Once per mob. Only the raid leader and assistants see it, never sent to the raid. Also works with the threat meter hidden.",
			get = function() return T.db.profile.pullMsg end,
			set = function(v) T.db.profile.pullMsg = v end,
		},
		warnHeader = {type = "header", order = 4.5, name = "Warnings"},
		log = {
			type = "toggle", order = 4.4,
			name = "Record threat log",
			desc = "Records every raid boss fight: who had aggro, who took it and when, every target switch, threat resets and big jumps, with the top 5 and your own threat. Whole raids are kept; when it is full, the oldest raid goes first. Saved on reload or logout.",
			get = function() return T.db.profile.log end,
			set = function(v)
				T.db.profile.log = v
				if v then T.db.profile.logdata = nil -- the once-a-second list of 3.0.8 and older
				elseif BigWigsK5ThreatLog then BigWigsK5ThreatLog:Off() end
			end,
		},
		allMobs = {
			type = "toggle", order = 3,
			name = "Show all mobs",
			desc = "One row per player and mob, for every mob the group fights, sorted by percent of that mob's top threat.",
			get = function() return T.db.profile.allMobs end,
			set = function(v) T.db.profile.allMobs = v T:Refresh() end,
		},
		mastertarget = {
			type = "execute", order = 4,
			name = "Set or clear the master target",
			desc = "Sets your target as the raid's master target, or clears it when you have no target. Raid leader or assistant only, as in KLH Threat Meter (/ktm mastertarget).",
			func = function() T:MasterCommand() end,
		},
		warnSound = {
			type = "toggle", order = 5.2,
			name = "Warning sound",
			desc = "Play an alarm sound with the warning.",
			get = function() return T.db.profile.warnSound end,
			set = function(v) T.db.profile.warnSound = v end,
			disabled = function() return not T.db.profile.warn end,
		},
	},
}

------------------------------
--      Roster / data       --
------------------------------

local function Wipe(t)
	for k in pairs(t) do t[k] = nil end
end

local function AddUnit(unit)
	local name = UnitName(unit)
	if name then roster[name] = unit end
end

local function BuildRoster()
	Wipe(roster)
	local n = Compat:GetRaidCount()
	local i
	if n > 0 then
		for i = 1, n do AddUnit("raid" .. i) end
	else
		AddUnit("player")
		for i = 1, Compat:GetPartyCount() do AddUnit("party" .. i) end
	end
end

local function InGroup()
	return Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0
end

local function Dead() return UnitIsDeadOrGhost("player") end

-- a mob the panel can show: exists, can be attacked, is alive and is not a player (Omen.lua:1399-1424).
-- Dead players attack nothing, so for them a mob that fights and is no friend counts too.
local function Living(unit)
	if not UnitExists(unit) or UnitIsDead(unit) or UnitIsPlayer(unit) then return false end
	if UnitCanAttack("player", unit) then return true end
	return Dead() and UnitAffectingCombat(unit) and not UnitIsFriend("player", unit) and true or false
end

local function Print(text)
	if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff75de52Big Wigs|r: " .. text) end
end

------------------------------
--      Numbers: values     --
------------------------------

-- The server's own number, as JimsProxy counts it. It knows no talents, so it is only used when this client missed
-- a part of the fight and nobody else can tell.
local function Engine(unit, mobUnit)
	if type(UnitDetailedThreatSituation) ~= "function" then return nil end
	local ok, tanking, status, scaled, raw, value = pcall(UnitDetailedThreatSituation, unit, mobUnit)
	-- threatValue is 100 x the number meters show (ThreatClassic2 divides it by 100 too)
	if ok and value and value > 0 then return math.floor(value / 100) end
	return nil
end

-- 1.12: the player's own KLH Threat Meter, when it is loaded and running (KTM_Core.lua:37 global klhtm,
-- isloaded/isenabled KTM_Core.lua:83-84). It sends your number itself, so Big Wigs does not.
local function OwnKtm()
	if not Compat.isVanilla or type(klhtm) ~= "table" then return nil end
	if klhtm.isloaded ~= true or klhtm.isenabled == false then return nil end
	if type(klhtm.table) ~= "table" or type(klhtm.table.getraidthreat) ~= "function" then return nil end
	return klhtm
end

-- A line about the master target. Your own KLH Threat Meter prints the same line itself, so Big Wigs does not.
local function Note(text)
	if not OwnKtm() then Print(text) end
end

-- KTMClassic sends with its own library. Two senders would fight over your number, so its sender is switched off
-- with the library's own switch (LibThreatClassic2.lua ToggleThreatPublish) while Big Wigs sends.
local libOff
local function QuietKtmClassic(off)
	if Compat.isVanilla or type(LibStub) ~= "table" or type(LibStub.GetLibrary) ~= "function" then return end
	local lib = LibStub:GetLibrary("LibThreatClassic2", true)
	if type(lib) ~= "table" or not lib.ktm_prefix or type(lib.ToggleThreatPublish) ~= "function" then return end
	if off and not lib.dontPublishThreat then
		lib:ToggleThreatPublish(false)
		libOff = true
	elseif not off and libOff then
		lib:ToggleThreatPublish(true)
		libOff = nil
	end
end

-- The raid's master target. Your own KTM knows it best (KTM_MasterTarget.lua:162 setrequest).
local function Master()
	local k = OwnKtm()
	if k and type(k.target) == "table" then return k.target.mastertarget end
	return klhMaster
end

-- The mob a unit shows. Without ids: for your target what a player with ids told, or the only living mob with that
-- name that anyone reported, or the name.
local function KeyOf(unit)
	local key = C.UnitKey(unit)
	if C.exact or not key then return key end
	if unit == "target" and pin and C.Name(pin) == key and C.Alive(pin) then return pin end
	local n, one = C.Count(key)
	if n == 1 then return one end
	return key
end

local function TargetKey() return KeyOf("target") end

-- You leave combat when you die. The panel goes on as long as the group fights: a living member near you is in combat,
-- or one out of sight (you released) sent a number in the last FIGHT_AGE seconds. In a fight numbers come every 4 s.
local function Fighting()
	if active then return true end
	if not Dead() then return false end
	local now = GetTime()
	local name, unit
	for name, unit in pairs(roster) do
		if not UnitIsDeadOrGhost(unit) then
			if UnitIsVisible(unit) then
				if UnitAffectingCombat(unit) then return true end
			else
				local e = sync[name]
				if e and now - e.t <= FIGHT_AGE and (e.v > 0 or next(e.on)) then return true end
			end
		end
	end
	lastMob = nil -- the fight is over
	return false
end

-- For a dead player without a mob as target: the mob most living group members fight, a world boss before all others.
-- The client does not know the target of a member who is out of sight; Big Wigs players send it with their number.
-- Nobody shows a mob: the last one on the panel. Returns unit (nil when no unit shows it) and mob.
local function GroupMob()
	local now = GetTime()
	local votes, units = {}, {}
	local name, unit, mob, n
	for name, unit in pairs(roster) do
		if not UnitIsDeadOrGhost(unit) then
			local u, e = unit .. "target", sync[name]
			mob = nil
			if Living(u) and UnitAffectingCombat(u) then
				mob = KeyOf(u)
				units[mob] = u
				n = UnitClassification(u) == "worldboss" and 100 or 1
			elseif e and e.mob and now - e.t <= FIGHT_AGE and (e.on[e.mob] or 0) > 0 then
				mob, n = e.mob, 1
				if C.Name(mob) == mob then
					local count, one = C.Count(mob)
					if count == 1 then mob = one end
				end
			end
			if mob then votes[mob] = (votes[mob] or 0) + n end
		end
	end
	local best, most = nil, 0
	for mob, n in pairs(votes) do
		if mob == lastMob then n = n + 0.5 end -- as many on both: stay
		if n > most or n == most and mob < best then best, most = mob, n end
	end
	if best then return units[best], best end
	return nil, lastMob
end

-- The mob the panel shows, one per refresh, and its unit (nil when nobody in the group targets it).
-- 1. The master target, as KTM shows only it (KTM_Combat.lua:121, 282, 428): your target, your target's target, or
--    any group member's target with its name (KTM_MasterTarget.lua:296-310). Nobody targets it: its key, no unit.
-- 2. Your target, 3. your target's target (the healer case): a living mob that can be attacked (ThreatClassic2
--    core.lua:718-746, Omen.lua:1399-1424).
-- 4. You are dead: the mob the group fights (GroupMob).
local function Shown()
	local master = Master()
	if master then
		if Living("target") and UnitName("target") == master then return "target", KeyOf("target") end
		if Living("targettarget") and UnitName("targettarget") == master then return "targettarget", KeyOf("targettarget") end
		local raid = Compat:GetRaidCount()
		local i, u
		for i = 1, raid > 0 and raid or Compat:GetPartyCount() do
			u = (raid > 0 and "raid" or "party") .. i .. "target"
			if Living(u) and UnitName(u) == master then return u, KeyOf(u) end
		end
		local n, one = C.Count(master)
		if n == 1 then return nil, one end
		return nil, master
	end
	if Living("target") then return "target", KeyOf("target") end
	if Living("targettarget") then return "targettarget", KeyOf("targettarget") end
	if Dead() then return GroupMob() end
	return nil, nil
end

-- your own KLH Threat Meter sends one total, but this client can tell the mobs apart and has fought more than one
local function Several()
	if not C.exact then return false end
	local n = 0
	C:Each(function(mob, v) if v > 0 then n = n + 1 end end)
	return n > 1
end
local several

-- Your own number right now, for the pull warning: your KTM when it runs (KTM_Net.lua:433-437), else the count.
local function Live(mob)
	local k = OwnKtm()
	local me = UnitName("player")
	local v
	if k and not several then
		local master = Master()
		if master and mob and master ~= C.Name(mob) then return nil end
		local st = type(k.my) == "table" and k.my.states and k.my.states.incombat
		if not st or st.value ~= true then return 0 end
		local ok, n = pcall(k.table.getraidthreat)
		if not ok or type(n) ~= "number" then return nil end
		v = n
	elseif C.exact then
		return math.floor(0.5 + C:Value(mob))
	else
		v = C:Value(C.Name(mob))
	end
	-- one number for more mobs: take the part that the group's list gives this mob
	local s, e = mob and shared[mob], sync[me]
	local all = e and (e.mob and e.on[C.Name(mob)] or e.v)
	if s and s.v[me] and all and all > 0 and GetTime() - s.t <= SHARE_AGE then v = v * s.v[me] / all end
	return math.floor(0.5 + v)
end

-- The number this player sent for this mob. Every client has the same one.
-- Second value: true when it may be for more mobs than this one ("name" when for all mobs with that name).
local function Synced(name, mob, now)
	local e = sync[name]
	if not e or not mob then return nil end
	if now - e.t > SYNC_AGE then return nil end
	local v, loose
	local bare = C.Name(mob)
	if e.on[mob] then
		v = e.on[mob]
		if mob == bare and not e.exact then loose = "name" end
	elseif e.exact then
		-- the player knows which mob each number is for and has none for this one
		if mob ~= bare then return nil end
		-- your client cannot tell which of the mobs with this name you look at: the highest
		local k, n
		for k, n in pairs(e.on) do
			if C.Name(k) == bare and n > (v or 0) then v = n end
		end
	elseif e.mob then
		v, loose = e.on[bare], "name"
	else
		-- KLH Threat Meter: one number for all mobs, or for the master target only
		local master = Master()
		if master and master ~= bare then return nil, master end
		v, loose = e.v, "all"
		if master then loose = "name" end
	end
	if v and v > 0 then return v, loose end
	return nil, loose
end

local function HasMeter(name, now)
	return heard[name] and now - heard[name] < HEARD_AGE
end

-- What the combat log says about a player whose own number is missing or is not only for this mob.
-- Returns nil when the player's own number (have) is as good as it gets, else the number and true for an estimate.
local function Counted(name, mob, now)
	-- you released and this player is out of sight: the combat log says nothing, so only the player's own number counts
	if Dead() and not UnitIsVisible(roster[name]) then return nil end
	local e = sync[name]
	if e and e.exact then return nil end
	local have, loose = Synced(name, mob, now)
	if have then
		local v, est
		if name == UnitName("player") and C.exact then v = C:Value(mob) -- your own KLH Threat Meter sends your total
		else v, est = W:Value(name, mob, have, loose == "name" and C.Name(mob) or nil) end
		if not v then return nil end
		v = math.floor(v + 0.5)
		if math.abs(v - have) <= math.max(50, have * 0.02) then return nil end
		return v, est
	end
	if e and loose ~= Master() then return nil end -- sent a zero: no threat
	if not e and HasMeter(name, now) then return nil end -- has a meter, its first number is on its way
	local v = W:Value(name, mob)
	if v and v > 0 then return math.floor(v + 0.5), true end
	return nil
end

local function HasPeers()
	local name
	for name in pairs(peers) do
		if roster[name] then return true end
	end
	return false
end

-- where threat messages go; nil: alone or in a battleground, nothing is sent
local function Channel()
	if BigWigs.InBattleground and BigWigs:InBattleground() then return nil end
	if Compat:GetRaidCount() > 0 then return "RAID" end
	if Compat:GetPartyCount() > 0 then return "PARTY" end
	return nil
end

-- Threat of one player on one mob, as the panel shows it. mobUnit: a unit that shows the mob ("target" when nil,
-- false when nobody targets it).
local function Known(name, mob, now, mobUnit)
	if mobUnit == nil then mobUnit = "target" end
	local e = sync[name]
	if not (e and e.exact) then
		local v, est
		if HasPeers() then
			-- one Big Wigs player per mob sends this list, so all panels agree
			local s = shared[mob]
			if s and now - s.t <= SHARE_AGE then v, est = s.v[name], s.est[name]
			elseif Dead() then v, est = Counted(name, mob, now) end -- you sent the list and nobody alive can
		else
			v, est = Counted(name, mob, now)
			if W.late and (est or not v) and not e and name ~= UnitName("player") then v, est = mobUnit and Engine(roster[name], mobUnit) or v, true end
		end
		if v then
			if v > 0 then return v, est and "est" or "sync" end
			return nil
		end
	end
	local v = Synced(name, mob, now)
	if v then return v, "sync" end
	if name == UnitName("player") and not Channel() then -- in a group the others do not have it yet, so you do not show it either
		v = Live(mob)
		if v and v > 0 then return v, "sync" end
	end
	return nil
end

-- Fills list[name] = threat and src[name] = "sync"/"engine"/"est" for every player, on the shown mob (Shown).
-- Returns the aggro holder (the target of the mob's unit) or nil.
local function Collect(list, src, unit, mob)
	local holder = unit and UnitExists(unit .. "target") and UnitName(unit .. "target") or nil
	-- A mob that heals back to full health has reset its threat table (evade / dummy reset): start again.
	local max = unit and UnitHealthMax(unit)
	if mob and max and max > 0 then
		if UnitHealth(unit) < max then
			hurt[mob] = true
		elseif hurt[mob] then
			hurt[mob] = nil
			W:Evaded(mob)
		end
	end
	local now = GetTime()
	-- "unit" stays the mob's unit: Known needs it for the server's number (Engine), not the player's unit
	local name, member
	for name, member in pairs(roster) do
		if not UnitIsDeadOrGhost(member) then
			local v, s = Known(name, mob, now, unit or false)
			if v then list[name] = v src[name] = s end
		end
	end
	return holder
end

-- "Show all mobs": one row per player and mob, for every mob with numbers (OmenClassic Overview.lua:121-208). The
-- value is the player's threat divided by the top threat on that mob, highest first. The mobs are the ones in the
-- group's lists and in the players' own numbers (sync[name].on, shared). Rows go with the mob (ForgetMob) and at the end of combat.
local function UnitsOfMobs()
	local units = {}
	local function add(u)
		if Living(u) then
			local k = KeyOf(u)
			if k and not units[k] then units[k] = u end
		end
	end
	add("target")
	add("targettarget")
	local raid = Compat:GetRaidCount()
	local i
	for i = 1, raid > 0 and raid or Compat:GetPartyCount() do add((raid > 0 and "raid" or "party") .. i .. "target") end
	return units
end

local function AllRows(now, shownMob)
	local mobs = {}
	local k, e, name, unit
	for k in pairs(shared) do mobs[k] = true end
	for name, e in pairs(sync) do
		for k in pairs(e.on) do mobs[k] = true end
	end
	if shownMob then mobs[shownMob] = true end
	-- a name alone: the one mob with an id that has it (as KeyOf does), or it goes when a mob with an id has it
	local bare, ided = {}, {}
	for k in pairs(mobs) do
		if C.Name(k) == k then bare[k] = true else ided[C.Name(k)] = true end
	end
	for k in pairs(bare) do
		local n, one = C.Count(k)
		if n == 1 then
			mobs[k] = nil
			mobs[one] = true
		elseif n > 1 and ided[k] then
			mobs[k] = nil
		end
	end
	local units = UnitsOfMobs()
	local out = {src = {}} -- src: the kind of every number in the rows, for the signal icon (Signal)
	for k in pairs(mobs) do
		local top, list = 0, {}
		for name, unit in pairs(roster) do
			if not UnitIsDeadOrGhost(unit) then
				local v, s = Known(name, k, now, units[k] or false)
				if v and v > 0 then
					list[name] = v
					table.insert(out.src, s)
					if v > top then top = v end
				end
			end
		end
		local icon = units[k] and GetRaidTargetIndex and GetRaidTargetIndex(units[k]) or nil
		for name, e in pairs(list) do
			table.insert(out, {name = name, mob = k, v = e, pct = math.floor(e / top * 100 + 0.5), icon = icon})
		end
	end
	-- equal percent: the bigger number, then by name and mob, so every client has the same order
	table.sort(out, function(a, b)
		if a.pct ~= b.pct then return a.pct > b.pct end
		if a.v ~= b.v then return a.v > b.v end
		if a.name ~= b.name then return a.name < b.name end
		return a.mob < b.mob
	end)
	return out
end

-- Bars of the signal icon in the title bar (SetSignal), from the two kinds of numbers Known returns (src of Collect, of every mob in AllRows):
-- 5 when every number on the panel is synced, 1 when every number is an estimate, 3 when both kinds show,
-- 0 without numbers. The icon stands where the words "synced" and "estimate" stood.
local function Signal(src)
	local k, v
	local a, c = false, false
	for k, v in pairs(src) do
		if v == "sync" then a = true else c = true end
	end
	if a and c then return 3 end
	if a then return 5 end
	if c then return 1 end
	return 0
end

------------------------------
--      Numbers: sync       --
------------------------------

-- Group chat traffic. KLHTM is the protocol of KLH Threat Meter, so its users see your number and you see theirs:
--   "t <number>"   your threat. At most every 2 s (1 s for warriors, bears and whoever has aggro), the same number
--                  again every 4 s in combat, 1 s while it grows by 20%, 0.5 s after a drop, nothing out of combat. KLH Threat Meter itself sends up to 2 per second.
-- K5Threat is for Big Wigs players only. A mob is "name#id"; a 1.12.1 client without SuperWoW sends the name alone:
--   "m <mob>"      the mob the next numbers are for, sent when it changes
--   "z"            no threat on anything: death, Vanish, a boss reset, out of combat
--   "o;<n>;<mob>;<n>;<mob>..."  your threat on other mobs you hit, at most every 4 s and only when it changed a lot
--   "s<0|1>;<name>=<n>,...;<mob>"  numbers of players who cannot say themselves what they have on this mob (no meter:
--                  "name~n"; one number for more mobs: "name=n"), from one sender per mob, at most every 2 s and only
--                  when they changed. 0 = first part of the list, 1 = the next part
--   "p;<name>=<mob>;..."  the target of players whose client does not know ids, only when mobs share that name
--   "x;<mob>"      this one of the mobs with the same name died, for the same players
--   "q" / "q#"     I just logged in or reloaded: send me your number. "#": my client knows mob ids
--   "h;<name>,<name>..."  answer: players who have a threat meter
--   "r;<name>;<n>;<mob>" / "M;<mob>"  answer: your own last number / the master target
-- On 1.14 the number is written "1234.0": JimsProxy replaces whole numbers with its own count, which knows no
-- fire, frost or arcane threat talents (KtmThreatBridge.cs), and KLH Threat Meter reads both forms (tonumber).

local sent = {v = 0, t = -100, mob = nil}
local askAt, force
local told = {} -- [mob] = number last sent for that mob
local othersAt = 0
local hello, helloAt -- names to tell a player who just logged in
local answers = {} -- [name] = {at = time to answer, v, mob}
local masterAt
local shareAt, shareSent = {}, {} -- [mob] = time / {[name] = number} of the list this client sent last
local pinned = {} -- [player name] = the mob last told for that player ("p")
local lastKeep = 0
local loadT = -100
local lateSelf
local asked = -100
local deaths = {} -- [mob] = time to forget it

local function Send(prefix, text)
	local ch = Channel()
	if not ch then return false end
	Compat:SendAddonMessage(prefix, text, ch)
	T:Receive(prefix, text, UnitName("player")) -- your own panel shows exactly what the others get
	return true
end

-- may this player give raid commands (KTM_Unit.lua:121 isplayerofficer)
local function Officer(name)
	local i
	if Compat:GetRaidCount() > 0 then
		for i = 1, Compat:GetRaidCount() do
			local n, rank = GetRaidRosterInfo(i)
			if n then
				local dash = string.find(n, "-", 1, true)
				if dash then n = string.sub(n, 1, dash - 1) end
				if n == name then return rank and rank > 0 end
			end
		end
		return false
	end
	local unit = roster[name]
	if not unit then return false end
	if Compat.isVanilla then return UnitIsPartyLeader(unit) and true or false end
	return UnitIsGroupLeader(unit) and true or false
end

-- may this player set or clear the master target: any raid member, the leader in a party, as KTM takes it
-- (KTM_Unit.lua:121-160 isplayerofficer: rank > -1 in a raid). Big Wigs itself sends it as an officer only.
local function MayTarget(name)
	if Compat:GetRaidCount() > 0 then return roster[name] ~= nil end
	return Officer(name)
end

local function Foe(unit)
	if not Living(unit) then return nil end
	return C.UnitKey(unit)
end

-- everything about this mob goes
local function ForgetMob(mob)
	C:Died(mob)
	W:Died(mob)
	hurt[mob], shared[mob], told[mob], shareAt[mob], shareSent[mob] = nil, nil, nil, nil, nil
	local name, e
	for name, e in pairs(sync) do e.on[mob] = nil end
	if lastMob == mob then lastMob = nil end
	-- a dead master target that is no world boss goes; a world boss goes with the "bossdeath" event (C.MasterDied)
	if klhMaster == C.Name(mob) and C.Count(klhMaster) == 0 and not masterBoss then klhMaster = nil end
end

-- The mob your number is for: the master target, your target, your target's target, the last one, the raid's.
local function MyMob()
	local master = Master()
	local mob = Foe("target") or Foe("targettarget")
	if master then
		if not C.exact then return master end
		if mob and C.Name(mob) == master then return mob end
		if sent.mob and C.Name(sent.mob) == master and C.Alive(sent.mob) then return sent.mob end
		local _, one = C.Count(master)
		return one or master
	end
	if mob and C:Value(mob) > 0 then return mob end
	if sent.mob and C:Value(sent.mob) > 0 then return sent.mob end
	local best, most = nil, 0
	C:Each(function(m, v) if v > most then best, most = m, v end end)
	if best then return best end
	if mob then return mob end
	local i, u
	local raid = Compat:GetRaidCount()
	for i = 1, raid > 0 and raid or Compat:GetPartyCount() do
		u = (raid > 0 and "raid" or "party") .. i .. "target"
		mob = Foe(u)
		if mob and UnitAffectingCombat(u) then return mob end
	end
	return nil
end

-- this player has no threat on anything
local function Gone(name)
	local e = sync[name]
	if e then
		e.v = 0
		Wipe(e.on)
	end
	W:Wipe(name)
	local k, s
	for k, s in pairs(shared) do s.v[name] = nil end
end

-- KLHTM raid commands: "target <mob>", "cleartarget" (master target) and "clear" (raid threat reset)
local function RaidCommand(msg, mob, sender, now)
	BuildRoster()
	if msg == "clear" then
		if not Officer(sender) then return end
		if BigWigsK5ThreatLog then BigWigsK5ThreatLog:Wiped() end
		Wipe(sync)
		Wipe(shared)
		W:WipeAll()
		C:Reset()
		return
	end
	if not MayTarget(sender) then return end
	if mob then
		-- The sender's own target wins over the name in the message, as in KTM (KTM_MasterTarget.lua:162-208
		-- setrequest): boss modules send short names ("Golemagg", "Sulfuron") that are not the mob's full name.
		local unit = roster[sender]
		local real = unit and UnitName(unit .. "target")
		if real == UNKNOWN then real = nil end
		local warn
		if not real then
			warn = "Could not confirm the master target " .. mob .. ", because " .. sender .. " has no target."
		elseif real ~= mob then
			warn = sender .. " sets the master target to " .. mob .. ", but their own target is " .. real .. ". Using their own target instead, check this!"
			mob = real
		end
		masterBoss = unit and UnitClassification(unit .. "target") == "worldboss" or false
		if mob ~= klhMaster then
			klhMaster = mob
			if warn then Note(warn) end
			Note("The master target has been set to " .. mob .. " by " .. sender .. ".")
		end
	else
		-- a clear within 2 s of a change is a sync error (KTM_MasterTarget.lua:133-136 clearrequest)
		if now < masterTime + 2 then return end
		if klhMaster then
			klhMaster = nil
			Note("The master target has been cleared by " .. sender .. ".")
		end
		masterBoss = false
	end
	masterAuthor, masterTime = sender, now
end

local function Receive(prefix, msg, sender)
	local now = GetTime()
	if prefix == "KLHTM" then
		local _, _, n, dec = string.find(msg, "^t (%-?%d+)(%.?%d*)$")
		if n then
			n = tonumber(n)
			local e = sync[sender]
			if not e then e = {t = now, v = 0, on = {}} sync[sender] = e end
			-- a 1.14 Big Wigs player writes "1234.0"; a whole number from that player is the proxy talking
			if dec ~= "" then e.dec = true elseif e.dec then return end
			heard[sender] = now
			e.t = now
			e.v = n
			if e.mob then
				e.on[e.mob] = n > 0 and n or nil -- Big Wigs says it when everything is gone ("z")
				if n > 0 and not e.exact then W:NameNumber(sender, e.mob, n) end
			elseif n <= 0 then
				Gone(sender)
			else
				local unit = roster[sender]
				W:Number(sender, n, unit and Foe(unit .. "target"), Master())
			end
			return
		end
		local _, _, id = string.find(msg, "^event (%S+)$")
		if id then
			C:Reported(id, sender)
			return
		end
		local _, _, mob = string.find(msg, "^target (.+)$")
		if mob or msg == "cleartarget" or msg == "clear" then RaidCommand(msg, mob, sender, now) end
		return
	end
	-- K5Threat
	peers[sender] = sender ~= UnitName("player") and now or nil
	heard[sender] = now
	local _, _, mob = string.find(msg, "^m (.+)$")
	if mob then
		local e = sync[sender]
		if not e then e = {t = now, v = 0, on = {}} sync[sender] = e end
		e.mob = mob
		e.exact = C.Name(mob) ~= mob
		ids[sender] = e.exact or nil
		C.Know(mob)
		return
	end
	local _, _, more, body, mob2 = string.find(msg, "^s([01]);([^;]*);(.+)$")
	if more then
		if C.Name(mob2) ~= mob2 then ids[sender] = true end
		if now - resetAt < 1 then return end -- written before the reset
		local s = shared[mob2]
		if more == "0" or not s or s.from ~= sender then
			s = {v = {}, est = {}, from = sender}
			shared[mob2] = s
		end
		s.t = now
		string.gsub(body, "([^=~,]+)([=~])(%d+)", function(n, kind, v)
			s.v[n] = tonumber(v)
			s.est[n] = kind == "~" or nil
		end)
		C.Know(mob2)
		return
	end
	if msg == "z" then
		Gone(sender)
		return
	end
	if string.find(msg, "^o;") then
		local e = sync[sender]
		if not e then e = {t = now, v = 0, on = {}} sync[sender] = e end
		string.gsub(msg, ";(%d+);([^;]+)", function(v, m)
			e.on[m] = tonumber(v)
			e.exact = C.Name(m) ~= m
			ids[sender] = e.exact or nil
			C.Know(m)
		end)
		e.t = now
		return
	end
	if string.find(msg, "^p;") then
		string.gsub(msg, ";([^;=]+)=([^;]+)", function(n, m)
			pinned[n] = m
			C.Know(m)
			if n == UnitName("player") then pin = m end
		end)
		return
	end
	local _, _, dead = string.find(msg, "^x;(.+)$")
	if dead then
		if not C.exact then ForgetMob(dead) end
		return
	end
	local _, _, names = string.find(msg, "^h;(.+)$")
	if names then
		string.gsub(names, "([^,]+)", function(n)
			if not heard[n] then heard[n] = now end
			if hello then hello[n] = nil end
		end)
		return
	end
	local me = UnitName("player")
	if msg == "q" or msg == "q#" then
		ids[sender] = msg == "q#" or nil
		if sender == me then return end
		hello = {}
		local n, t
		for n, t in pairs(heard) do
			if n ~= sender and roster[n] and now - t < HEARD_AGE then hello[n] = true end
		end
		helloAt = now + 0.5 + math.random() * 2.5
		local e = sync[sender]
		answers[sender] = {at = now + 0.5 + math.random() * 2.5, v = e and e.mob and e.on[e.mob], mob = e and e.mob}
		if e then e.mob = nil e.dec = nil e.exact = nil end
		pinned[sender] = nil
		late[sender] = roster[sender] and UnitAffectingCombat(roster[sender]) and true or nil
		if klhMaster then masterAt = now + 0.5 + math.random() * 2.5 end
		force = now + math.random() * 2
		return
	end
	local _, _, who, v, mob3 = string.find(msg, "^r;([^;]+);(%d+);(.+)$")
	if who then
		answers[who] = nil
		if who == me and lateSelf and sender ~= me then
			C:Adopt(mob3, tonumber(v))
			lateSelf = nil
		end
		return
	end
	local _, _, mt = string.find(msg, "^M;(.+)$")
	if mt then
		masterAt = nil
		if sender ~= me and not klhMaster and now - asked < 10 then klhMaster = mt end
	end
end

function T:Receive(prefix, msg, sender) return Receive(prefix, msg, sender) end

function T:OnAddon(prefix, msg, channel, sender)
	prefix = prefix or arg1
	if prefix ~= "KLHTM" and prefix ~= "K5Threat" then return end
	msg = msg or arg2
	sender = sender or arg4
	if type(msg) ~= "string" or type(sender) ~= "string" then return end
	local dash = string.find(sender, "-", 1, true)
	if dash then sender = string.sub(sender, 1, dash - 1) end
	-- Your own lines are already counted in Send; only your own KLH Threat Meter speaks without it. Lists ("s") are
	-- taken again as they come back: when two players send one for the same mob, every client must end with the same.
	if sender == UnitName("player") and not OwnKtm() and not (prefix == "K5Threat" and string.find(msg, "^s")) then return end
	Receive(prefix, msg, sender)
end

local function SendNumber(now)
	local fight = C:InCombat()
	local mob = fight and MyMob() or sent.mob
	local v = fight and mob and math.floor(C:Value(mob) + 0.5) or 0
	if C.wiped then
		-- Vanish, death, a boss reset: a zero clears your number on every mob
		if sent.v > 0 then v = 0 else C.wiped = nil end
	end
	local since = now - sent.t
	local gap
	if v == 0 and sent.v == 0 then
		-- a 1.14 client says "0" while it fights, so the proxy does not speak for it (KtmThreatOriginator.cs, 5 s)
		if not fight or Compat.isVanilla then return end
		gap = 4
	elseif v == sent.v and mob == sent.mob then
		gap = 4
	elseif v < sent.v * 0.9 then
		gap = 0.5
	else
		local _, cls = UnitClass("player")
		gap = (cls == "WARRIOR" or (mob and tank.mob == mob and tank.holder == UnitName("player"))) and 1 or 2
		if mob ~= sent.mob or v > sent.v * 1.2 then gap = 1 end
	end
	if force and now >= force then gap = 0.5 end
	if since < gap then return end
	if mob and (mob ~= sent.mob or force) then
		if not Send("K5Threat", "m " .. mob) then return end
	end
	if v == 0 and (C.wiped or not fight) and not Send("K5Threat", "z") then return end
	if not Send("KLHTM", "t " .. v .. (Compat.isVanilla and "" or ".0")) then return end
	if force and now >= force then force = nil end
	sent.v, sent.t, sent.mob = v, now, mob
	if v == 0 and (C.wiped or not fight) then
		C.wiped = nil
		Wipe(told)
	elseif mob then
		told[mob] = v
	end
end

-- Cleave, Multi-Shot, Blizzard, healing: your threat on mobs you do not target. All in one message.
local function SendOthers(now)
	if now < othersAt or not C:InCombat() or C.wiped or not HasPeers() then return end
	local ktm = OwnKtm()
	if ktm then
		-- your own KLH Threat Meter sends your total. With more than one mob Big Wigs players get the real numbers.
		several = several or Several()
		if not several then return end
	elseif not sent.mob then return end
	local t = ""
	C:Each(function(mob, v)
		v = math.floor(v + 0.5)
		local old = told[mob] or 0
		if (ktm or mob ~= sent.mob) and math.abs(v - old) > 200 and math.abs(v - old) > old * 0.1 then
			local p = ";" .. v .. ";" .. mob
			if string.len(t) + string.len(p) <= 220 then
				t = t .. p
				told[mob] = v
			end
		end
	end)
	if t ~= "" then
		othersAt = now + (ktm and 2 or 4)
		Send("K5Threat", "o" .. t)
	end
end

-- Which Big Wigs player speaks for this mob: 1 for the first in line, 2 for the one who takes over when the first is
-- silent, and so on. Players who know mob ids go first, players who loaded during the fight last. The line starts
-- at another player for every mob, so the messages are spread over the group.
local function Mod(a, n) return a - math.floor(a / n) * n end
local function Turn(mob)
	local line = {}
	local me = UnitName("player")
	local best, name, unit = 9
	for name, unit in pairs(roster) do
		local mine = name == me
		if (mine or peers[name]) and not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit) and UnitAffectingCombat(unit) then
			local exact
			if mine then exact = C.exact else exact = ids[name] end
			local rank = (exact and 0 or 2) + (late[name] and 1 or 0)
			if rank < best then
				best = rank
				line = {}
			end
			if rank == best then table.insert(line, name) end
		end
	end
	local n = table.getn(line)
	if n == 0 then return nil end
	table.sort(line)
	local i
	local start = 0
	if mob then
		for i = 1, string.len(mob) do start = start + string.byte(mob, i) end
	end
	for i = 1, n do
		if line[i] == me then return Mod(i - 1 - start, n) + 1 end
	end
	return nil
end

-- The list of players who cannot say themselves what they have on a mob: one Big Wigs player per mob sends it, for
-- every mob that a Big Wigs player has as target.
local watched = {}
local shareGap, scanAt = 0, 0
local function SendShared(now)
	if now < shareGap or now < scanAt or now - resetAt < 2 or not C:InCombat() or not HasPeers() then return end
	scanAt = now + 0.5
	local name, unit, mob, t
	local n = 0
	for mob in pairs(watched) do watched[mob] = nil end
	for name, unit in pairs(roster) do
		if name == UnitName("player") or peers[name] then
			mob = Foe(unit .. "target")
			if mob and not watched[mob] then
				watched[mob] = true
				n = n + 1
			end
		end
	end
	local gap = math.max(2, math.min(n, 5)) -- 1 second when a number on the panels is far off
	for mob in pairs(watched) do
		C.Know(mob)
		local s = shared[mob]
		local mine = s and s.from == UnitName("player")
		local turn = Turn(mob)
		if not s and not shareAt[mob] then shareAt[mob] = now - gap + 0.5 end -- a new mob: half a second to see who does what
		local late = now - (s and s.t or shareAt[mob]) - (mine and 0 or (s and 1 or 0) + (turn and turn - 1 or 0) * 4)
		if turn and late >= (s and 1 or gap) then
			local list = {}
			local changed, far = false, false
			local old = shareSent[mob]
			for name, unit in pairs(roster) do
				if not UnitIsDeadOrGhost(unit) then
					local v, est = Counted(name, mob, now)
					if v and est and not sync[name] and now - W:Since(name) <= 1 then v = nil end -- give a threat meter time to speak first
					if v then
						table.insert(list, {n = name, v = v, s = est and "~" or "="})
						local o = s and s.v[name]
						if not o or math.abs(o - v) > math.max(20, o * 0.03) then changed = true end
						o = o or Synced(name, mob, now) or 0
						if math.abs(o - v) > math.max(1000, math.max(o, v) * 0.25) then far = true end
					end
				end
			end
			if s and not changed then
				-- somebody who was on the list is off it
				local c, k = 0
				for k in pairs(s.v) do c = c + 1 end
				if c ~= table.getn(list) and (mine or table.getn(list) > 0) then changed = true end
			end
			if table.getn(list) == 0 and not (mine and next(s.v)) then changed = false end
			if not changed and table.getn(list) > 0 and now - s.t >= SHARE_AGE - 4 then changed = true end
			if changed and (far or late >= gap) then
				table.sort(list, function(a, b) if a.v == b.v then return a.n < b.n end return a.v > b.v end)
				local body, first = "", "0"
				local i
				for i = 1, table.getn(list) do
					local p = list[i].n .. list[i].s .. list[i].v
					if string.len(body) + string.len(p) > 180 then
						Send("K5Threat", "s" .. first .. ";" .. body .. ";" .. mob)
						body, first = "", "1"
					end
					body = body .. (body == "" and "" or ",") .. p
				end
				Send("K5Threat", "s" .. first .. ";" .. body .. ";" .. mob)
				shareGap = now + 0.5
				return -- one mob at a time
			end
		end
	end
end

-- Players on 1.12.1 without SuperWoW see only the name of their target. When more mobs have that name, one player who
-- knows the ids tells them which one it is.
local pinWait = {}
local function SendPins(now)
	if not C.exact or not HasPeers() then return end
	local t = ""
	local turn
	local name, unit
	for name, unit in pairs(roster) do
		if peers[name] and not ids[name] then
			local mob = Foe(unit .. "target")
			if mob and mob ~= C.Name(mob) then
				C.Know(mob)
				if pinned[name] ~= mob and C.Count(C.Name(mob)) > 1 then
					turn = turn or Turn()
					if not turn then return end -- not in combat yet
					if not pinWait[name] then pinWait[name] = now end
					if now >= pinWait[name] + (turn - 1) * 1.5 and string.len(t) + string.len(name) + string.len(mob) < 230 then
						t = t .. ";" .. name .. "=" .. mob
					end
				else
					pinWait[name] = nil
				end
			end
		end
	end
	if t ~= "" then Send("K5Threat", "p" .. t) end
end

-- any Big Wigs player in the group whose client does not know ids
local function HasPlain()
	local name
	for name in pairs(peers) do
		if roster[name] and not ids[name] then return true end
	end
	return false
end

local function Answer(now)
	local name, a
	for name, a in pairs(answers) do
		if now >= a.at then
			answers[name] = nil
			if a.v and a.v > 0 then Send("K5Threat", "r;" .. name .. ";" .. a.v .. ";" .. a.mob) return end
		end
	end
	if helloAt and now >= helloAt then
		helloAt = nil
		local t = ""
		for name in pairs(hello) do
			if string.len(t) + string.len(name) > 200 then Send("K5Threat", "h;" .. t) t = "" end
			t = t .. (t == "" and "" or ",") .. name
		end
		hello = nil
		if t ~= "" then Send("K5Threat", "h;" .. t) end
	end
	if masterAt and now >= masterAt then
		masterAt = nil
		if klhMaster then Send("K5Threat", "M;" .. klhMaster) end
	end
end

-- Half a second after a death: forget the mob. A client without ids only knows the name, so it waits until nobody
-- fights another mob with that name.
local function Forget(now)
	local mob, at
	for mob, at in pairs(deaths) do
		if now >= at then
			deaths[mob] = nil
			local alive = false
			if C.Name(mob) == mob then
				alive = Foe("target") == mob or C.Count(mob) > 1
				local name, unit
				for name, unit in pairs(roster) do
					if Foe(unit .. "target") == mob then alive = true end
				end
				if not alive then
					local _, one = C.Count(mob)
					if one then ForgetMob(one) end
				end
			elseif C.Count(C.Name(mob)) > 1 and HasPlain() and Turn() == 1 then
				Send("K5Threat", "x;" .. mob)
			end
			if not alive then ForgetMob(mob) end
		end
	end
end

-- For the threat log (Plugins\ThreatLog.lua): is it on, and every living player's number on this unit's mob.
-- list[name] = threat (0 without a number), est[name] = true for an estimate. Returns your own threat right now.
function T:Recording()
	return C.active and self.db.profile.log
end
function T:LogRead(list, est, unit)
	local mob, now = KeyOf(unit), GetTime()
	local name, member
	for name, member in pairs(roster) do
		if not UnitIsDeadOrGhost(member) then
			local v, s = Known(name, mob, now, unit)
			list[name] = v and math.floor(v) or 0
			if s == "est" then est[name] = true end
		end
	end
	return Live(mob) or 0
end

-- A player who left combat (end of the fight, death, Vanish) has no threat. Everyone can see that, so every panel
-- drops the number, also for players whose own meter never sends a zero.
local function Left(now)
	local name, e
	for name, e in pairs(sync) do
		local unit = roster[name]
		if unit and now - e.t > 3 and UnitIsVisible(unit) and not UnitAffectingCombat(unit) then
			e.v = 0
			Wipe(e.on)
		end
	end
	local unit
	for name, unit in pairs(roster) do
		if UnitIsDeadOrGhost(unit) then W:Wipe(name)
		elseif not UnitAffectingCombat(unit) and UnitIsVisible(unit) then
			W:Left(name)
			late[name] = nil
		end
	end
end

-- Runs four times per second, also while the panel is hidden or switched off.
function T:Tick()
	local now = GetTime()
	local started = C:Tick()
	if started == "late" then lateSelf = true elseif started then lateSelf = nil end
	if lateSelf and now - loadT > 10 then lateSelf = nil end
	if started then
		W.late = started ~= "new"
		late[UnitName("player")] = W.late or nil
	end
	if C:InCombat() and now - lastKeep >= 2 then
		lastKeep = now
		self.db.profile.keep = C:Export()
	elseif not C:InCombat() and self.db.profile.keep and now - loadT > 6 then
		self.db.profile.keep = nil
	end
	tank.mob = Foe("target")
	tank.holder = UnitName("targettarget")
	if next(deaths) then Forget(now) end
	if not InGroup() then
		askAt = now + 0.5
		return
	end
	if now - lastRoster >= 1 then lastRoster = now BuildRoster() Left(now) end
	if askAt and now >= askAt then
		askAt = nil
		asked = now
		Send("K5Threat", C.exact and "q#" or "q")
	end
	-- whoever changed the master target last sends the clear again every 10 s while none is set, as long as they
	-- are an officer (KTM_MasterTarget.lua:52-85; KTM sends no repeat of a set master target)
	if now >= pollAt then
		pollAt = now + 10
		if not klhMaster and masterAuthor == UnitName("player") and not OwnKtm() and Officer(masterAuthor) then
			Send("KLHTM", "cleartarget")
		end
	end
	if not askAt then
		if not OwnKtm() then
			if not libOff then QuietKtmClassic(true) end
			SendNumber(now)
		elseif C.wiped or not C:InCombat() then
			C.wiped, several = nil, nil -- your KLH Threat Meter sends the zero
			Wipe(told)
		end
		SendOthers(now)
		SendPins(now)
		SendShared(now)
	end
	Answer(now)
end

-- Threat reset (Kel'Thuzad Chains, phase 2): every player's count starts again.
function T:Reset()
	if BigWigsK5ThreatLog then BigWigsK5ThreatLog:Wiped() end
	Wipe(hurt)
	Wipe(sync)
	Wipe(shared)
	W:WipeAll()
	C:Reset()
	warned = false
end

-- Raid leader or officer without KLH Threat Meter: tell its users to reset too.
function T:ClearRaid()
	BuildRoster()
	if Officer(UnitName("player")) then Send("KLHTM", "clear") end
end

-- The same for the master target; nil takes it off.
function T:SetMaster(name)
	BuildRoster()
	if not Officer(UnitName("player")) then return end
	if name then Send("KLHTM", "target " .. name)
	elseif klhMaster then Send("KLHTM", "cleartarget") end
end

-- /ktm mastertarget and the button in the panel title: your target becomes the master target, no target clears it
-- (KTM_Console.lua:507-516, GUI/KTM_TitleGui.lua:284-286). toggle: a click on the master target clears it.
function T:MasterCommand(toggle)
	local name = UnitExists("target") and UnitName("target") or nil
	if toggle and name and name == Master() then name = nil end
	local k = OwnKtm()
	if k and type(k.net) == "table" and type(k.net.sendmastertarget) == "function" then
		if name then k.net.sendmastertarget() else k.net.clearmastertarget() end
		return
	end
	BuildRoster()
	if not InGroup() then return end
	if not Officer(UnitName("player")) then
		Print("You need to be the raid leader or an assistant to do that!")
		return
	end
	self:SetMaster(name)
end

-- true without a master target too, as in KTM (KTM_MasterTarget.lua targetismaster)
function T:IsMaster(name)
	return klhMaster == nil or klhMaster == C.Name(name)
end

function T:OnDeath(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local _, _, mob = string.find(text, "^(.+) dies%.$")
	if not mob then _, _, mob = string.find(text, "^You have slain (.+)!$") end
	if not mob then _, _, mob = string.find(text, "^(.+) is slain by .+!$") end
	if mob and not roster[mob] then
		deaths[C.Key(mob)] = GetTime() + 0.5
		P:Died(C.Key(mob))
		-- the world boss master target died: tell the raid (KTM_Bosses.lua:221-228, 5 s cooldown in C:Event)
		if masterBoss and mob == Master() then C:Event("bossdeath") end
	end
end

------------------------------
--         The panel        --
------------------------------

local function ClassColor(unit)
	local _, file = UnitClass(unit)
	local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
	if c then return c.r, c.g, c.b end
	return 0.6, 0.6, 0.6
end

------------------------------
--     Skins: K5 and KTM    --
------------------------------
-- The KTM skin follows the raid view of KLH Threat Meter (F:\WOW111200 KLHThreatMeter 17.35, Code\GUI): a black
-- tooltip backdrop (KTM_Frame.xml:282-296, KTM_Gui.lua:227-228), a title bar 15 high inset 5 (KTM_Frame.xml:300-313,
-- KTM_Gui.lua:78), the trade skill border as a line under it (KTM_Frame.xml:586-598), headers 14 high and rows 12
-- high in GameFontNormal white with an outline, columns Name 90, Threat 45, %Max 40 (KTM_RaidGui.lua:39-60,
-- 104-124), class colored bars with the target frame texture, your own bar red (KTM_RaidGui.lua:446-448, 491-492).
-- KTM's own button images are not used (no license in the addon); the K5 buttons stay. Only the look changes.
local KTM_W = 187      -- 175 of columns plus 12 (KTM_Gui.lua:500)
local KTM_X = 6        -- 5 inset plus 1 gap (KTM_Frame.xml:302-305, 576-578)
local KTM_ROWW = 175   -- 90 + 45 + 40
local KTM_HEAD = 21    -- top of the headers: 5 + title 15 + 1
local KTM_HEAD_H = 14
local KTM_TOP = 35     -- top of the first row: headers + 14
local KTM_ROW = 12
local KTM_BACKDROP = {bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16, insets = {left = 4, right = 4, top = 4, bottom = 4}}

local function Ktm() return T.db.profile.skin == "KTM" end

-- KTM border: black, or the warning color while the pre-pull warning recolors the accent (SetAccent in SetupFrames)
local function KtmBorder(f)
	if not f.kback then return end
	if not Ktm() then
		f:SetBackdropBorderColor(0, 0, 0, 0)
		return
	end
	local c = BigWigsK5Config.COLOR.accent
	if not f.accR or (f.accR == c[1] and f.accG == c[2] and f.accB == c[3]) then
		f:SetBackdropBorderColor(0, 0, 0, 1)
	else
		f:SetBackdropBorderColor(f.accR, f.accG, f.accB, 1)
	end
end

-- KTM bar of a row: frac of the row width, class color, your own bar red
local function KtmBar(r, cr, cg, cb, mine, frac)
	if frac > 1 then frac = 1 end
	r.kbar:SetWidth(math.max(1, KTM_ROWW * frac))
	if mine then r.kbar:SetVertexColor(1, 0, 0, 1) else r.kbar:SetVertexColor(cr, cg, cb, 1) end
end

local function SetFontOf(fs, font, outline)
	if font and font[1] then fs:SetFont(font[1], font[2], outline and "OUTLINE" or font[3]) end
end

-- Panel height for this many rows, and which column headers the KTM skin shows
local function Layout(shown, all)
	local f = anchor
	if shown < 1 then shown = 1 end
	if Ktm() then
		f:SetHeight(KTM_TOP + KTM_ROW * shown + 8) -- = 43 + 12 per row (KTM_RaidGui.lua:463-476)
		f.khead[1]:Show() f.khead[3]:Show()
		if all then f.khead[2]:Hide() f.khead[4]:Show() else f.khead[2]:Show() f.khead[4]:Hide() end
	else
		f:SetHeight(TITLE_H + shown * (ROW_H + ROW_GAP) + 6)
	end
end

local SIGNAL_W = 18 -- the signal icon: five bars 2 wide and 2 apart

-- Title bar, right side: the X, then the MT button while it shows, then the signal icon. Returns the room the
-- buttons take; the icon takes SIGNAL_W more (Title).
local function TitleRight(f)
	local right = 27
	if f.mt:IsShown() then right = 27 + (T.mtW or 24) + 5 end
	f.signal:ClearAllPoints()
	f.signal:SetPoint("TOPRIGHT", f, "TOPRIGHT", -right, T.signalY or -10)
	return right
end

-- Signal icon: n of its five bars lit (Signal: 5, 3, 1 or 0), the others dim. nil hides the icon.
-- T.signal keeps the number shown (read by the test harness).
local function SetSignal(n)
	local S = BigWigsK5Config
	local sig = anchor.signal
	T.signal = n
	if not n then
		sig:Hide()
		return
	end
	local lit, dim = S.COLOR.text, S.COLOR.muted
	local i
	for i = 1, 5 do
		if i <= n then
			S.Solid(sig.bar[i], lit[1], lit[2], lit[3], 1)
		else
			S.Solid(sig.bar[i], dim[1], dim[2], dim[3], 0.35)
		end
	end
	sig:Show()
end

-- Puts every part of the panel in the place and look of the current skin. K5 values are the ones SetupFrames uses.
function T:ApplySkin()
	local f = anchor
	if not f then return end
	local S = BigWigsK5Config
	local k = Ktm()
	local i
	for i = 1, table.getn(f.k5parts) do
		if k then f.k5parts[i]:Hide() else f.k5parts[i]:Show() end
	end
	if k then
		if not f.kback then
			f:SetBackdrop(KTM_BACKDROP)
			f.kback = true
		end
		f:SetBackdropColor(0, 0, 0, 1)
		f.kline:Show()
	else
		if f.kback then f:SetBackdropColor(0, 0, 0, 0) end
		f.kline:Hide()
		for i = 1, 4 do f.khead[i]:Hide() end
	end
	KtmBorder(f)
	for i = 1, 4 do SetFontOf(f.khead[i], f.titleFont, true) end
	f:SetWidth(k and KTM_W or WIDTH)
	-- title bar: mob name left, signal icon and buttons right
	f.title:ClearAllPoints()
	f.close:ClearAllPoints()
	f.mt:ClearAllPoints()
	if k then
		f.title:SetPoint("TOPLEFT", f, "TOPLEFT", KTM_X + 1, -5)
		f.title:SetHeight(15)
		f.title:SetTextColor(1, 1, 1)
		SetFontOf(f.title, f.titleFont, true)
		-- same widths as K5 (the MT button is as wide as its label, Title), 15 high to fit the title bar
		f.close:SetWidth(18) f.close:SetHeight(15)
		f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		f.mt:SetHeight(15)
		f.mt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -27, -5)
		T.signalY = -7
	else
		f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -9)
		f.title:SetHeight(14)
		f.title:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
		SetFontOf(f.title, f.titleFont, false)
		f.close:SetWidth(18) f.close:SetHeight(18)
		f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -6)
		f.mt:SetHeight(18)
		f.mt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -27, -6)
		T.signalY = -10
	end
	TitleRight(f)
	-- rows
	for i = 1, MAX_ROWS do
		local r = rows[i]
		r:ClearAllPoints()
		r.name:ClearAllPoints()
		r.pct:ClearAllPoints()
		r.who:ClearAllPoints()
		if k then
			r:SetWidth(KTM_ROWW)
			r:SetHeight(KTM_ROW)
			r:SetPoint("TOPLEFT", f, "TOPLEFT", KTM_X, -(KTM_TOP + (i - 1) * KTM_ROW))
			r.bg:Hide()
			r.fill:Hide()
			r.kbar:Show()
			-- the name column is 90 wide and its text may run 10 into the next one (KTM_Frame.xml:42-55), then it is cut
			r.name:SetPoint("LEFT", r, "LEFT", 1, 0)
			r.name:SetPoint("RIGHT", r, "LEFT", 100, 0)
			r.pct:SetPoint("RIGHT", r, "RIGHT", 0, 0)
			r.who:SetPoint("LEFT", r, "LEFT", 1, 0)
		else
			r:SetWidth(WIDTH - 2 * PAD)
			r:SetHeight(ROW_H)
			r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TITLE_H + (i - 1) * (ROW_H + ROW_GAP)))
			r.bg:Show()
			r.fill:Show()
			r.kbar:Hide()
			r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
			r.pct:SetPoint("RIGHT", r, "RIGHT", -4, 0)
			r.who:SetPoint("LEFT", r, "LEFT", 4, 0)
		end
		r.who:SetHeight(k and KTM_ROW or ROW_H)
		r.mob:SetHeight(k and KTM_ROW or ROW_H)
		SetFontOf(r.name, k and f.titleFont or f.rowFont, k)
		SetFontOf(r.val, k and f.titleFont or f.rowFont, k)
		SetFontOf(r.pct, k and f.titleFont or f.rowFont, k)
		SetFontOf(r.who, k and f.titleFont or f.rowFont, k)
		SetFontOf(r.mob, k and f.titleFont or f.rowFont, k)
	end
	-- the switch: the chosen skin lit in the accent color
	for i = 1, 2 do
		local b = f.skinbtn[i]
		local on = (b.skin == "KTM") == k
		if on then
			S.Solid(b.bg, S.COLOR.accent[1] * 0.55, S.COLOR.accent[2] * 0.55, S.COLOR.accent[3] * 0.55, 1)
			b.text:SetTextColor(1, 1, 1)
		else
			S.Solid(b.bg, S.COLOR.control[1], S.COLOR.control[2], S.COLOR.control[3], 1)
			b.text:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
		end
	end
end

function T:SetSkin(skin)
	self.db.profile.skin = skin == "KTM" and "KTM" or "K5"
	self:ApplySkin()
	self:Refresh()
end

function T:SetupFrames()
	if anchor then return end
	local S = BigWigsK5Config
	-- The KTM skin draws a backdrop on the panel. 1.12.1 frames have SetBackdrop themselves; on 1.14.2 a frame
	-- needs the BackdropTemplate (sharedxml\backdrop.xml:5, BackdropTemplateMixin backdrop.lua:127), which does
	-- nothing until SetBackdrop is called. BackdropTemplateMixin is nil on 1.12.1, so no template is passed there.
	local f = CreateFrame("Frame", "BigWigsThreatAnchor", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:Hide()
	f:SetWidth(WIDTH)
	f:SetHeight(TITLE_H + 3 * (ROW_H + ROW_GAP) + 8)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(frame) frame = frame or this frame:StartMoving() end)
	f:SetScript("OnDragStop", function(frame)
		frame = frame or this
		frame:StopMovingOrSizing()
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		T:SavePosition()
	end)
	-- A right-click on the panel opens the options. A frame that takes the mouse gets OnMouseUp with the button in
	-- arg1 on 1.12.1 (FrameXML\Minimap.xml:109 MiniMapTrackingFrame, 161-165) and as the second argument on 1.14.2
	-- (interface_vanilla\framexml\minimap.xml:143, 195-199).
	f:SetScript("OnMouseUp", function(a1, a2)
		local button = a2 or arg1
		if button == "RightButton" then T:OpenOptions() end
	end)
	-- the title is the shown mob's name; a fixed size cuts a long name, as the 1.12.1 target frame does
	-- (FrameXML/TargetFrame.xml:152-155 TargetName)
	f.title = S.Panel(f, "Threat")
	-- the K5 panel textures (background, border, accent line): every region on the panel so far but the title
	f.k5parts = {}
	local regions = {f:GetRegions()}
	local n
	for n = 1, table.getn(regions) do
		if regions[n] ~= f.title then table.insert(f.k5parts, regions[n]) end
	end
	f.title:SetHeight(14)
	f.title:SetJustifyH("LEFT")
	-- The pre-pull warning recolors the accent line (Refresh); the KTM skin has no accent line and shows the
	-- warning color on its border instead, black otherwise like the KTM window (KTM_Gui.lua:227-228).
	local k5accent = f.SetAccent
	f.SetAccent = function(self, r, g, b)
		k5accent(self, r, g, b)
		self.accR, self.accG, self.accB = r, g, b
		KtmBorder(self)
	end
	f:SetAccent(S.COLOR.accent[1], S.COLOR.accent[2], S.COLOR.accent[3])
	-- the X hides the panel until the next fight or until "Show the threat meter" is switched on again; only that
	-- option turns it off for good. S:Refresh: an open options window shows the switch as it is now.
	f.close = S.CloseButton(f, function() T.panelHidden = true T:Refresh() S:Refresh() end)
	-- master target, shown to the raid leader and assistants only (Title): lit while the shown mob is the raid's
	-- master target; a click sets your target as the master target, no target or the master target clears it.
	-- The label is centred on its own, so Title can make the button as wide as the label.
	local mt = S.FlatButton(f, 24, 18, "Set MT")
	mt.text:ClearAllPoints()
	mt.text:SetPoint("CENTER", mt, "CENTER", 0, 0)
	mt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -27, -6)
	mt:SetScript("OnClick", function() T:MasterCommand(true) end)
	mt.tipTitle = "Master target"
	mt.tipText = "Lit: this is the raid's master target. Click: your target becomes the master target. With no target, or on the master target, a click clears it. Same as /bmt. Raid leader and assistants only."
	f.mt = mt
	-- signal icon after the mob name (SetSignal): five bars, 2 to 10 high, on a frame of their own so that one call
	-- shows or hides them; TitleRight places it left of the buttons
	local sig = CreateFrame("Frame", nil, f)
	sig:SetWidth(SIGNAL_W)
	sig:SetHeight(10)
	sig:SetPoint("TOPRIGHT", f, "TOPRIGHT", -56, -10)
	sig.bar = {}
	local b
	for b = 1, 5 do
		local t = S.Tex(sig, "OVERLAY", S.COLOR.muted, 0.35)
		t:SetWidth(2)
		t:SetHeight(2 * b)
		t:SetPoint("BOTTOMLEFT", sig, "BOTTOMLEFT", 4 * (b - 1), 0)
		sig.bar[b] = t
	end
	f.signal = sig
	f.scalebadge = S.ScaleWheel(f,
		function() return T.db.profile.scale or 1 end,
		function(v) T.db.profile.scale = v T:ApplyScale() end, 28, true,
		function() return T:CurrentOpacity() end,
		function(v) T.db.profile.opacity = v T:ApplyOpacity() end)
	f.grip = S.DragGrip(f)
	f.grip:SetParent(f.scalebadge)
	f.grip:SetPoint("RIGHT", f.scalebadge, "LEFT", -6, 0)
	-- The refresh runs on its own frame: Refresh hides the panel, and a hidden frame gets no OnUpdate,
	-- so a driver on the panel itself could never show it again.
	local d = CreateFrame("Frame", nil, UIParent)
	d:SetScript("OnUpdate", function(a1, a2)
		-- your bar while close to pulling aggro (T:Drama): alpha 1 down to 0.55 and back, twice a second
		if T.flash then
			local t = GetTime() * 2
			local a = 0.55 + 0.45 * math.abs(1 - 2 * (t - math.floor(t)))
			T.flash.fill:SetAlpha(a)
			T.flash.kbar:SetAlpha(a)
		end
		accum = accum + (a2 or arg1 or 0)
		if accum >= REFRESH then
			accum = 0
			T:Tick()
			P:Tick(GetTime()) -- not in T:Tick: that is at the Lua 5.0 limit of 32 upvalues
			T:Refresh()
		end
	end)

	rows = {}
	local i
	for i = 1, MAX_ROWS do
		local r = CreateFrame("Frame", nil, f)
		r:SetWidth(WIDTH - 2 * PAD)
		r:SetHeight(ROW_H)
		r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(TITLE_H + (i - 1) * (ROW_H + ROW_GAP)))
		r.lvl = r:GetFrameLevel() or 1 -- a grown bar (Grow) lifts its row above the others
		r.bg = S.Tex(r, "BACKGROUND", S.COLOR.control, 0.7)
		r.bg:SetAllPoints(r)
		r.fill = S.Tex(r, "ARTWORK", S.COLOR.accent, 0.85)
		r.fill:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
		r.fill:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.fill:SetWidth(1)
		-- KTM skin bar: the target frame status bar texture, 1 pixel below the row top (KTM_Frame.xml:211-221)
		r.kbar = S.Tex(r, "ARTWORK")
		r.kbar:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
		r.kbar:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -1)
		r.kbar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.kbar:SetWidth(1)
		r.kbar:Hide()
		r.name = S.Text(r, GameFontHighlightSmall)
		r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
		r.pct = S.Text(r, GameFontHighlightSmall)
		r.pct:SetPoint("RIGHT", r, "RIGHT", -4, 0)
		r.pct:SetJustifyH("RIGHT")
		r.val = S.Text(r, GameFontHighlightSmall)
		r.val:SetPoint("RIGHT", r, "RIGHT", -40, 0)
		r.val:SetJustifyH("RIGHT")
		-- "Show all mobs": player, raid icon, mob, percent (OmenClassic Overview.lua:115-120 labelsWithIcons)
		r.who = S.Text(r, GameFontHighlightSmall)
		r.who:SetPoint("LEFT", r, "LEFT", 4, 0)
		r.who:SetWidth(66)
		r.who:SetHeight(ROW_H)
		r.who:SetJustifyH("LEFT")
		r.icon = S.Tex(r, "OVERLAY")
		r.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
		r.icon:SetWidth(12)
		r.icon:SetHeight(12)
		r.icon:SetPoint("LEFT", r, "LEFT", 72, 0)
		r.mob = S.Text(r, GameFontHighlightSmall)
		r.mob:SetPoint("LEFT", r, "LEFT", 86, 0)
		r.mob:SetWidth(56)
		r.mob:SetHeight(ROW_H)
		r.mob:SetJustifyH("LEFT")
		r:Hide()
		rows[i] = r
	end
	f.rows = rows
	-- fonts: the K5 rows and title as created, the KTM rows and headers GameFontNormal (the panel title's font) with
	-- an outline (KTM_Frame.xml:16-36, KTM_Gui.lua:398-404 KLHTM_AddOutline)
	f.rowFont = {rows[1].name:GetFont()}
	f.titleFont = {f.title:GetFont()}
	-- KTM skin parts on the panel: the dividing line under the title bar and the column headers
	f.kline = S.Tex(f, "ARTWORK")
	f.kline:SetTexture("Interface\\TradeSkillFrame\\UI-TradeSkill-SkillBorder")
	f.kline:SetTexCoord(0.1, 1.0, 0, 0.25)
	f.kline:SetPoint("TOPLEFT", f, "TOPLEFT", KTM_X - 2, -(KTM_HEAD - 4))
	f.kline:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -(KTM_X + 3), -(KTM_HEAD + 3))
	f.kline:Hide()
	f.khead = {}
	local h
	for h = 1, 4 do
		local fs = S.Text(f, GameFontNormal)
		fs:SetHeight(KTM_HEAD_H)
		fs:SetTextColor(1, 1, 1)
		fs:Hide()
		f.khead[h] = fs
	end
	-- Name, Threat, %Max (KTM_enUS.lua:221-223) over the name, number and percent; Mob over the mob of "Show all mobs"
	f.khead[1]:SetText("Name")
	f.khead[1]:SetPoint("TOPLEFT", f, "TOPLEFT", KTM_X, -KTM_HEAD)
	f.khead[2]:SetText("Threat")
	f.khead[2]:SetJustifyH("RIGHT")
	f.khead[2]:SetPoint("TOPRIGHT", f, "TOPLEFT", KTM_X + KTM_ROWW - 40, -KTM_HEAD)
	f.khead[3]:SetText("%Max")
	f.khead[3]:SetJustifyH("RIGHT")
	f.khead[3]:SetPoint("TOPRIGHT", f, "TOPLEFT", KTM_X + KTM_ROWW, -KTM_HEAD)
	f.khead[4]:SetText("Mob")
	f.khead[4]:SetPoint("TOPLEFT", f, "TOPLEFT", KTM_X + 86, -KTM_HEAD)
	-- Skin switch, config mode only: two small buttons under the panel's bottom right corner. They sit on the scale
	-- badge, which is its own frame on UIParent that is shown with the panel in config mode and follows its scale
	-- (Gui\ConfigWindow.lua C.ScaleWheel badge.Sync), so the switch does not fade with the panel opacity.
	f.skinbtn = {}
	local labels = {"K5", "KTM"}
	for h = 1, 2 do
		local b = S.FlatButton(f.scalebadge, h == 1 and 30 or 40, 16, labels[h])
		b.skin = labels[h]
		b.tipTitle = "Threat meter skin"
		b.tipText = "K5: the flat Big Wigs K5 panel. KTM: the look of the KLH Threat Meter window. Only the look changes; numbers, order, warnings, scale and opacity stay the same."
		b:SetScript("OnClick", function(a1) local self = a1 or this T:SetSkin(self.skin) end)
		f.skinbtn[h] = b
	end
	f.skinbtn[2]:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -3)
	f.skinbtn[1]:SetPoint("RIGHT", f.skinbtn[2], "LEFT", -2, 0)
	anchor = f
	self:ApplySkin()
	self:ScaleFrames(self:CurrentScale())
	self:ApplyOpacity()
	local x, y = self.db.profile.posx, self.db.profile.posy
	if x and y then
		local s = f:GetEffectiveScale()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 400)
	end
end

function T:CurrentScale()
	return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale()
end

-- Panel opacity (Ctrl + mouse wheel over the panel in config mode, Gui\ConfigWindow.lua C.ScaleWheel). It is
-- the alpha of the panel frame; the scale badge and the drag grip are not inside the panel and stay readable.
function T:CurrentOpacity()
	local v = self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

function T:ApplyOpacity()
	if anchor then anchor:SetAlpha(self:CurrentOpacity()) end
end

function T:ScaleFrames(scale)
	if anchor then anchor:SetScale(scale) end
end

function T:ApplyScale()
	if not anchor then return end
	local scale = self:CurrentScale()
	BigWigsK5Config.SetScaleKeepTopLeft(anchor, scale)
	self:ScaleFrames(scale)
	if self.db.profile.posx and self.db.profile.posy then self:SavePosition() end
end

function T:SavePosition()
	if not anchor then return end
	local s = anchor:GetEffectiveScale()
	self.db.profile.posx = anchor:GetLeft() * s
	self.db.profile.posy = anchor:GetTop() * s
end

-- name, threat, class color. "You" are Magefire, close to pulling aggro (92% of 130% of Tankadin's), so config mode
-- shows the red, flashing, grown bar of T:Drama.
local DEMO = {
	{"Tankadin", 1000, 0.96, 0.55, 0.73},
	{"Magefire", 1200, 0.41, 0.8, 0.94},
	{"Stabsworth", 760, 1, 0.96, 0.41},
	{"Lockjaw", 540, 0.58, 0.51, 0.79},
	{"Shotgun", 430, 0.67, 0.83, 0.45},
	{"Healbot", 190, 1, 1, 1},
}

-- "Show all mobs" in config mode
local DEMO_ALL = {
	{"Tankadin", "Ragnaros", 100, 8}, {"Stabsworth", "Son of Flame", 100, 1}, {"Magefire", "Ragnaros", 91, 8},
	{"Lockjaw", "Son of Flame", 72, 1}, {"Shotgun", "Ragnaros", 43, 8}, {"Healbot", "Son of Flame", 19, 1},
}

local function NumText(v)
	if v >= 10000 then return math.floor(v / 1000 + 0.5) .. "k" end
	if v >= 1000 then return (math.floor(v / 100 + 0.5) / 10) .. "k" end
	return tostring(math.floor(v + 0.5))
end

-- Each bar is the player's share of the threat that pulls aggro: 110% of the holder's threat for a player whose last
-- attack was melee, 130% for a cast, shot or heal (ThreatCount.lua C.Melee, read from every player's own lines). So a
-- full bar means pulling aggro and the holder's bar is always full; no bar passes the holder's without aggro.
-- A holder's number that is too low (someone has more than 1.5 times it) is not used: the top number counts as the
-- holder's, as in the pull warning (Refresh). Without a holder's number: share of the top number, as before.
-- multOf(name): 1.1 or 1.3, only for the config mode demo. bars: lit bars of the signal icon (Signal).
local function Paint(list, holder, bars, me, multOf)
	local S = BigWigsK5Config
	local sorted = {}
	local name, v
	local top = 0
	for name, v in pairs(list) do
		table.insert(sorted, {name = name, v = v})
		if v > top then top = v end
	end
	local base = holder and list[holder]
	if base and base > 0 and base * 1.5 < top then base = top end
	local k, e
	for k, e in ipairs(sorted) do
		local s
		if not base or base <= 0 then
			s = top > 0 and e.v / top or 0
		elseif e.name == holder then
			s = 1
		else
			local m
			if multOf then m = multOf(e.name) else m = C.Melee(e.name) and 1.1 or 1.3 end
			s = e.v / (base * m)
		end
		if s > 1 then s = 1 end
		e.s = s
	end
	-- the bigger share first, the holder first among equal shares, then the bigger number, then by name, so every
	-- client has the same order
	table.sort(sorted, function(a, b)
		if a.s ~= b.s then return a.s > b.s end
		if (a.name == holder) ~= (b.name == holder) then return a.name == holder end
		if a.v ~= b.v then return a.v > b.v end
		return a.name < b.name
	end)
	local n = table.getn(sorted)
	local want = T.db.profile.rows
	if want > MAX_ROWS then want = MAX_ROWS end
	T.myRow = nil
	local shown = n < want and n or want
	local i
	for i = 1, MAX_ROWS do
		local r = rows[i]
		local e = sorted[i]
		-- keep yourself on the list even when outside the top rows
		if i == shown and shown < n then
			local j
			for j = shown, n do
				if sorted[j].name == me then e = sorted[j] break end
			end
		end
		r.who:Hide() r.mob:Hide() r.icon:Hide()
		r.name:Show() r.val:Show()
		if i <= shown and e then
			local unit = roster[e.name]
			local cr, cg, cb = 0.6, 0.6, 0.6
			if unit then cr, cg, cb = ClassColor(unit) end
			if e.demoColor then cr, cg, cb = e.demoColor[1], e.demoColor[2], e.demoColor[3] end
			S.Solid(r.fill, cr, cg, cb, e.name == me and 0.95 or 0.7)
			r.fill:SetWidth(math.max(1, (WIDTH - 2 * PAD) * e.s))
			KtmBar(r, cr, cg, cb, e.name == me, e.s)
			r.name:SetText(e.name .. (e.name == holder and "  *" or ""))
			r.pct:SetText(math.floor(e.s * 100 + 0.5) .. "%")
			r.val:SetText(NumText(e.v))
			r:Show()
			if e.name == me and e.name ~= holder then T.myRow = r end
		else
			r:Hide()
		end
	end
	Layout(shown, false)
	SetSignal(bars or 0)
end

-- Close to pulling aggro (the pull warning of Refresh): your bar turns red, flashes a little and grows 2 pixels above
-- and below its row. The flash runs on the refresh driver (SetupFrames). on = false puts every bar back.
local function Grow(r, on)
	if (r.grown or false) == on then return end
	r.grown = on
	local g = on and 2 or 0
	r.fill:ClearAllPoints()
	r.fill:SetPoint("TOPLEFT", r, "TOPLEFT", 0, g)
	r.fill:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, -g)
	r.kbar:ClearAllPoints()
	r.kbar:SetPoint("TOPLEFT", r, "TOPLEFT", 0, on and 1 or -1)
	r.kbar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, on and -1 or 0)
	r:SetFrameLevel(on and r.lvl + 2 or r.lvl)
	if not on then
		r.fill:SetAlpha(1)
		r.kbar:SetAlpha(1)
	end
end

function T:Drama(on)
	local mine = on and T.myRow and T.myRow:IsShown() and T.myRow or nil
	local i
	for i = 1, MAX_ROWS do
		if rows[i] ~= mine then Grow(rows[i], false) end
	end
	T.flash = mine
	if not mine then return end
	Grow(mine, true)
	-- K5 skin: red; the KTM skin already draws your bar red (KtmBar)
	BigWigsK5Config.Solid(mine.fill, 1, 0.1, 0.1, 0.95)
end

-- raid icon i (1-8) of the 4 x 4 icon texture, as SetRaidTargetIconTexture cuts it (1.12.1 TargetFrame.lua:475-484)
local function IconCoord(t, i)
	i = i - 1
	local l, top = (i - math.floor(i / 4) * 4) * 0.25, math.floor(i / 4) * 0.25
	t:SetTexCoord(l, l + 0.25, top, top + 0.25)
end

-- "Show all mobs": rows from AllRows, the bar is the percent of that mob's top threat. bars: as for Paint.
local function PaintAll(list, bars, me)
	local S = BigWigsK5Config
	local n = table.getn(list)
	local want = T.db.profile.rows
	if want > MAX_ROWS then want = MAX_ROWS end
	local shown = n < want and n or want
	local i
	for i = 1, MAX_ROWS do
		local r = rows[i]
		local e = list[i]
		r.name:Hide() r.val:Hide()
		if i <= shown and e then
			local unit = roster[e.name]
			local cr, cg, cb = 0.6, 0.6, 0.6
			if unit then cr, cg, cb = ClassColor(unit) end
			if e.demoColor then cr, cg, cb = e.demoColor[1], e.demoColor[2], e.demoColor[3] end
			S.Solid(r.fill, cr, cg, cb, e.name == me and 0.95 or 0.7)
			local frac = e.pct / 100
			if frac > 1 then frac = 1 end
			r.fill:SetWidth(math.max(1, (WIDTH - 2 * PAD) * frac))
			KtmBar(r, cr, cg, cb, e.name == me, frac)
			r.who:SetText(e.name)
			r.who:Show()
			r.mob:SetText(C.Name(e.mob))
			r.mob:Show()
			if e.icon and e.icon >= 1 and e.icon <= 8 then
				IconCoord(r.icon, e.icon)
				r.icon:Show()
			else
				r.icon:Hide()
			end
			r.pct:SetText(e.pct .. "%")
			r:Show()
		else
			r.who:Hide() r.mob:Hide() r.icon:Hide()
			r:Hide()
		end
	end
	Layout(shown, true)
	SetSignal(bars or 0)
	anchor.allRows = list -- what the rows show, with numbers (read by the test harness)
end

-- title: the shown mob, cut before the signal icon; the MT button lights while it is the master target.
-- The MT button shows only to the raid leader and assistants (Officer: raid rank above 0, the leader in a party),
-- the players whose master target KTM and Big Wigs take; config mode (demoLook) shows it as it looks for them.
local function Title(text, isMaster, demoLook)
	local S = BigWigsK5Config
	local mt = anchor.mt
	if demoLook or Officer(UnitName("player")) then
		local bw = math.ceil((mt.text:GetStringWidth() or 0) + 12)
		T.mtW = bw > 24 and bw or 24
		mt:SetWidth(T.mtW)
		mt:Show()
	else
		mt:Hide()
	end
	local right = TitleRight(anchor)
	anchor.title:SetText(text)
	local w = (Ktm() and KTM_W - KTM_X - 1 or WIDTH - 10) - right - SIGNAL_W - 6
	anchor.title:SetWidth(w > 40 and w or 40)
	mt.lit = isMaster and true or false
	local c = isMaster and S.COLOR.accent or S.COLOR.control
	local k = isMaster and 0.55 or 1
	S.Solid(mt.bg, c[1] * k, c[2] * k, c[3] * k, 1)
	if isMaster then mt.text:SetTextColor(1, 1, 1) else mt.text:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3]) end
end

-- Config mode: a panel whose option is off shows "Threat meter off" in red over faded rows and without the signal
-- icon, so it is clear that it will not show. Rows and title color go back when the option is on or config mode ends.
local function OffLook(off)
	local S = BigWigsK5Config
	local a = off and 0.35 or 1
	local k
	for k = 1, MAX_ROWS do rows[k]:SetAlpha(a) end
	if off then
		anchor.title:SetText("Threat meter off")
		anchor.title:SetTextColor(1, 0.3, 0.3)
		SetSignal(nil)
	elseif Ktm() then
		anchor.title:SetTextColor(1, 1, 1)
	else
		anchor.title:SetTextColor(S.COLOR.text[1], S.COLOR.text[2], S.COLOR.text[3])
	end
end

function T:ShowDemo()
	local list, holder = {}, "Tankadin"
	local k
	local me = "Magefire"
	if self.db.profile.allMobs then
		self:Drama(false)
		for k = 1, table.getn(DEMO_ALL) do
			local d, j = DEMO_ALL[k]
			local c = DEMO[1]
			for j = 1, table.getn(DEMO) do if DEMO[j][1] == d[1] then c = DEMO[j] end end
			table.insert(list, {name = d[1], mob = d[2], pct = d[3], icon = d[4], demoColor = {c[3], c[4], c[5]}})
		end
		PaintAll(list, 3, me) -- the demo icon: three bars, so lit and dim bars both show
		Title("All mobs", true, true)
		OffLook(not self.db.profile.enabled)
		return
	end
	for k = 1, table.getn(DEMO) do list[DEMO[k][1]] = DEMO[k][2] end
	-- Paint reads class colors from the roster; the demo colors them below. Melee: the tank and Stabsworth.
	local function mult(name) if name == "Stabsworth" then return 1.1 end return 1.3 end
	Paint(list, holder, 3, me, mult)
	Title("Ragnaros", true, true)
	for k = 1, MAX_ROWS do
		local r = rows[k]
		if DEMO[k] and r:IsShown() then
			BigWigsK5Config.Solid(r.fill, DEMO[k][3], DEMO[k][4], DEMO[k][5], 0.7)
			r.kbar:SetVertexColor(DEMO[k][3], DEMO[k][4], DEMO[k][5], 1)
			if DEMO[k][1] == me then r.kbar:SetVertexColor(1, 0, 0, 1) end
		end
	end
	self:Drama(self.db.profile.warn and list[me] / (list[holder] * mult(me)) * 100 >= self.db.profile.warnAt)
	OffLook(not self.db.profile.enabled)
end

------------------------------
--         Refresh          --
------------------------------

-- Aggro countdown: the seconds until you pull aggro, from the gains of the last CD_SPAN seconds:
-- (holder's threat x 1.1 or 1.3 - yours) / (your gain - holder's gain x 1.1 or 1.3). A ring of samples, one per refresh, of your number
-- and the holder's, for one mob and holder; a new mob or holder starts it over.
local CD_N = 21 -- samples: 5 seconds at one per REFRESH
local CD_AHEAD = 5 -- seconds: warn when you will pull within this time
local CD_MIN = 3 -- seconds of samples needed before an estimate
local CD_GAP = 10 -- seconds between two countdown messages
local CD_REARM = 5 -- the estimate must go this far above CD_AHEAD before the same mob and holder warn again
local cdT, cdMe, cdHe = {}, {}, {}
local cdI, cdC = 0, 0 -- newest sample, samples kept
local cdMob, cdHolder
local cdWarned = false
local cdHits = 0 -- refreshes in a row with the estimate within CD_AHEAD
local cdLast = -100 -- time of the last countdown message
local cdEta -- the last estimate
local cdHeAt = 0 -- time the holder's number last changed
local CD_STALE = 2 -- seconds: a holder's number that did not move for this long is old news (sync), no estimate

local function CountdownReset()
	cdMob, cdHolder, cdI, cdC, cdWarned, cdHits, cdEta = nil, nil, 0, 0, false, 0, nil
end

-- seconds until you pull (nil when you do not gain on the line), and true when this is a new sample
local function Countdown(mobKey, holder, mine, his, mult, now)
	if mobKey ~= cdMob or holder ~= cdHolder then
		CountdownReset()
		cdMob, cdHolder = mobKey, holder
	end
	if cdC > 0 and now - cdT[cdI] < REFRESH * 0.8 then return cdEta, false end -- Refresh also runs outside the tick
	-- threat only falls by a threat drop (Knock Away, Fade, Feint, a wipe): a step, not a trend, so start over
	if cdC > 0 and (mine < cdMe[cdI] or his < cdHe[cdI]) then cdI, cdC = 0, 0 end
	if cdC == 0 or his ~= cdHe[cdI] then cdHeAt = now end
	cdI = Mod(cdI, CD_N) + 1
	if cdC < CD_N then cdC = cdC + 1 end
	cdT[cdI], cdMe[cdI], cdHe[cdI] = now, mine, his
	local old = cdC < CD_N and 1 or Mod(cdI, CD_N) + 1
	local span = now - cdT[old]
	cdEta = nil
	if span >= CD_MIN and now - cdHeAt <= CD_STALE then
		local closing = (mine - cdMe[old]) / span - (his - cdHe[old]) / span * mult
		local gap = his * mult - mine
		if gap > 0 and closing > 0 then cdEta = gap / closing end
	end
	return cdEta, true
end

-- Failed taunt: Taunt and Growl, the two spells ThreatCount.lua counts as taunts, by the kind of miss of the combat
-- log (1.14.2) or the text template it is printed with (1.12.1 and the translated 1.14.2 text: the same templates).
local TAUNTS = {["Taunt"] = true, ["Growl"] = true}
local FAILED = {RESIST = "was resisted", IMMUNE = "failed (immune)", EVADE = "was evaded", MISS = "missed",
	DODGE = "was dodged", PARRY = "was parried", BLOCK = "was blocked", DEFLECT = "was deflected", REFLECT = "was reflected"}
local TEMPLATE = {RESIST = "SPELLRESIST", IMMUNE = "SPELLIMMUNE", EVADE = "SPELLEVADED", MISS = "SPELLMISS",
	DODGE = "SPELLDODGED", PARRY = "SPELLPARRIED", BLOCK = "SPELLBLOCKED", DEFLECT = "SPELLDEFLECTED", REFLECT = "SPELLREFLECT"}
local tauntParsers -- ["CHAT_MSG_..."] = patterns, from C.Parsers
local tauntAt = {} -- [player] = time of the last failed taunt message for that player
local TauntHandler = {}

local function TauntFailed(who, spell, mob, kind)
	if not T.db.profile.tauntFail or not TAUNTS[spell] or not FAILED[kind] or not who then return end
	local me = UnitName("player")
	if who ~= me then
		-- another group member (players only, no pets), on the mob you have targeted
		if not roster[who] or not mob or mob ~= C.UnitKey("target") then return end
	end
	local now = GetTime()
	if now - (tauntAt[who] or -10) < 1 then return end
	tauntAt[who] = now
	if who == me then
		T:Message("Your " .. spell .. " " .. FAILED[kind] .. "!", "Urgent", true)
	else
		T:Message(who .. "'s " .. spell .. " " .. FAILED[kind], "Attention", true)
	end
end

local function TauntSetup()
	local own, other = {}, {}
	local kind, t
	for kind, t in pairs(TEMPLATE) do
		table.insert(own, "s" .. kind)
		table.insert(own, t .. "SELFOTHER")
		table.insert(other, "o" .. kind)
		table.insert(other, t .. "OTHEROTHER")
	end
	-- 1.14.2 hands the other players' misses over as combat log fields (TauntWatch), so only your own text there
	if Compat.isVanilla then
		tauntParsers = C.Parsers({SPELL_SELF_DAMAGE = own, SPELL_PARTY_DAMAGE = other, SPELL_FRIENDLYPLAYER_DAMAGE = other}, true)
	else
		tauntParsers = C.Parsers({SPELL_SELF_DAMAGE = own}, true)
	end
end
local function TauntKind(kind)
	TauntHandler["s" .. kind] = function(spell, mob) TauntFailed(UnitName("player"), C.En(spell), C.Key(mob), kind) end
	TauntHandler["o" .. kind] = function(who, spell, mob) TauntFailed(who, C.En(spell), C.Key(mob), kind) end
end
do
	local kind
	for kind in pairs(TEMPLATE) do TauntKind(kind) end
end

-- 1.14.2: the combat log fields of the other players go to ThreatWatch.lua unchanged; a missed taunt is seen on the way
local function TauntWatch(sub, sGUID, src, dGUID, dst, p1, p2, p3, p4, p5, p6, p7, p10)
	if sub == "SPELL_MISSED" and T.db.profile.tauntFail then
		local id = C.Id(dGUID)
		TauntFailed(src, C.En(p2), id and dst .. "#" .. id or dst, p4)
	end
	P.Log(sub, sGUID, src, dst)
	W.Log(sub, sGUID, src, dGUID, dst, p1, p2, p3, p4, p5, p6, p7, p10)
end

-- Salvation check on a ready check, Alliance groups with a paladin. Tank: Defensive Stance, Bear Form, Dire Bear Form
-- or Righteous Fury on at that moment. 1.14.2: by spell id (UnitBuff 10th value). 1.12.1: UnitBuff gives the icon
-- only, and the Defensive Stance icon is also the one of Scroll of Protection ("Armor", Spell.dbc 8091), so a buff
-- with one of these icons is read by its tooltip name. Ids and icons: 1.12.1 Spell.dbc and SpellIcon.dbc.
local SALV_ID = {[1038] = true, [1912] = true, [25895] = true, [25939] = true}
local TANK_ID = {[71] = true, [1612] = true, [7164] = true, [5487] = true, [9634] = true, [25780] = true, [20450] = true}
local SALV_NAME = {["Blessing of Salvation"] = true, ["Greater Blessing of Salvation"] = true}
local TANK_NAME = {["Defensive Stance"] = true, ["Bear Form"] = true, ["Dire Bear Form"] = true, ["Righteous Fury"] = true}
local ICONS = {"spell_holy_sealofsalvation", "spell_holy_greaterblessingofsalvation", "ability_warrior_defensivestance",
	"ability_racial_bearform", "spell_holy_sealoffury"}
local SALV_MAX = 10 -- names listed per line
local salvTip

local function TipName(unit, i)
	if not salvTip then
		salvTip = CreateFrame("GameTooltip", "BigWigsK5SalvTip", nil, "GameTooltipTemplate")
	end
	salvTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	salvTip:ClearLines()
	salvTip:SetUnitBuff(unit, i)
	local left = getglobal("BigWigsK5SalvTipTextLeft1")
	local text = left and left:GetText()
	salvTip:Hide()
	return text and C.En(text)
end

-- read: false when no buff of this unit can be read (out of range or offline)
local function Buffs(unit)
	local salv, tank, read = false, false, false
	local i
	for i = 1, 40 do
		if Compat.isVanilla then
			local tex = UnitBuff(unit, i)
			if not tex then break end
			read = true
			local low = string.lower(tex)
			local k
			for k = 1, table.getn(ICONS) do
				if string.sub(low, -string.len(ICONS[k])) == ICONS[k] then
					local name = TipName(unit, i)
					if SALV_NAME[name] then salv = true elseif TANK_NAME[name] then tank = true end
				end
			end
		else
			local name, _, _, _, _, _, _, _, _, id = UnitBuff(unit, i)
			if not name then break end
			read = true
			if SALV_ID[id] then salv = true elseif TANK_ID[id] then tank = true end
		end
	end
	return salv, tank, read
end

local function NameList(t)
	table.sort(t)
	local n = table.getn(t)
	local s = table.concat(t, ", ", 1, math.min(n, SALV_MAX))
	if n > SALV_MAX then s = s .. " (+" .. (n - SALV_MAX) .. " more)" end
	return s
end

function T:READY_CHECK()
	if not self.db.profile.salvation or not InGroup() or UnitFactionGroup("player") ~= "Alliance" then return end
	BuildRoster()
	local paladin = false
	local name, unit
	for name, unit in pairs(roster) do
		local _, cls = UnitClass(unit)
		if cls == "PALADIN" then paladin = true end
	end
	if not paladin then return end
	local onTank, none, unread, checked = {}, {}, 0, 0
	for name, unit in pairs(roster) do
		local salv, tank, read = Buffs(unit)
		if not read then
			unread = unread + 1
		else
			checked = checked + 1
			if salv and tank then table.insert(onTank, name)
			elseif not salv and not tank then table.insert(none, name) end
		end
	end
	local tail = unread > 0 and " Not checked (no buffs seen): " .. unread .. "." or ""
	if not onTank[1] and not none[1] then
		Print("Salvation check: all " .. checked .. " fine." .. tail)
		return
	end
	if onTank[1] then Print("Salvation on a tank: " .. NameList(onTank) .. ".") end
	if none[1] then Print("No Salvation: " .. NameList(none) .. "." .. tail)
	elseif unread > 0 then Print("Salvation check:" .. tail) end
end

-- In a party or raid the panel stays on screen the whole time, also between fights and before a fight has numbers.
-- Not in a battleground, and not while the module is switched off (C.active: set by OnEnable, cleared by OnDisable):
-- there it shows as before, only while you fight a mob that has numbers.
function T:Stays()
	return C.active and Channel() ~= nil
end

-- The panel without numbers: no rows, no bar of the signal icon lit, the normal accent color.
-- Title: the mob. mobKey is the shown mob of a fight without numbers. Without it (no fight, or a fight without a
-- mob) it is the mob Shown would pick, by name only, so nothing is counted or looked up: the master target, your
-- target, your target's target. "Threat" without a mob, "All mobs" for "Show all mobs", as with numbers.
function T:Idle(mobKey)
	local master = Master()
	local name = C.Name(mobKey) or master
	if not name then
		if Living("target") then name = UnitName("target")
		elseif Living("targettarget") then name = UnitName("targettarget") end
	end
	anchor:Show()
	self:Drama(false)
	local c = BigWigsK5Config.COLOR.accent
	anchor:SetAccent(c[1], c[2], c[3])
	if self.db.profile.allMobs then
		PaintAll({}, 0)
		Title("All mobs", master ~= nil)
	else
		Paint({}, nil, 0)
		Title(name or "Threat", master ~= nil and name == master)
	end
end

-- Right-click on the panel: the options window, on the Threat page (Gui\ConfigWindow.lua C:Open, C:ShowPluginPage)
function T:OpenOptions()
	BigWigsK5Config:Open()
	BigWigsK5Config:ShowPluginPage("threat")
end

function T:Refresh()
	if not anchor then self:SetupFrames() end
	if demo then
		anchor:Show()
		self:ShowDemo()
		return
	end
	-- on: the option is on, the X was not clicked and you are in a group. Numbers and alerts come as before, only
	-- while you fight, or while the group fights when you are dead (Fighting). Where the panel had nothing to show it now stays, without rows (T:Stays, T:Idle).
	local on = self.db.profile.enabled and not self.panelHidden and InGroup()
	local unit, mobKey
	if on and Fighting() then unit, mobKey = Shown() end
	if not mobKey then
		warned = false
		if cdMob then CountdownReset() end
		if on and self:Stays() then self:Idle() else anchor:Hide() end
		return
	end
	BuildRoster()
	local list, src = {}, {}
	local holder = Collect(list, src, unit, mobKey)
	local me = UnitName("player")
	local now = GetTime()
	local all = self.db.profile.allMobs and AllRows(now, mobKey)
	if not next(list) and not (all and all[1]) then
		if self:Stays() then self:Idle(mobKey) else anchor:Hide() end
		return
	end
	anchor:Show()
	local master = Master()
	if all then
		PaintAll(all, Signal(all.src), me)
		Title("All mobs", master ~= nil)
	else
		Paint(list, holder, Signal(src), me)
		Title(C.Name(mobKey), master ~= nil and C.Name(mobKey) == master)
	end
	-- mob changed target. Switching to another mob is no change: only take its holder.
	-- A mob with no target for a moment (casting) keeps the last holder, so a switch through it still shows.
	-- Alerts are for you alone, never sent to the raid (noRaidSay): "Aggro on you!" when a boss turns to you, at most
	-- one per WARN_GAP; another player's aggro only with otherMsg on. Trash (whelps, hatchers) changes target all the
	-- time and gets no switch alert: a boss is a "worldboss" mob (creature rank 3, as KTM_MasterTarget.lua isworldboss).
	if mobKey ~= lastMob then
		lastMob = mobKey
		lastHolder = holder
		warned = false
	elseif holder and holder ~= lastHolder then
		if lastHolder and UnitClassification(unit) == "worldboss" then
			if holder == me then
				if self.db.profile.switchMsg and now - lastAggro >= WARN_GAP then
					lastAggro = now
					self:Message("Aggro on you!", "Urgent", true)
				end
			elseif self.db.profile.otherMsg then
				self:Message("Aggro on " .. holder, "Attention", true)
			end
		end
		lastHolder = holder
		warned = false
	end
	-- pre-pull warning: you pull aggro at 110% of the holder's threat in melee, 130% at range. Melee or ranged is
	-- your own last attack: a melee swing or melee ability, or a cast, shot or heal (ThreatCount.lua C.Melee). A holder's number
	-- that is too low (the holder keeps aggro while someone has more than 1.5 times it) is not used: then the top
	-- number counts as the holder's, as KLH Threat Meter does (KTM_RaidGui.lua Max_Aggro_Ratio, KLHTM_GetRaidData).
	-- While the holder keeps aggro your percent is at most 100.
	local mine = Live(mobKey) or 0 -- your number right now, not the one sent last
	local line, mult = 0, 1
	if holder and holder ~= me and list[holder] then
		mult = C.Melee() and 1.1 or 1.3
		local base, top = list[holder], mine
		local name, v
		for name, v in pairs(list) do if v > top then top = v end end
		if base * 1.5 < top then base = top end
		-- the holder still has aggro, so your threat is not over the pull point yet: never more than 100%
		if mine > base * mult then base = mine / mult end
		line = base * mult
	end
	local pct = line > 0 and mine / line * 100 or 0
	local close = self.db.profile.warn and line > 0 and mine > 0 and pct >= self.db.profile.warnAt
	self:Drama(close and not all)
	if close then
		anchor:SetAccent(1, 0.2, 0.2)
		-- one warning per mob and holder until you drop 10 below, and never two within WARN_GAP. Elites and bosses
		-- only: non-elite trash such as whelps gets the red panel edge but no message.
		local cls = UnitClassification(unit)
		if not warned and now - lastWarn >= WARN_GAP and (cls == "elite" or cls == "rareelite" or cls == "worldboss") then
			warned = true
			lastWarn = now
			self:Message("High threat: " .. math.floor(pct + 0.5) .. "%", "Urgent", true,
				self.db.profile.warnSound and "Alarm" or nil)
		end
	else
		local c = BigWigsK5Config.COLOR.accent
		anchor:SetAccent(c[1], c[2], c[3])
		if warned and pct < self.db.profile.warnAt - 10 then warned = false end
	end
	-- aggro countdown: never while you have aggro, elites and bosses only. The estimate must stay within CD_AHEAD
	-- for two refreshes in a row (one big hit is no trend); then one message per mob and holder, again only after
	-- the estimate went CD_REARM seconds above CD_AHEAD, and never two within CD_GAP.
	if self.db.profile.countdown and line > 0 and list[holder] > 0 then
		local eta, fresh = Countdown(mobKey, holder, mine, list[holder], mult, now)
		local at = CD_AHEAD
		if fresh then
			if eta and eta <= at then cdHits = cdHits + 1 else cdHits = 0 end
		end
		if cdWarned and (not eta or eta > at + CD_REARM) then cdWarned = false end
		local cls = UnitClassification(unit)
		if cdHits >= 2 and not cdWarned and now - cdLast >= CD_GAP and (cls == "elite" or cls == "rareelite" or cls == "worldboss") then
			cdWarned = true
			cdLast = now
			self:Message("Aggro in " .. math.max(1, math.ceil(eta)) .. "s", "Urgent", true)
		end
	elseif cdMob then
		CountdownReset()
	end
end

------------------------------
--          Events          --
------------------------------

local route = {} -- [event] = true: combat text that counts

-- All combat text: first what the others do, then your own threat.
local function Line(ev, text)
	if ev == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
		T:OnDeath(text)
	elseif route[ev] then
		W:Text(ev, text)
		P:Text(ev, text)
		C:Text(ev, text)
	end
	if tauntParsers and tauntParsers[ev] and T.db.profile.tauntFail then C.Parse(tauntParsers[ev], TauntHandler, text) end
end

function T:OnText(msg)
	if C.superwow then return end -- the same line comes with GUIDs (OnRaw)
	local tr = BigWigsK5CombatTranslator
	if tr then C.event = C.Id(tr.dGUID) or C.Id(tr.sGUID) end
	Line(event, msg or arg1)
	C.event = nil
end

-- SuperWoW RAW_COMBATLOG: the event name and the same text with GUIDs instead of names
local guids = {} -- [guid] = name
local nameless -- the line is about a mob this client cannot name
local function Named(guid)
	local id = C.Id(guid)
	if id then C.event = id end
	if not guids[guid] then
		local name = UnitName(guid)
		if name and name ~= UNKNOWN then guids[guid] = name end
	end
	if id and not guids[guid] then nameless = true end
	return guids[guid] or guid
end
function T:OnRaw(ev, text)
	ev, text = ev or arg1, text or arg2
	if type(ev) ~= "string" or type(text) ~= "string" then return end
	if not route[ev] and ev ~= "CHAT_MSG_COMBAT_HOSTILE_DEATH" then return end
	C.event, nameless = nil, nil
	text = string.gsub(text, "0x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x", Named)
	if not nameless then Line(ev, text) end
	C.event = nil
end
function T:OnCast(who, mob, kind, id)
	who, mob, kind, id = who or arg1, mob or arg2, kind or arg3, id or arg4
	if kind ~= "CAST" or not who then return end
	C.event, nameless = nil, nil
	local name, target = Named(who), mob and mob ~= "" and Named(mob)
	if not nameless then W:CastEvent(name, C.event and target and C.Key(target), id) end
	C.event = nil
end

function T:OnYell(msg, speaker)
	C:Yell(msg or arg1, speaker or arg2)
end

function T:PLAYER_DEAD() C:Reset() end

-- 1.12: text. 1.14.2: error type, text.
function T:UI_ERROR_MESSAGE(a, b)
	if ERR_FEIGN_DEATH_RESISTED and (a == ERR_FEIGN_DEATH_RESISTED or b == ERR_FEIGN_DEATH_RESISTED or arg1 == ERR_FEIGN_DEATH_RESISTED) then
		C:FeignResisted()
	end
end

-- last moment before a reload: keep the count
function T:PLAYER_LEAVING_WORLD()
	self.db.profile.keep = C:Export()
end

function T:OnEnable()
	local ev
	C:Setup()
	C:Import(self.db.profile.keep)
	C:HookSunder()
	C.active = true
	W:Setup()
	P:Setup()
	TauntSetup()
	for ev in pairs(C.events) do route["CHAT_MSG_" .. ev] = true end
	if Compat.isVanilla then
		for ev in pairs(W.events) do route["CHAT_MSG_" .. ev] = true end
		for ev in pairs(P.events) do route["CHAT_MSG_" .. ev] = true end
		if C.superwow then
			self:RegisterEvent("RAW_COMBATLOG", "OnRaw")
			self:RegisterEvent("UNIT_CASTEVENT", "OnCast")
		end
	else
		BigWigsK5CombatTranslator.watch = TauntWatch -- passes every event on to W.Log
	end
	for ev in pairs(route) do self:RegisterEvent(ev, "OnText") end
	Compat:RegisterAddonPrefix("KLHTM")
	Compat:RegisterAddonPrefix("K5Threat")
	self:RegisterEvent("CHAT_MSG_ADDON", "OnAddon")
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "OnYell")
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE", "OnYell")
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "OnText")
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	self:RegisterEvent("PLAYER_DEAD")
	self:RegisterEvent("PLAYER_LEAVING_WORLD")
	self:RegisterEvent("READY_CHECK")
	local _, cls = UnitClass("player")
	if cls == "HUNTER" then self:RegisterEvent("UI_ERROR_MESSAGE") end
	active = UnitAffectingCombat and UnitAffectingCombat("player") and true or false
	loadT = GetTime()
	askAt = loadT + 0.5
	BuildRoster()
	self:SetupFrames()
end

function T:OnDisable()
	C.active = false
	if BigWigsK5CombatTranslator then BigWigsK5CombatTranslator.watch = nil end
	QuietKtmClassic(false)
	if anchor then anchor:Hide() end
end

function T:PLAYER_REGEN_DISABLED()
	active = true
	if self.panelHidden then -- a new fight shows the panel again after its X (not saved; the option is the off switch)
		self.panelHidden = false
		BigWigsK5Config:Refresh()
	end
	Wipe(hurt)
	lastHolder = nil
	warned = false
	CountdownReset()
	BuildRoster()
	self:Tick()
end

function T:PLAYER_REGEN_ENABLED()
	active = false
	warned = false
	self:Tick()
	self:Refresh()
end

C.Send = function(body)
	if not OwnKtm() and InGroup() then Send("KLHTM", body) end
end
C.IsFriend = function(name) return roster[name] ~= nil end
C.GetUnit = function(name)
	if name == UnitName("player") then return "player" end
	if roster[name] then return roster[name] end
	-- pets: raidpet3, partypet1, pet
	local who, unit
	for who, unit in pairs(roster) do
		local pet = unit == "player" and "pet" or string.gsub(unit, "^(%a+)(%d+)$", "%1pet%2")
		if UnitName(pet) == name then return pet end
	end
	return nil
end
-- for Taunt: threat of the player the mob was on
C.GetThreat = function(name, mob)
	if name == UnitName("player") then
		if tank.mob ~= mob or tank.holder == name then return nil end -- it was on you already
		name = tank.holder
	end
	local unit = name and roster[name]
	if not unit then return nil end
	if not C.exact and mob == C.UnitKey("target") then mob = TargetKey() end -- which of the mobs with this name
	return (Known(name, mob, GetTime()))
end
-- for the taunt of another player: the threat of the player the mob was on, which can be you
C.ThreatOf = function(name, mob)
	if roster[name] then return (Known(name, mob, GetTime())) end
	return nil
end
-- 1.12.1 without SuperWoW: your part on the mob you taunt, when you fight more mobs with this name
C.OwnPart = function(mob)
	if C.exact or OwnKtm() then return C:Value(mob) end
	return Live(TargetKey()) or C:Value(mob)
end
C.Roster = roster
C.AllReset = function(mult)
	if BigWigsK5ThreatLog then BigWigsK5ThreatLog:Wiped(mult) end
	W:WipeAll(mult)
	if mult then return end
	Wipe(shared)
	resetAt = GetTime()
	local name, e
	for name, e in pairs(sync) do -- JimsProxy never sends a zero
		e.v = 0
		Wipe(e.on)
	end
end
C.NewTexts = function() W:Setup() P:Setup() TauntSetup() end
-- a boss phase yell names the master target on every client (KTM_MasterTarget.lua:23-35 automastertarget)
C.AutoMaster = function(name)
	if klhMaster ~= name then Note("The master target has been automatically set to " .. name .. ".") end
	klhMaster = name
	masterBoss = true
	masterTime = GetTime()
end
-- "bossdeath" confirmed (KTM_MasterTarget.lua:41-50)
C.MasterDied = function()
	klhMaster = nil
	masterBoss = false
	masterTime = GetTime()
end
-- the player this mob attacks, as any group member sees it
C.HolderOf = function(mob)
	if tank.mob == mob then return tank.holder end
	local name, unit
	for name, unit in pairs(roster) do
		if UnitExists(unit .. "target") and C.UnitKey(unit .. "target") == mob then return UnitName(unit .. "targettarget") end
	end
	return nil
end

-- Config mode (Gui\Demo.lua): the panel shows sample rows so position and scale can be set.
function T:SetDemo(on)
	demo = on and true or false
	if not anchor then self:SetupFrames() end
	if not demo then OffLook(false) end
	self:Refresh()
end

-- /bmt: your target becomes the raid's master target, no target clears it (T:MasterCommand, raid leader or
-- assistant only). 1.14.2 copies SlashCmdList into hash_SlashCmdList before it looks a command up
-- (interface\framexml\chatframe.lua:4815 ChatFrame_ImportAllListsToHash, 2589-2607), so a plain entry is found there.
if SlashCmdList then
	SlashCmdList["BIGWIGSMASTERTARGET"] = function() T:MasterCommand() end
	setglobal("SLASH_BIGWIGSMASTERTARGET1", "/bmt")
end

-- Target frame right-click menu: "Set master target" for the raid leader and assistants, the same as /bmt.
-- UnitPopup builds the menu of a mob as RAID_TARGET_ICON on 1.12.1 (FrameXML\TargetFrame.lua:448-453) and as TARGET
-- on 1.14.2 (interface_vanilla\framexml\targetframe.lua:845-850). The entry is added after it, at level 1, with
-- UIDropDownMenu_AddButton; UnitPopupMenus and UnitPopupButtons stay untouched, so on 1.14.2 the menu's own issecure
-- checks are not tainted (hooksecurefunc, and uidropdownmenu.lua:37-60 resets every list securely before a menu).
local function MasterMenu(dropdownMenu, which, unit)
	if dropdownMenu ~= TargetFrameDropDown or unit ~= "target" or UIDROPDOWNMENU_MENU_LEVEL ~= 1 then return end
	if which ~= "RAID_TARGET_ICON" and which ~= "TARGET" then return end
	BuildRoster()
	if not InGroup() or not Officer(UnitName("player")) then return end
	UIDropDownMenu_AddButton({text = "Set master target", notCheckable = 1, func = function() T:MasterCommand() end})
end
if not Compat.isVanilla and hooksecurefunc and UnitPopup_ShowMenu then
	hooksecurefunc("UnitPopup_ShowMenu", MasterMenu)
elseif Compat.isVanilla and type(UnitPopup_ShowMenu) == "function" then
	local show = UnitPopup_ShowMenu
	UnitPopup_ShowMenu = function(dropdownMenu, which, unit, name, userData)
		show(dropdownMenu, which, unit, name, userData)
		MasterMenu(dropdownMenu, which, unit)
	end
end
