-- Bigwigs-k5 threat meter.
-- A flat panel (same look as the Proximity panel) with the threat of every group member on your current
-- target, plus a warning when you come close to pulling aggro.
-- Every player's client counts its own threat (Plugins\ThreatCount.lua) and sends it to the group the way
-- KLH Threat Meter does. All panels show the number that player sent, so all panels agree.
-- Players who send nothing are shown from the 1.14 engine, else from a labelled estimate.
-- Alerts follow the mob: "mob now on X" comes from the target of your target. The pre-pull warning measures
-- against the server's pull line (110% of the holder's threat in melee, 130% at range).
-- Lua 5.0 syntax only.

BigWigsThreat = BigWigs:NewModule("Threat")
local T = BigWigsThreat
T.revision = 1
T.consoleCmd = "threatmeter"

T.defaultDB = {
	enabled = true,
	rows = 6,
	warn = true,
	warnAt = 90, -- percent of the pull line (110% melee, 130% ranged of the holder's threat)
	switchMsg = true, -- tell me when the mob changes target
	log = false, -- record a threat log in the saved variables (for comparing meters)
	warnSound = true,
	scale = 1.0, -- section scale (mouse wheel in config mode), times the global scale
	posx = nil,
	posy = nil,
}

local Compat = BigWigsK5Compat
local C = BigWigsK5ThreatCount
local PAD = 10
local TITLE_H = 30
local ROW_H = 16
local ROW_GAP = 2
local WIDTH = 200
local MAX_ROWS = 10
local REFRESH = 0.25
local WARN_GAP = 5 -- seconds between two warnings

local roster = {}  -- [name] = unit
local dmg = {}     -- [mob name][player name] = estimated damage threat
local heal = {}    -- [player name] = estimated healing threat
local sync = {}    -- [player name] = {t = time, v = last number, mob = mob it is for, on = {[mob] = number}}
local shared = {}  -- [mob name] = {t = time, rank = sender order, engine = true/false, v = {[player name] = number}}
local peers = {}   -- [player name] = time a Big Wigs threat message came from that player
local heard = {}   -- [player name] = time that player last sent a number
local silent = {}  -- [player name] = time a player without a threat meter was first seen fighting
local hurt = {}    -- [mob name] = true once that mob was seen below full health (to spot a reset)
local lastRoster = 0
-- KLHTM master target: set raid-wide by an officer ("target <mob>" / "cleartarget"), not per player.
-- While it is set, every KLH Threat Meter counts threat on that mob only (KTM_MasterTarget.lua targetismaster).
local klhMaster
local tank = {} -- your target and the player it attacked, a quarter second ago at most
local lastHolder
local lastMob -- the target the holder belongs to (GUID on 1.14, name on 1.12)
local lastLog = 0
local LOGMAX = 1500
local SYNC_AGE = 60 -- seconds a sent number stays valid (KTMClassic sends only changes)
local HEARD_AGE = 600 -- a player who sent a number this recently has a threat meter
local SHARE_AGE = 12 -- seconds a shared number of a silent player stays valid
local anchor, rows
local accum = 0
local lastWarn = 0
local warned = false
local demo = false
local active = false -- in combat

T.consoleOptions = {
	type = "group",
	name = "Threat meter",
	desc = "Threat of the group on your target and a warning before you pull aggro. Every player sends their own number, also to and from KLH Threat Meter users.",
	args = {
		enabled = {
			type = "toggle", order = 1,
			name = "Show the threat meter",
			desc = "Show the panel in a group while you fight a target.",
			get = function() return T.db.profile.enabled end,
			set = function(v) T.db.profile.enabled = v T:Refresh() end,
		},
		rows = {
			type = "range", order = 2,
			name = "Rows",
			desc = "How many players the list shows. You are always shown.",
			min = 3, max = MAX_ROWS, step = 1,
			get = function() return T.db.profile.rows end,
			set = function(v) T.db.profile.rows = v T:Refresh() end,
		},
		warn = {
			type = "toggle", order = 3,
			name = "Aggro warning",
			desc = "Warn you when your threat comes close to the threat of the player who has aggro.",
			get = function() return T.db.profile.warn end,
			set = function(v) T.db.profile.warn = v end,
		},
		warnAt = {
			type = "range", order = 4,
			name = "Warn at (percent)",
			desc = "Warn when your threat reaches this percent of the pull line: 110% of the holder's threat in melee, 130% at range.",
			min = 50, max = 100, step = 5,
			get = function() return T.db.profile.warnAt end,
			set = function(v) T.db.profile.warnAt = v end,
			disabled = function() return not T.db.profile.warn end,
		},
		switchMsg = {
			type = "toggle", order = 6,
			name = "Mob target change",
			desc = "Show a message when the mob changes to another target.",
			get = function() return T.db.profile.switchMsg end,
			set = function(v) T.db.profile.switchMsg = v end,
		},
		log = {
			type = "toggle", order = 7,
			name = "Record threat log",
			desc = "Records every second: mob, its target and every player's number with its source. Saved on reload or logout.",
			get = function() return T.db.profile.log end,
			set = function(v) T.db.profile.log = v if v then T.db.profile.logdata = {} end end,
		},
		warnSound = {
			type = "toggle", order = 5,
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

local function Hostile()
	return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

------------------------------
--       Text parsing       --
------------------------------

-- "Your X ...", "You ...", "Name's X ...", "Name hits ..." -> source name, rest of the text
local function Split(text)
	local _, e = string.find(text, "^Your ")
	if not e then _, e = string.find(text, "^You ") end
	if e then return UnitName("player"), string.sub(text, e + 1) end
	local _, _, n, r = string.find(text, "^([^%s']+)'s (.+)$")
	if n then return n, r end
	_, _, n, r = string.find(text, "^(%S+) (.+)$")
	return n, r
end

local HITS = {" hits ", " hit ", " crits ", " crit "}

local function Add(mob, who, amount)
	if not mob or not who or not roster[who] or roster[mob] then return end
	local m = dmg[mob]
	if not m then m = {} dmg[mob] = m end
	m[who] = (m[who] or 0) + amount
	C:Seen(mob)
end

-- "Name's Fireball hits Mob for 100 Fire damage." / "You hit Mob for 100." / "Mob suffers 50 Shadow damage from Name's Corruption."
function T:OnDamage(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local _, _, mob, amt, src = string.find(text, "^(.+) suffers (%d+) .-damage from (.+)$")
	if mob then
		local who
		if string.find(src, "^your ") then
			who = UnitName("player")
		else
			_, _, who = string.find(src, "^([^%s']+)'s ")
		end
		Add(mob, who, tonumber(amt))
		return
	end
	local who, rest = Split(text)
	if not who or not rest then return end
	local s = " " .. rest
	local i
	for i = 1, table.getn(HITS) do
		local a, b = string.find(s, HITS[i], 1, true)
		if a then
			local _, _, tgt, n = string.find(string.sub(s, b + 1), "^(.+) for (%d+)")
			if tgt and tgt ~= "you" then Add(tgt, who, tonumber(n)) end
			return
		end
	end
end

-- "Name's Heal heals Other for 300." / "You gain 30 health from Name's Renew."
function T:OnHeal(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local who, amt
	local _, _, n, src = string.find(text, "gains? (%d+) health from (.+)$")
	if n then
		amt = tonumber(n)
		if string.find(src, "^your ") then
			who = UnitName("player")
		else
			_, _, who = string.find(src, "^([^%s']+)'s ")
		end
	else
		local w, rest = Split(text)
		if w and rest and string.find(rest, " heals ", 1, true) then
			local _, _, h = string.find(rest, " heals .+ for (%d+)")
			if h then who, amt = w, tonumber(h) end
		end
	end
	if who and amt and roster[who] then
		heal[who] = (heal[who] or 0) + amt * 0.5
	end
end

------------------------------
--      Numbers: values     --
------------------------------

local hasNative = type(UnitDetailedThreatSituation) == "function"

local function Engine(unit, mobUnit)
	if not hasNative then return nil end
	local ok, tanking, status, scaled, raw, value = pcall(UnitDetailedThreatSituation, unit, mobUnit or "target")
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

-- Your own number right now, for the pull warning: your KTM when it runs (KTM_Net.lua:433-437), else the count.
local function Live(mob)
	local k = OwnKtm()
	if k then
		local master = Master()
		if master and mob and master ~= mob then return nil end
		local st = type(k.my) == "table" and k.my.states and k.my.states.incombat
		if not st or st.value ~= true then return 0 end
		local ok, v = pcall(k.table.getraidthreat)
		if ok and type(v) == "number" then return math.floor(0.5 + v) end
		return nil
	end
	return math.floor(0.5 + C:Value(mob))
end

-- The last number this player sent. Every client has the same one.
local function Synced(name, mob, now)
	local e = sync[name]
	if not e or not mob then return nil end
	if now - e.t > SYNC_AGE then return nil end
	local v
	if e.mob then
		-- a Big Wigs player says which mob each number is for
		v = e.on[mob]
	else
		-- KLH Threat Meter: one number for all mobs, or for the master target only
		local master = Master()
		if master and master ~= mob then return nil end
		v = e.v
	end
	if v and v > 0 then return v end
	return nil
end

-- Best number a client can make by itself for a player who sends nothing: engine on 1.14, else the combat text.
local function Guess(name, unit, mob, mobUnit)
	local v = Engine(unit, mobUnit)
	if v then return v, "engine" end
	local m = mob and dmg[mob]
	v = ((m and m[name]) or 0) + (heal[name] or 0)
	if v > 0 then return math.floor(v + 0.5), "est" end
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

-- Threat of one player on one mob, as the panel shows it.
local function Known(name, unit, mob, now)
	local v = Synced(name, mob, now)
	if v then return v, "sync" end
	if name == UnitName("player") then
		if Channel() then return nil end -- not sent yet: nobody has it, so you do not show it either
		v = Live(mob)
		if v and v > 0 then return v, "sync" end
		return nil
	end
	if heard[name] and now - heard[name] < HEARD_AGE then return nil end
	if HasPeers() then
		-- one Big Wigs player per mob sends the list of silent players, so all panels agree
		local s = shared[mob]
		if s and now - s.t <= SHARE_AGE and s.v[name] then return s.v[name], s.engine and "engine" or "est" end
		return nil
	end
	return Guess(name, unit, mob, "target")
end

-- Fills list[name] = threat and src[name] = "sync"/"engine"/"est" for every player.
-- Returns the aggro holder (target of your target) or nil.
local function Collect(list, src)
	local mob = UnitName("target")
	local holder = UnitExists("targettarget") and UnitName("targettarget") or nil
	-- A mob that heals back to full health has reset its threat table (evade / dummy reset): start again.
	local max = UnitHealthMax("target")
	if mob and max and max > 0 then
		if UnitHealth("target") < max then
			hurt[mob] = true
		elseif hurt[mob] then
			hurt[mob] = nil
			dmg[mob] = nil
		end
	end
	local now = GetTime()
	local name, unit
	for name, unit in pairs(roster) do
		if not UnitIsDeadOrGhost(unit) then
			local v, s = Known(name, unit, mob, now)
			if v then list[name] = v src[name] = s end
		end
	end
	return holder
end

local function SourceLabel(src)
	local k, v
	local a, b, c = false, false, false
	for k, v in pairs(src) do
		if v == "sync" then a = true elseif v == "engine" then b = true else c = true end
	end
	local t = ""
	if a then t = t .. "synced " end
	if b then t = t .. "engine " end
	if c then t = t .. "estimate " end
	return t
end

------------------------------
--      Numbers: sync       --
------------------------------

-- Group chat traffic. KLHTM is the protocol of KLH Threat Meter, so its users see your number and you see theirs:
--   "t <number>"   your threat. At most every 2 s (1 s for warriors, bears and whoever has aggro), the same number
--                  again every 4 s in combat, 1 s while it grows by 20%, 0.5 s after a drop, nothing out of combat. KLH Threat Meter itself sends up to 2 per second.
-- K5Threat is for Big Wigs players only:
--   "m <mob>"      the mob the next numbers are for, sent when it changes
--   "s<0|1>;<name>=<n>,...;<mob>"  numbers of players who send nothing (1 = from the 1.14 engine), one sender per mob
--   "o;<n>;<mob>;<n>;<mob>..."  your threat on other mobs you hit, at most every 4 s and only when it changed a lot
--   "q"            I just logged in or reloaded: send me your number
--   "h;<name>,<name>..."  answer: players who have a threat meter
--   "r;<name>;<n>;<mob>" / "M;<mob>"  answer: your own last number / the master target
-- On 1.14 the number is written "1234.0": JimsProxy replaces whole numbers with its own count, which knows no
-- fire, frost or arcane threat talents (KtmThreatBridge.cs), and KLH Threat Meter reads both forms (tonumber).

local sent = {v = 0, t = -100, mob = nil}
local askAt, force
local told = {} -- [mob name] = number last sent for that mob
local othersAt = 0
local hello, helloAt -- names to tell a player who just logged in
local answers = {} -- [name] = {at = time to answer, v, mob}
local masterAt
local shareTry = {}
local lastKeep = 0
local loadT = -100
local late
local asked = -100
local deaths = {} -- [mob name] = time to forget it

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

local function Foe(unit)
	if not UnitExists(unit) or not UnitCanAttack("player", unit) or UnitIsDead(unit) or UnitIsPlayer(unit) then return nil end
	return UnitName(unit)
end

-- The mob your number is for: the master target, your target, your target's target, the last one, the raid's.
local function MyMob()
	local master = Master()
	if master then return master end
	local mob = Foe("target") or Foe("targettarget")
	if mob and C:Value(mob) > 0 then return mob end
	if sent.mob and C:Value(sent.mob) > 0 then return sent.mob end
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
			if n <= 0 then
				Wipe(e.on)
			elseif e.mob then
				e.on[e.mob] = n
			end
			return
		end
		local _, _, id = string.find(msg, "^event (%S+)$")
		if id then
			C:Reported(id, sender)
			return
		end
		local _, _, mob = string.find(msg, "^target (.+)$")
		if not mob and msg ~= "cleartarget" and msg ~= "clear" then return end
		BuildRoster()
		if not Officer(sender) then return end
		if mob then
			-- The sender's own target wins over the name in the message, as in KTM (KTM_MasterTarget.lua:162-182):
			-- boss modules send short names ("Golemagg", "Sulfuron") that are not the mob's full name.
			local unit = roster[sender]
			local real = unit and UnitName(unit .. "target")
			if real and real ~= UNKNOWN then mob = real end
			klhMaster = mob
		elseif msg == "cleartarget" then
			klhMaster = nil
		else
			Wipe(sync)
			Wipe(shared)
			C:Reset()
		end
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
		return
	end
	local _, _, eng, body, mob2 = string.find(msg, "^s([01]);([^;]*);(.+)$")
	if eng then
		local s = shared[mob2]
		local rank = (eng == "1" and "0" or "1") .. sender
		if s and now - s.t <= 5 and rank > s.rank then return end
		s = {t = now, rank = rank, engine = eng == "1", v = {}}
		string.gsub(body, "([^=,]+)=(%d+)", function(n, v) s.v[n] = tonumber(v) end)
		shared[mob2] = s
		return
	end
	if string.find(msg, "^o;") then
		local e = sync[sender]
		if not e then e = {t = now, v = 0, on = {}} sync[sender] = e end
		string.gsub(msg, ";(%d+);([^;]+)", function(v, m) e.on[m] = tonumber(v) end)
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
	if msg == "q" then
		if sender == me then return end
		hello = {}
		local n, t
		for n, t in pairs(heard) do
			if n ~= sender and roster[n] and now - t < HEARD_AGE then hello[n] = true end
		end
		helloAt = now + 0.5 + math.random() * 2.5
		local e = sync[sender]
		answers[sender] = {at = now + 0.5 + math.random() * 2.5, v = e and e.mob and e.on[e.mob], mob = e and e.mob}
		if e then e.mob = nil e.dec = nil end
		if klhMaster then masterAt = now + 0.5 + math.random() * 2.5 end
		force = now + math.random() * 2
		return
	end
	local _, _, who, v, mob3 = string.find(msg, "^r;([^;]+);(%d+);(.+)$")
	if who then
		answers[who] = nil
		if who == me and late and sender ~= me then
			C:Adopt(mob3, tonumber(v))
			late = nil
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
	-- your own lines are already counted in Send; only your own KLH Threat Meter speaks without it
	if sender == UnitName("player") and not OwnKtm() then return end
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
	if not Send("KLHTM", "t " .. v .. (Compat.isVanilla and "" or ".0")) then return end
	if force and now >= force then force = nil end
	sent.v, sent.t, sent.mob = v, now, mob
	if v == 0 then
		C.wiped = nil
		Wipe(told)
	elseif mob then
		told[mob] = v
	end
end

-- Cleave, Multi-Shot, Blizzard, healing: your threat on mobs you do not target. All in one message.
local function SendOthers(now)
	if now < othersAt or not C:InCombat() or C.wiped or not sent.mob or not HasPeers() then return end
	local t = ""
	C:Each(function(mob, v)
		v = math.floor(v + 0.5)
		local old = told[mob] or 0
		if mob ~= sent.mob and math.abs(v - old) > 200 and math.abs(v - old) > old * 0.1 then
			local p = ";" .. v .. ";" .. mob
			if string.len(t) + string.len(p) <= 220 then
				t = t .. p
				told[mob] = v
			end
		end
	end)
	if t ~= "" then
		othersAt = now + 4
		Send("K5Threat", "o" .. t)
	end
end

-- Players without a threat meter: one Big Wigs player per mob sends their numbers. 1.14 clients go first (engine),
-- then the first name in the alphabet; everyone else stays quiet while a better one is heard.
local function SendSilent(now)
	if not C:InCombat() or not HasPeers() then return end
	local mob = Foe("target")
	if not mob then return end
	local me = UnitName("player")
	local list = {}
	local eng = hasNative
	local name, unit
	for name, unit in pairs(roster) do
		if name ~= me and not (heard[name] and now - heard[name] < HEARD_AGE) and not UnitIsDeadOrGhost(unit) then
			local v, s = Guess(name, unit, mob, "target")
			if v then
				if not silent[name] then silent[name] = now end
				-- give a threat meter time to speak first
				if now - silent[name] > 4 then table.insert(list, {n = name, v = v}) end
			end
		end
	end
	if table.getn(list) == 0 then return end
	local s = shared[mob]
	local rank = (eng and "0" or "1") .. me
	if s and now - s.t <= 5 and s.rank < rank then shareTry[mob] = nil return end
	if not shareTry[mob] then
		shareTry[mob] = now + (eng and 0 or 2) + math.random() * 2
		return
	end
	if now < shareTry[mob] then return end
	shareTry[mob] = now + 2
	table.sort(list, function(a, b) if a.v == b.v then return a.n < b.n end return a.v > b.v end)
	local t = ""
	local i
	for i = 1, table.getn(list) do
		local p = list[i].n .. "=" .. list[i].v
		if string.len(t) + string.len(p) > 180 then break end
		t = t .. (t == "" and "" or ",") .. p
	end
	Send("K5Threat", "s" .. (eng and "1" or "0") .. ";" .. t .. ";" .. mob)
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

-- Half a second after a death: forget the mob, unless the group still fights another one with the same name.
local function Forget(now)
	local mob, at
	for mob, at in pairs(deaths) do
		if now >= at then
			deaths[mob] = nil
			local alive = Foe("target") == mob
			local name, unit, e
			for name, unit in pairs(roster) do
				if Foe(unit .. "target") == mob then alive = true end
			end
			if not alive then
				dmg[mob] = nil
				shared[mob] = nil
				for name, e in pairs(sync) do e.on[mob] = nil end
				C:Died(mob)
				if mob == klhMaster then klhMaster = nil end -- KTM drops a dead master target too (KTM_MasterTarget.lua bossdeath)
			end
		end
	end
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
end

-- Runs four times per second, also while the panel is hidden or switched off.
function T:Tick()
	local now = GetTime()
	local started = C:Tick()
	if started == "late" then late = true elseif started then late = nil end
	if late and now - loadT > 10 then late = nil end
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
		Send("K5Threat", "q")
	end
	if not OwnKtm() then
		if not askAt then
			if not libOff then QuietKtmClassic(true) end
			SendNumber(now)
			SendOthers(now)
		end
	end
	SendSilent(now)
	Answer(now)
end

-- Threat reset (Kel'Thuzad Chains, phase 2): every player's count starts again.
function T:Reset()
	Wipe(dmg)
	Wipe(hurt)
	Wipe(heal)
	Wipe(sync)
	Wipe(shared)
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

-- true without a master target too, as in KTM (KTM_MasterTarget.lua targetismaster)
function T:IsMaster(name)
	return klhMaster == nil or klhMaster == name
end

function T:OnDeath(msg)
	local text = msg or arg1
	if type(text) ~= "string" then return end
	local _, _, mob = string.find(text, "^(.+) dies%.$")
	if not mob then _, _, mob = string.find(text, "^You have slain (.+)!$") end
	if mob then deaths[mob] = GetTime() + 0.5 end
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

function T:SetupFrames()
	if anchor then return end
	local S = BigWigsK5Config
	local f = CreateFrame("Frame", "BigWigsThreatAnchor", UIParent)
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
	f.title = S.Panel(f, "Threat")
	f:SetAccent(S.COLOR.accent[1], S.COLOR.accent[2], S.COLOR.accent[3])
	f.note = S.Text(f, GameFontHighlightSmall)
	f.note:SetPoint("TOPRIGHT", f, "TOPRIGHT", -30, -10)
	f.note:SetJustifyH("RIGHT")
	f.note:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
	S.CloseButton(f, function() T.db.profile.enabled = false T:Refresh() end)
	f.scalebadge = S.ScaleWheel(f,
		function() return T.db.profile.scale or 1 end,
		function(v) T.db.profile.scale = v T:ApplyScale() end, 28, true)
	f.grip = S.DragGrip(f)
	f.grip:SetParent(f.scalebadge)
	f.grip:SetPoint("RIGHT", f.scalebadge, "LEFT", -6, 0)
	-- The refresh runs on its own frame: Refresh hides the panel, and a hidden frame gets no OnUpdate,
	-- so a driver on the panel itself could never show it again.
	local d = CreateFrame("Frame", nil, UIParent)
	d:SetScript("OnUpdate", function(a1, a2)
		accum = accum + (a2 or arg1 or 0)
		if accum >= REFRESH then
			accum = 0
			T:Tick()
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
		r.bg = S.Tex(r, "BACKGROUND", S.COLOR.control, 0.7)
		r.bg:SetAllPoints(r)
		r.fill = S.Tex(r, "ARTWORK", S.COLOR.accent, 0.85)
		r.fill:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
		r.fill:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		r.fill:SetWidth(1)
		r.name = S.Text(r, GameFontHighlightSmall)
		r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
		r.pct = S.Text(r, GameFontHighlightSmall)
		r.pct:SetPoint("RIGHT", r, "RIGHT", -4, 0)
		r.pct:SetJustifyH("RIGHT")
		r.val = S.Text(r, GameFontHighlightSmall)
		r.val:SetPoint("RIGHT", r, "RIGHT", -40, 0)
		r.val:SetJustifyH("RIGHT")
		r:Hide()
		rows[i] = r
	end
	anchor = f
	self:ScaleFrames(self:CurrentScale())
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

local DEMO = {
	{"Tankadin", 1000, 0.96, 0.55, 0.73},
	{"Magefire", 910, 0.41, 0.8, 0.94},
	{"Stabsworth", 760, 1, 0.96, 0.41},
	{"Lockjaw", 540, 0.58, 0.51, 0.79},
	{"Shotgun", 430, 0.67, 0.83, 0.45},
	{"Healbot", 190, 1, 1, 1},
}

local function NumText(v)
	if v >= 10000 then return math.floor(v / 1000 + 0.5) .. "k" end
	if v >= 1000 then return (math.floor(v / 100 + 0.5) / 10) .. "k" end
	return tostring(math.floor(v + 0.5))
end

local function Paint(list, holder, label, me)
	local S = BigWigsK5Config
	local sorted = {}
	local name, v
	for name, v in pairs(list) do table.insert(sorted, {name = name, v = v}) end
	-- equal numbers: by name, so every client has the same order
	table.sort(sorted, function(a, b) if a.v == b.v then return a.name < b.name end return a.v > b.v end)
	local n = table.getn(sorted)
	local want = T.db.profile.rows
	if want > MAX_ROWS then want = MAX_ROWS end
	-- reference: the aggro holder's threat, else the highest value
	local ref = (holder and list[holder]) or 0
	if n > 0 and sorted[1].v > ref then ref = sorted[1].v end
	if ref <= 0 then ref = 1 end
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
		if i <= shown and e then
			local unit = roster[e.name]
			local cr, cg, cb = 0.6, 0.6, 0.6
			if unit then cr, cg, cb = ClassColor(unit) end
			if e.demoColor then cr, cg, cb = e.demoColor[1], e.demoColor[2], e.demoColor[3] end
			S.Solid(r.fill, cr, cg, cb, e.name == me and 0.95 or 0.7)
			local frac = e.v / ref
			if frac > 1 then frac = 1 end
			r.fill:SetWidth(math.max(1, (WIDTH - 2 * PAD) * frac))
			r.name:SetText(e.name .. (e.name == holder and "  *" or ""))
			local p = math.floor(e.v / ref * 100 + 0.5)
			if p > 999 then p = 999 end
			r.pct:SetText(p .. "%")
			r.val:SetText(NumText(e.v))
			r:Show()
		else
			r:Hide()
		end
	end
	anchor:SetHeight(TITLE_H + math.max(shown, 1) * (ROW_H + ROW_GAP) + 6)
	anchor.note:SetText(label or "")
	return ref
end

function T:ShowDemo()
	local list, holder = {}, "Tankadin"
	local k
	for k = 1, table.getn(DEMO) do list[DEMO[k][1]] = DEMO[k][2] end
	-- Paint reads class colors from the roster; the demo supplies its own through demoColor.
	local me = "Healbot"
	Paint(list, holder, "demo", me)
	for k = 1, MAX_ROWS do
		local r = rows[k]
		if DEMO[k] and r:IsShown() then
			BigWigsK5Config.Solid(r.fill, DEMO[k][3], DEMO[k][4], DEMO[k][5], 0.7)
		end
	end
end

------------------------------
--         Refresh          --
------------------------------

function T:Refresh()
	if not anchor then self:SetupFrames() end
	if demo then
		anchor:Show()
		self:ShowDemo()
		return
	end
	if not self.db.profile.enabled or not active or not InGroup() or not Hostile() then
		anchor:Hide()
		warned = false
		return
	end
	BuildRoster()
	local list, src = {}, {}
	local holder = Collect(list, src)
	local me = UnitName("player")
	if not next(list) then
		anchor:Hide()
		return
	end
	anchor:Show()
	local ref = Paint(list, holder, SourceLabel(src), me)
	local now = GetTime()
	-- mob changed target. Switching your own target to another mob is no change: only take its holder.
	-- A mob with no target for a moment (casting) keeps the last holder, so a switch through it still shows.
	local mobKey = (UnitGUID and UnitGUID("target")) or UnitName("target")
	if mobKey ~= lastMob then
		lastMob = mobKey
		lastHolder = holder
	elseif holder and holder ~= lastHolder then
		if lastHolder and self.db.profile.switchMsg then
			self:Message(UnitName("target") .. " now on " .. (holder == me and "YOU" or holder), holder == me and "Urgent" or "Attention")
		end
		lastHolder = holder
		warned = false
	end
	-- pre-pull warning: measured against the pull line of the holder's threat
	local mine = Live(UnitName("target")) or 0 -- your number right now, not the one sent last
	local line = 0
	if holder and holder ~= me and list[holder] then
		local melee = false
		local ok, r = pcall(CheckInteractDistance, "target", 3)
		if ok and r then melee = true end
		line = list[holder] * (melee and 1.1 or 1.3)
	end
	local pct = line > 0 and mine / line * 100 or 0
	local close = self.db.profile.warn and line > 0 and mine > 0 and pct >= self.db.profile.warnAt
	if close then
		anchor:SetAccent(1, 0.2, 0.2)
		if not warned or now - lastWarn >= WARN_GAP then
			warned = true
			lastWarn = now
			self:Message("Threat: ease off, you are at " .. math.floor(pct + 0.5) .. "% of the pull line", "Urgent", true,
				self.db.profile.warnSound and "Alarm" or nil)
		end
	else
		local c = BigWigsK5Config.COLOR.accent
		anchor:SetAccent(c[1], c[2], c[3])
		if warned and pct < self.db.profile.warnAt - 10 then warned = false end
	end
	-- optional log, once a second
	local d = self.db.profile.logdata
	if self.db.profile.log and d and now - lastLog >= 1 and table.getn(d) < LOGMAX then
		lastLog = now
		local t = date("%H:%M:%S") .. ";" .. (UnitName("target") or "?") .. ";" .. (holder or "-")
		local name, v
		for name, v in pairs(list) do t = t .. ";" .. name .. "=" .. math.floor(v) .. src[name] end
		table.insert(d, t)
	end
end

------------------------------
--          Events          --
------------------------------

local DAMAGE_EVENTS = {
	"SPELL_SELF_DAMAGE", "SPELL_PARTY_DAMAGE", "SPELL_FRIENDLYPLAYER_DAMAGE",
	"COMBAT_SELF_HITS", "COMBAT_PARTY_HITS", "COMBAT_FRIENDLYPLAYER_HITS",
	"SPELL_PERIODIC_SELF_DAMAGE", "SPELL_PERIODIC_PARTY_DAMAGE",
	"SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "SPELL_PERIODIC_CREATURE_DAMAGE",
}
local HEAL_EVENTS = {
	"SPELL_SELF_BUFF", "SPELL_PARTY_BUFF", "SPELL_FRIENDLYPLAYER_BUFF",
	"SPELL_PERIODIC_SELF_BUFFS", "SPELL_PERIODIC_PARTY_BUFFS", "SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS",
}
local route = {} -- [event] = 1 damage, 2 healing, 3 only the own count

-- One handler for all combat text: first the rough estimate of everyone, then the exact count of your own threat.
function T:OnText(msg)
	local text = msg or arg1
	local r = route[event]
	if r == 1 then self:OnDamage(text) elseif r == 2 then self:OnHeal(text) end
	if r then C:Text(event, text) end
end

function T:OnYell(msg)
	C:Yell(msg or arg1)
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
	local i, ev
	C:Setup()
	C:Import(self.db.profile.keep)
	C:HookSunder()
	C.active = true
	for ev in pairs(C.events) do route["CHAT_MSG_" .. ev] = 3 end
	for i = 1, table.getn(DAMAGE_EVENTS) do route["CHAT_MSG_" .. DAMAGE_EVENTS[i]] = 1 end
	for i = 1, table.getn(HEAL_EVENTS) do route["CHAT_MSG_" .. HEAL_EVENTS[i]] = 2 end
	for ev in pairs(route) do self:RegisterEvent(ev, "OnText") end
	Compat:RegisterAddonPrefix("KLHTM")
	Compat:RegisterAddonPrefix("K5Threat")
	self:RegisterEvent("CHAT_MSG_ADDON", "OnAddon")
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "OnYell")
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE", "OnYell")
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "OnDeath")
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	self:RegisterEvent("PLAYER_DEAD")
	self:RegisterEvent("PLAYER_LEAVING_WORLD")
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
	QuietKtmClassic(false)
	if anchor then anchor:Hide() end
end

function T:PLAYER_REGEN_DISABLED()
	active = true
	Wipe(dmg)
	Wipe(hurt)
	Wipe(heal)
	Wipe(silent)
	lastHolder = nil
	warned = false
	BuildRoster()
	self:Tick()
end

function T:PLAYER_REGEN_ENABLED()
	active = false
	Wipe(dmg)
	Wipe(heal)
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
	return (Known(name, unit, mob, GetTime()))
end

-- Config mode (Gui\Demo.lua): the panel shows sample rows so position and scale can be set.
function T:SetDemo(on)
	demo = on and true or false
	if not anchor then self:SetupFrames() end
	self:Refresh()
end
