-- Bigwigs-k5 threat log: what happened with the threat in every raid boss fight, to read back later.
-- Off by default: Plugins > Threat > "Record threat log" (Plugins\Threat.lua, profile.log).
-- Saved in BigWigsK5ThreatLogDB.raids, oldest raid first. A raid has date, zone, me, kb and fights. A fight has boss,
-- attempt, date, result, duration, lines and summary. Trash modules and dungeons are not recorded.
-- A line is written when something happens, not on a clock:
--   first target   the boss has its first target
--   target         he turned to another player for less than KEEP seconds so far
--   aggro          the same line, once that player kept him for KEEP seconds
--   threat reset / threat x0.5   the raid's threat was wiped or cut; the numbers are the last ones before it
--   jump           a player's threat rose or fell a lot within a second
--   knockback      Ragnaros: the yell, the player he turned to, and who was hit
-- Every line: time since the pull, what happened, the boss's target, the top 5 and your own threat. "~" is an estimate.
-- Called from Core.lua modulePrototype:Engage(), :Victory() and :Disengage(), like Plugins\TimerLog.lua.
-- Lua 5.0 syntax only.

local Compat = BigWigsK5Compat
local C = BigWigsK5ThreatCount

BigWigsK5ThreatLog = {}
local Log = BigWigsK5ThreatLog
AceLibrary("AceEvent-2.0"):embed(Log)

local MAX_KB = 2000        -- all raids together; above it the oldest raid goes
local MAX_LINES = 600      -- per fight; the summary keeps counting after that
local SAME_RAID = 6 * 3600 -- a longer break in the same zone is a new raid
local RESUME = 180         -- a reload shorter than this goes on with the same fight
local LOOK = 0.1           -- seconds between two looks at the boss's target
local SCAN = 1             -- seconds between two searches for a unit that shows the boss
local NUMBERS = 1          -- seconds between two comparisons of the threat numbers
local KEEP = 3             -- seconds a player must keep the boss to have aggro (a turn for a cast is shorter)
local JUMP = 1500          -- a jump is at least this much threat,
local JUMP_PART = 0.25     -- and this part of the top threat (a rise) or of the player's own threat (a fall)
local JUMP_GAP = 5         -- seconds between two lines about a rise
local QUIET = 5            -- seconds after a reset without jumps: the new numbers come in one by one
-- Ragnaros' targeted knockback, 12 of 12 on Kronos V: he turns 0.04 to 0.36 s after the yell, turns back 0.55 to
-- 0.65 s after it, and "Intense Heat" lands 1.6 to 2.1 s after it.
local YELL = "by fire be purged"
local HEAT = "Intense Heat"
local WATCH = 1.2          -- seconds after the yell with a look on every frame
local HIT_WAIT = 3.5       -- seconds after the yell until the line is written

local raid, fight -- the saved tables being filled; fight is nil when nothing is recorded
local run         -- the running counts of the fight (saved with it only when a reload interrupts it)
local pull        -- GetTime() of the pull
local boss        -- name of the module
local names = {}  -- [mob name] = true: the mobs of this boss
local mobs = {}   -- [mob key] = {unit, target unit, holder, aggro, numbers}
local main        -- key of the first mob seen; lines about another one carry its name
local knock       -- Ragnaros: the knockback being watched
local ragnaros    -- this fight is Ragnaros
local listening   -- the Ragnaros events are registered
local lastLook, nextLook, nextScan, nextNumbers, lastReset = 0, 0, 0, 0, -100

local frame = CreateFrame("Frame")
frame:Hide() -- no OnUpdate outside a recorded fight

local function Wipe(t)
	for k in pairs(t) do t[k] = nil end
end

local function DB()
	if type(BigWigsK5ThreatLogDB) ~= "table" then BigWigsK5ThreatLogDB = {} end
	if type(BigWigsK5ThreatLogDB.raids) ~= "table" then BigWigsK5ThreatLogDB.raids = {} end
	return BigWigsK5ThreatLogDB
end

-- "2:05.3" since the pull
local function Clock(t)
	t = math.floor(math.max(t - pull, 0) * 10)
	local min = math.floor(t / 600)
	return string.format("%d:%04.1f", min, (t - min * 600) / 10)
end

------------------------------
--          Lines           --
------------------------------

-- the numbers of one moment: v = {[player] = threat}, est = {[player] = true}, mine = your own
local function NewNumbers() return {v = {}, est = {}, mine = 0} end
local now5 = NewNumbers()

local function Read(m, into)
	Wipe(into.v)
	Wipe(into.est)
	into.mine = BigWigsThreat:LogRead(into.v, into.est, m.unit)
	return into
end

local used = {}
local function Top5(n)
	Wipe(used)
	local text
	local i
	for i = 1, 5 do
		local best, high = nil, 0
		local name, v
		for name, v in pairs(n.v) do
			if v > high and not used[name] then best, high = name, v end
		end
		if not best then break end
		used[best] = true
		text = (text and text .. ", " or "") .. best .. " " .. high .. (n.est[best] and "~" or "")
	end
	return text or "no numbers"
end

-- Returns the place of the line in fight.lines, nil when the fight is full
local function Add(m, now, what, n)
	if table.getn(fight.lines) >= MAX_LINES then
		fight.skipped = (fight.skipped or 0) + 1
		return nil
	end
	local text = Clock(now) .. " " .. m.label .. what .. " | on " .. (m.now or "nobody") .. " | " .. Top5(n) .. " | me " .. n.mine
	table.insert(fight.lines, text)
	return table.getn(fight.lines)
end

------------------------------
--    The boss's target     --
------------------------------

local function NewMob(key, name)
	if not main then main = key end
	local m = {key = key, name = name, label = "", a = NewNumbers(), b = NewNumbers(), changed = {}, quiet = 0, jumpAt = -100}
	if key ~= main then m.label = (name ~= C.Name(main) and name or key) .. ": " end
	mobs[key] = m
	return m
end

local function Shows(m)
	return m.unit and UnitName(m.unit) == m.name and C.UnitKey(m.unit) == m.key and not UnitIsDead(m.unit)
end

-- Looks for the mobs of this boss: your target, your target's target, then every group member's target.
local function See(unit, targetUnit)
	local name = UnitName(unit)
	if not name or not names[name] or not UnitCanAttack("player", unit) or UnitIsDead(unit) then return end
	local key = C.UnitKey(unit)
	local m = mobs[key] or NewMob(key, name)
	if not m.unit then m.unit, m.target = unit, targetUnit end
end
local units = {raid = {}, party = {}}
local i
for i = 1, 40 do units.raid[i] = {"raid" .. i .. "target", "raid" .. i .. "targettarget"} end
for i = 1, 4 do units.party[i] = {"party" .. i .. "target", "party" .. i .. "targettarget"} end
local function Scan()
	local key, m
	for key, m in pairs(mobs) do
		if not Shows(m) then m.unit = nil end
	end
	See("target", "targettarget")
	See("targettarget", "targettargettarget")
	local n, list = Compat:GetRaidCount(), units.raid
	if n == 0 then n, list = Compat:GetPartyCount(), units.party end
	local k
	for k = 1, n do See(list[k][1], list[k][2]) end
end

local function Turned(m, name, now)
	local old = m.holder
	m.holder, m.since = name, now
	local n = Read(m, now5)
	table.insert(run.turns, Clock(now) .. " " .. m.label .. name)
	if not old then
		m.tank = name
		table.insert(run.aggro, Clock(now) .. " " .. m.label .. name .. " (first)")
		Add(m, now, "first target", n)
		return
	end
	m.fresh = true
	m.new, m.old = n.v[name] or 0, n.v[m.tank] or 0
	m.line = Add(m, now, "target, was " .. old, n)
end

-- the player he turned to kept him
local function Aggro(m)
	local old = m.tank
	m.fresh, m.tank = nil, m.holder
	if m.holder == old then return end
	local unit = C.Roster[old]
	local text = Clock(m.since) .. " " .. m.label .. m.holder .. " from " .. old
	if unit and UnitIsDeadOrGhost(unit) then text = text .. " (dead)"
	else text = text .. " (" .. m.new .. " against " .. m.old .. ")" end
	table.insert(run.aggro, text)
	if m.line then fight.lines[m.line] = string.gsub(fight.lines[m.line], "target, was ", "aggro, was ", 1) end
end

local function Look(m, now, passed)
	local name = UnitName(m.target)
	if name and (name == UNKNOWN or not (C.Roster[name] or UnitPlayerControlled(m.target))) then name = nil end
	m.now = name
	if not name then return end
	if name ~= m.holder then Turned(m, name, now)
	elseif m.fresh and now - m.since >= KEEP then Aggro(m) end
	if passed > 0 then
		local who = m.label .. m.tank
		run.held[who] = (run.held[who] or 0) + passed
	end
end

------------------------------
--     Resets and jumps     --
------------------------------

local function Compare(m, now)
	m.a, m.b = m.b, m.a
	local n, old = Read(m, m.a), m.b
	local top, before, after = 0, 0, 0
	local name, v
	for name, v in pairs(n.v) do
		local p = old.v[name]
		if v > top then top = v end
		if p and p > 0 then before, after = before + p, after + v end
	end
	if now < m.quiet then return end
	if before >= 2 * JUMP and after < before * 0.5 then
		m.quiet = now + QUIET
		if now - lastReset >= 2 then run.resets = run.resets + 1 end
		lastReset = now
		Add(m, now, "threat reset", old)
		return
	end
	local text, fell
	for name, v in pairs(n.v) do
		local p = old.v[name]
		if p and p > 0 and v ~= p then
			local d = v - p
			-- an estimate comes in every few seconds: what it gained per second counts
			local gain = d
			if n.est[name] then gain = d / math.min(5, math.max(1, now - (m.changed[name] or now - 5))) end
			m.changed[name] = now
			if gain >= JUMP and gain >= top * JUMP_PART and now - m.jumpAt >= JUMP_GAP then
				text = (text and text .. ", " or "jump: ") .. name .. " +" .. d
			elseif d <= -JUMP and -d >= p * JUMP_PART then
				text = (text and text .. ", " or "jump: ") .. name .. " " .. d
				fell = true
			end
		end
	end
	if text then
		if not fell then m.jumpAt = now end
		Add(m, now, text, n)
	end
end

-- Every threat reset the addon knows of (Plugins\Threat.lua), called before the numbers are wiped.
-- mult: what is left of everybody's threat, nil for nothing.
function Log:Wiped(mult)
	local now = GetTime()
	if not fight or now - lastReset < 2 then return end
	lastReset = now
	run.resets = run.resets + 1
	local key, m
	for key, m in pairs(mobs) do
		if m.unit then Add(m, now, mult and "threat x" .. mult or "threat reset", m.a) end
		m.quiet = now + QUIET
	end
end

------------------------------
--    Ragnaros knockback    --
------------------------------

local function RagMob()
	local key, m
	for key, m in pairs(mobs) do
		if m.unit then return m end
	end
end

local function KnockDone(now)
	local k = knock
	knock = nil
	local m = RagMob() or mobs[main]
	if not m then return end
	local text
	if k.yell then
		text = "knockback: yell " .. Clock(k.at)
		run.yells = run.yells + 1
		if k.pick then
			run.seen = run.seen + 1
			text = text .. string.format(", turned to %s after %.2f s", k.pick, k.pickAt - k.at)
			if k.backAt then text = text .. string.format(" for %.2f s", k.backAt - k.pickAt) end
		elseif k.looks == 0 then text = text .. ", nobody near you had him targeted"
		else text = text .. ", no turn seen" end
		text = text .. string.format(" (%d looks, longest gap %.2f s)", k.looks, k.gap)
	else
		text = "knockback without a yell"
	end
	text = text .. ", hit: " .. (table.getn(k.hits) > 0 and table.concat(k.hits, ", ") or "nobody seen")
	if k.pick and k.got[k.pick] then run.right = run.right + 1 end
	Add(m, now, text, m.unit and Read(m, now5) or m.a)
end

-- on every frame for WATCH seconds after the yell
local function Watch(now)
	local m = RagMob()
	if not m or UnitName(m.unit) ~= m.name then
		Scan()
		m = RagMob()
		if not m then return end
	end
	knock.looks = knock.looks + 1
	knock.gap = math.max(knock.gap, now - knock.last)
	knock.last = now
	Look(m, now, 0)
	if not knock.pick then
		if m.now and m.now ~= m.tank then knock.pick, knock.pickAt = m.now, now end
	elseif not knock.backAt and m.now ~= knock.pick then
		knock.backAt = now
	end
end

function Log:OnYell(msg)
	if not fight or not BigWigs:Reads(msg or arg1, YELL) then return end
	local now = GetTime()
	if knock then KnockDone(now) end
	knock = {yell = true, at = now, last = now, looks = 0, gap = 0, hits = {}, got = {}}
end

-- the 1.12.1 combat text; on 1.14.2 CombatTranslator.lua writes the same lines
local HITS = {
	{HEAT .. " hits (%S+) for", ""},
	{HEAT .. " crits (%S+) for", ""},
	{HEAT .. " was resisted by ([^%s%.]+)", " (resisted)"},
	{HEAT .. " was resisted%.", " (resisted)", true},
	{HEAT .. " is absorbed by ([^%s%.]+)", " (absorbed)"},
	{"^You absorb .*" .. HEAT, " (absorbed)", true},
	{HEAT .. " fails%. (%S+) is immune", " (immune)"},
	{HEAT .. " failed%. You are immune", " (immune)", true},
	{HEAT .. " miss%a+ ([^%s%.]+)", " (missed)"},
}
function Log:OnSpell(msg)
	msg = msg or arg1
	if not fight or type(msg) ~= "string" or not string.find(msg, HEAT, 1, true) then return end
	local k
	for k = 1, table.getn(HITS) do
		local found, _, who = string.find(msg, HITS[k][1])
		if found then
			if HITS[k][3] or who == "you" then who = UnitName("player") end
			if not knock then
				local now = GetTime()
				knock = {at = now, last = now, looks = 0, gap = 0, hits = {}, got = {}}
			end
			if not knock.got[who] then
				knock.got[who] = true
				table.insert(knock.hits, who .. HITS[k][2])
			end
			return
		end
	end
end

local SPELLS = {"CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE",
	"CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE"}
local function Listen(on)
	if on == listening then return end
	listening = on
	local k
	if on then
		Log:RegisterEvent("CHAT_MSG_MONSTER_YELL", "OnYell")
		for k = 1, table.getn(SPELLS) do Log:RegisterEvent(SPELLS[k], "OnSpell") end
	else
		Log:UnregisterEvent("CHAT_MSG_MONSTER_YELL")
		for k = 1, table.getn(SPELLS) do Log:UnregisterEvent(SPELLS[k]) end
	end
end
listening = false

------------------------------
--          Fights          --
------------------------------

frame:SetScript("OnUpdate", function()
	if not fight then frame:Hide() return end
	local now = GetTime()
	-- not in Start: that can run inside a combat text event, while its list of listeners is walked
	if ragnaros and not listening then Listen(true) end
	if knock then
		if knock.yell and now - knock.at <= WATCH then Watch(now) end
		if now - knock.at >= (knock.yell and HIT_WAIT or 1) then KnockDone(now) end
	end
	if now < nextLook then return end
	local passed = math.min(now - lastLook, 0.5)
	lastLook, nextLook = now, now + LOOK
	if now >= nextScan then
		nextScan = now + SCAN
		Scan()
	end
	local compare = now >= nextNumbers
	if compare then nextNumbers = now + NUMBERS end
	local key, m
	for key, m in pairs(mobs) do
		if m.unit and not Shows(m) then
			m.unit, m.now = nil, nil
			nextScan = math.min(nextScan, now + 0.2)
		end
		if m.unit then
			Look(m, now, passed)
			if compare then Compare(m, now) end
		end
	end
end)

-- "Shiet 2:01 (80%), Sin 0:30 (20%)", the longest first
local function Held()
	local list, total = {}, 0
	local name, t
	for name, t in pairs(run.held) do
		table.insert(list, name)
		total = total + t
	end
	table.sort(list, function(a, b)
		if run.held[a] ~= run.held[b] then return run.held[a] > run.held[b] end
		return a < b
	end)
	local k
	for k = 1, table.getn(list) do
		t = run.held[list[k]]
		list[k] = string.format("%s %d:%02d (%d%%)", list[k], math.floor(t / 60), math.floor(t) - math.floor(t / 60) * 60, math.floor(t / total * 100 + 0.5))
	end
	return table.concat(list, ", ")
end

-- the list in lines of 10
local function Tens(out, title, list)
	local n = table.getn(list)
	local k
	for k = 1, n, 10 do
		table.insert(out, title .. " " .. k .. "-" .. math.min(k + 9, n) .. " of " .. n .. ": " .. table.concat(list, ", ", k, math.min(k + 9, n)))
	end
end

local function Summary()
	local out = {}
	table.insert(out, "held aggro: " .. (next(run.held) and Held() or "nobody"))
	Tens(out, "took aggro", run.aggro)
	Tens(out, "targets", run.turns)
	if run.resets > 0 then table.insert(out, "threat resets: " .. run.resets) end
	if run.yells > 0 then
		table.insert(out, "knockback yells: " .. run.yells .. ", turn seen: " .. run.seen .. ", that player hit: " .. run.right)
	end
	return out
end

local function Bytes(list)
	local n = 0
	local k
	for k = 1, table.getn(list) do n = n + string.len(list[k]) + 20 end -- 20: tabs, quotes and the number the client adds
	return n
end

-- the size of every raid, and the oldest ones go when all together are too big. Never the one being recorded.
local function Trim()
	local raids = DB().raids
	local size, k = 0, nil
	for k = 1, table.getn(raid.fights) do
		local f = raid.fights[k]
		size = size + Bytes(f.lines) + Bytes(f.summary or {}) + 250 -- 250: the other fields of a fight
	end
	raid.kb = math.ceil(size / 1024)
	local total = 0
	for k = 1, table.getn(raids) do total = total + (raids[k].kb or 0) end
	while total > MAX_KB and table.getn(raids) > 1 do
		total = total - (raids[1].kb or 0)
		table.remove(raids, 1)
	end
end

local function Raid(zone)
	local raids = DB().raids
	local me, now = UnitName("player"), time()
	local k
	for k = table.getn(raids), 1, -1 do
		local r = raids[k]
		if r.zone == zone and r.me == me and now - (r.last or 0) < SAME_RAID then
			-- the raid being recorded is always the newest
			table.remove(raids, k)
			table.insert(raids, r)
			return r
		end
	end
	local r = {date = date("%Y-%m-%d %H:%M"), zone = zone, me = me, client = Compat.clientVersion, last = now, kb = 0, fights = {}}
	table.insert(raids, r)
	return r
end

local function Dungeon(module)
	local Z = AceLibrary("Babble-Zone-2.2")
	return module.zonename == Z["Upper Blackrock Spire"] or module.zonename == Z["Dire Maul"]
end

function Log:Start(module)
	if fight or not BigWigsThreat or not BigWigsThreat:Recording() or Dungeon(module) then return end
	boss = module:ToString()
	ragnaros = module.bossSync == "Ragnaros"
	pull = module.engageTime or GetTime()
	Wipe(names)
	if type(module.enabletrigger) == "table" then
		local k, name
		for k, name in pairs(module.enabletrigger) do names[name] = true end
	else
		names[module.enabletrigger or module.translatedName] = true
	end
	raid = Raid(GetRealZoneText())
	local last = raid.fights[table.getn(raid.fights)]
	if last and last.run and last.boss == boss and time() - raid.last < RESUME then
		-- a reload in the middle of this fight
		fight, run = last, last.run
		fight.summary, fight.result = nil, nil
		pull = GetTime() - (time() - fight.pulled)
	else
		if last then last.run = nil end
		local n, k = 1, nil
		for k = 1, table.getn(raid.fights) do
			if raid.fights[k].boss == boss then n = n + 1 end
		end
		run = {held = {}, aggro = {}, turns = {}, resets = 0, yells = 0, seen = 0, right = 0}
		fight = {boss = boss, attempt = n, date = date("%Y-%m-%d %H:%M:%S"), pulled = time() - math.floor(GetTime() - pull), lines = {}}
		table.insert(raid.fights, fight)
	end
	fight.run = run
	raid.last = time()
	Wipe(mobs)
	main, knock = nil, nil
	lastReset = -100
	lastLook, nextLook, nextScan, nextNumbers = GetTime(), 0, 0, 0
	frame:Show()
end

local function Finish(result)
	local now = GetTime()
	if knock then KnockDone(now) end
	frame:Hide()
	Listen(false)
	fight.result = result
	fight.duration = Clock(now)
	fight.summary = Summary()
	if result ~= "reload" then fight.run = nil end
	raid.last = time()
	-- nothing seen of the boss: not worth keeping
	if table.getn(fight.lines) == 0 then table.remove(raid.fights) end
	Trim()
	if table.getn(raid.fights) == 0 then table.remove(DB().raids) end
	fight, run, raid = nil, nil, nil
	Wipe(mobs)
end

-- result: "kill", "wipe" or "left" (you left the zone)
function Log:Stop(module, result)
	if fight and module:ToString() == boss then Finish(result) end
end

-- the option was switched off
function Log:Off()
	if fight then Finish("switched off") end
end

-- a reload or logout in the middle of a fight: the saved variables are written right after this
function Log:PLAYER_LEAVING_WORLD()
	if fight then Finish("reload") end
end
Log:RegisterEvent("PLAYER_LEAVING_WORLD")
