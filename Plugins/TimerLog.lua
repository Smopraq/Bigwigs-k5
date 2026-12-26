-- Bigwigs-k5 boss timer log: one summary per boss fight, to see how the real spell timers behave on Kronos V.
-- Saved in BigWigsK5TimerLogDB.raids, oldest raid first. A raid has date, zone, client, kb and fights. A fight has boss,
-- attempt, date, result ("kill" or "wipe"), duration and spells: one line per spell of the boss and his adds.
--   Lucifron | Impending Doom | 4 casts | first 0:05.9 | average 20.3 | shortest 20.0 | longest 20.5
--   first      time of the first cast since the pull
--   average    of the gaps between two casts in seconds, without the outliers
--   shortest, longest   of all gaps, the outliers included
--   outliers   gaps clearly outside the others, with the time of the cast that ended the gap: "36.5 at 1:12.3"
-- One cast: the lines of a spell that follow each other within SAME_CAST seconds (its ticks and its targets) count once.
-- A spell with a cast time counts when it starts, also when it is interrupted.
-- 1.14.2 knows every mob by its id, so a gap is always between two casts of the same mob. The 1.12.1 text and the
-- fights saved by older versions only have the name: there, adds with the same name count as one mob.
-- 1.14.2: reads COMBAT_LOG_EVENT_UNFILTERED directly. 1.12.1: reads the CHAT_MSG_SPELL_* combat text; its debuff lines
-- do not name the caster, so they are saved under "debuff".
-- Called from Core.lua modulePrototype:Engage(), :Victory() and :Disengage().
-- Lua 5.0 syntax only.

local Compat = BigWigsK5Compat
local MAX_KB = 500         -- all raids together; above it the oldest raid goes
local SAME_RAID = 6 * 3600 -- a longer break in the same zone is a new raid
local SAME_CAST = 1.5
-- An outlier is a gap whose distance to the median gap of that spell in that fight is more than all three of these:
-- OUT_SPREAD times the usual distance (the median of all distances), OUT_PART of the median gap, and OUT_SECONDS.
-- With fewer than OUT_GAPS gaps there is nothing to compare with, so no outliers.
local OUT_GAPS = 3
local OUT_SPREAD = 4
local OUT_PART = 1 / 3
local OUT_SECONDS = 2

BigWigsK5TimerLog = {}
local TimerLog = BigWigsK5TimerLog

local current -- fight being recorded, or nil: {boss, zone, date, start, tracks}

local function DB()
	if type(BigWigsK5TimerLogDB) ~= "table" then BigWigsK5TimerLogDB = {} end
	if type(BigWigsK5TimerLogDB.raids) ~= "table" then BigWigsK5TimerLogDB.raids = {} end
	return BigWigsK5TimerLogDB
end

-- "2:05.3"
local function Clock(t)
	t = math.floor(math.max(t, 0) * 10 + 0.5)
	local min = math.floor(t / 600)
	return string.format("%d:%04.1f", min, (t - min * 600) / 10)
end

------------------------------
--          Casts           --
------------------------------

-- tracks[mob id or name | spell] = {mob, spell, last = {[kind] = time}, START = {times}, CAST = {times}, AURA = {times}}
local function Add(tracks, id, mob, spell, kind, t)
	if kind == "AFFLICT" or kind == "GAIN" then kind = "AURA" end
	local key = id .. "|" .. spell
	local track = tracks[key]
	if not track then
		track = {mob = mob, spell = spell, last = {}, START = {}, CAST = {}, AURA = {}}
		tracks[key] = track
	end
	local last = track.last[kind]
	if not last or t - last > SAME_CAST then table.insert(track[kind], t) end
	track.last[kind] = t
end

local function Record(kind, spell, mob, id)
	if not current or not spell then return end
	mob = mob or "debuff"
	Add(current.tracks, id or mob, mob, spell, kind, GetTime() - current.start)
end

------------------------------
--         Summary          --
------------------------------

local function Median(list)
	local s = {}
	local n = table.getn(list)
	for i = 1, n do s[i] = list[i] end
	table.sort(s)
	local half = math.floor(n / 2)
	if n > half * 2 then return s[half + 1] end
	return (s[half] + s[half + 1]) / 2
end

-- gaps: {{gap, time of the cast that ended it}, ...}. Marks the outliers, the rule is at OUT_GAPS.
local function MarkOutliers(gaps)
	local n = table.getn(gaps)
	if n < OUT_GAPS then return end
	local list = {}
	for i = 1, n do list[i] = gaps[i].gap end
	local median = Median(list)
	for i = 1, n do list[i] = math.abs(gaps[i].gap - median) end
	local limit = math.max(OUT_SPREAD * Median(list), OUT_PART * median, OUT_SECONDS)
	for i = 1, n do
		if math.abs(gaps[i].gap - median) > limit then gaps[i].out = true end
	end
end

-- list: the tracks of one spell, one for every mob with that name
local function SpellLine(list)
	local starts, casts = 0, 0
	for i = 1, table.getn(list) do
		starts = starts + table.getn(list[i].START)
		casts = casts + table.getn(list[i].CAST)
	end
	-- one kind of line is counted, or a cast would count twice
	local kind = "AURA"
	if casts > starts then kind = "CAST" elseif starts > 0 then kind = "START" end

	local count, first, gaps = 0, nil, {}
	for i = 1, table.getn(list) do
		local times = list[i][kind]
		for k = 1, table.getn(times) do
			count = count + 1
			if not first or times[k] < first then first = times[k] end
			if k > 1 then table.insert(gaps, {gap = times[k] - times[k - 1], at = times[k]}) end
		end
	end
	local line = string.format("%s | %s | %d %s | first %s", list[1].mob, list[1].spell, count, count == 1 and "cast" or "casts", Clock(first))
	if table.getn(gaps) == 0 then return line end

	table.sort(gaps, function(a, b) return a.at < b.at end)
	MarkOutliers(gaps)
	local sum, n, shortest, longest, out = 0, 0, nil, nil, {}
	for i = 1, table.getn(gaps) do
		local g = gaps[i]
		if g.out then
			table.insert(out, string.format("%.1f at %s", g.gap, Clock(g.at)))
		else
			sum, n = sum + g.gap, n + 1
		end
		if not shortest or g.gap < shortest then shortest = g.gap end
		if not longest or g.gap > longest then longest = g.gap end
	end
	line = line .. string.format(" | average %.1f | shortest %.1f | longest %.1f", sum / n, shortest, longest)
	if table.getn(out) > 0 then line = line .. " | outliers " .. table.concat(out, ", ") end
	return line
end

-- One line per spell: the boss first, then his adds, by name
local function Summary(boss, tracks)
	local groups, order, seen = {}, {}, {}
	for _, track in pairs(tracks) do
		local key = track.mob .. "|" .. track.spell
		if not groups[key] then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], track)
		if track.mob ~= "debuff" then seen[track.spell] = true end
	end
	table.sort(order, function(a, b)
		local x, y = groups[a][1], groups[b][1]
		if x.mob ~= y.mob then
			if x.mob == boss then return true end
			if y.mob == boss then return false end
			return x.mob < y.mob
		end
		return x.spell < y.spell
	end)
	local lines = {}
	for i = 1, table.getn(order) do
		local list = groups[order[i]]
		-- 1.12.1: the debuff of a cast that is already in the list
		if list[1].mob ~= "debuff" or not seen[list[1].spell] then
			table.insert(lines, SpellLine(list))
		end
	end
	return lines
end

------------------------------
--          Raids           --
------------------------------

-- when: time() of the fight
local function Raid(zone, client, date, when)
	local raids = DB().raids
	for i = table.getn(raids), 1, -1 do
		local r = raids[i]
		if r.zone == zone and math.abs(when - r.last) < SAME_RAID then
			-- the raid being recorded is always the newest
			table.remove(raids, i)
			table.insert(raids, r)
			return r
		end
	end
	local r = {date = string.sub(date, 1, 16), zone = zone, client = client, last = when, kb = 0, fights = {}}
	table.insert(raids, r)
	return r
end

-- The size of this raid; the oldest raids go when all together are too big. Never the one being recorded.
local function Trim(raid)
	local size = 0
	for i = 1, table.getn(raid.fights) do
		local spells = raid.fights[i].spells
		size = size + 250 -- the other fields of a fight
		for k = 1, table.getn(spells) do
			size = size + string.len(spells[k]) + 20 -- tabs, quotes and the number the client adds
		end
	end
	raid.kb = math.ceil(size / 1024)
	local raids = DB().raids
	local total = 0
	for i = 1, table.getn(raids) do total = total + raids[i].kb end
	while total > MAX_KB and table.getn(raids) > 1 do
		total = total - raids[1].kb
		table.remove(raids, 1)
	end
end

local function Save(fight, client, result, duration, when)
	local raid = Raid(fight.zone, client, fight.date, when)
	local attempt = 1
	for i = 1, table.getn(raid.fights) do
		if raid.fights[i].boss == fight.boss then attempt = attempt + 1 end
	end
	table.insert(raid.fights, {
		boss = fight.boss,
		attempt = attempt,
		date = fight.date,
		result = result,
		duration = Clock(duration),
		spells = Summary(fight.boss, fight.tracks),
	})
	raid.last = when
	Trim(raid)
end

-- Older versions saved every cast of the last 50 fights in "attempts". Turns them into summaries, once.
local function Convert()
	local old = DB().attempts
	if type(old) ~= "table" then return end
	for i = 1, table.getn(old) do
		local a = old[i]
		local tracks = {}
		for k = 1, table.getn(a.events) do
			local _, _, t, kind, spell, mob = string.find(a.events[k], "^([%d%.]+)|(%u+)|(.-)|%d*|(.*)$")
			if t then
				if mob == "" then mob = "debuff" end
				Add(tracks, mob, mob, spell, kind, tonumber(t))
			end
		end
		-- a player who ran back in could be saved with the zone outside
		local zone = a.zone
		local module = BigWigs:HasModule(a.boss) and BigWigs:GetModule(a.boss)
		if module and type(module.zonename) == "string" then zone = module.zonename end
		local _, _, year, month, day, hour, min, sec = string.find(a.date, "^(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)$")
		local when = year and time({year = tonumber(year), month = tonumber(month), day = tonumber(day),
			hour = tonumber(hour), min = tonumber(min), sec = tonumber(sec)}) or time()
		local duration = tonumber(a.duration) or 0
		Save({boss = a.boss, zone = zone, date = a.date, tracks = tracks}, a.client, a.result, duration, when + duration)
	end
	DB().attempts = nil
end

------------------------------
--          Fights          --
------------------------------

function TimerLog:Start(module)
	if current then return end
	current = {
		boss = module:ToString(),
		zone = GetRealZoneText(),
		date = date("%Y-%m-%d %H:%M:%S"),
		start = GetTime(),
		tracks = {},
	}
end

function TimerLog:Stop(module, result)
	if not current or module:ToString() ~= current.boss then return end
	local fight = current
	current = nil
	Save(fight, Compat.clientVersion, result, GetTime() - fight.start, time())
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("VARIABLES_LOADED")
loader:SetScript("OnEvent", function()
	loader:UnregisterEvent("VARIABLES_LOADED")
	Convert()
end)

local frame = CreateFrame("Frame")

if Compat and not Compat.isVanilla and Compat.hasCombatLog then
	-- 1.14.2 path
	local band = bit.band
	local TYPE_PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0
	local REACT_HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0
	frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	frame:SetScript("OnEvent", function()
		if not current then return end
		local timestamp, sub, hideCaster, sGUID, sName, sFlags, sRaidFlags, dGUID, dName, dFlags, dRaidFlags,
			spellId, spellName = CombatLogGetCurrentEventInfo()
		if not sFlags or band(sFlags, REACT_HOSTILE) == 0 or band(sFlags, TYPE_PLAYER) > 0 then return end
		-- a mind controlled player is hostile and has the flags of a pet
		if not sGUID or string.find(sGUID, "^Player") then return end
		if sub == "SPELL_CAST_START" then
			Record("START", spellName, sName, sGUID)
		elseif sub == "SPELL_CAST_SUCCESS" then
			Record("CAST", spellName, sName, sGUID)
		elseif sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_APPLIED_DOSE" then
			Record("AURA", spellName, sName, sGUID)
		end
	end)
else
	-- 1.12.1 path: the 1.12.1 combat text, GlobalStrings.lua templates
	-- SPELLCASTOTHERSTART, SPELLCASTGOOTHER(TARGETTED), AURAADDED*HARMFUL, AURAADDEDOTHERHELPFUL.
	local events = {
		"CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE",
		"CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_BUFF",
		"CHAT_MSG_SPELL_CREATURE_VS_SELF_BUFF", "CHAT_MSG_SPELL_CREATURE_VS_PARTY_BUFF",
		"CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE",
		"CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS",
	}
	for i = 1, table.getn(events) do
		frame:RegisterEvent(events[i])
	end
	local find = string.find
	local gsub = string.gsub
	frame:SetScript("OnEvent", function(f, ev, msg)
		if not current then return end
		msg = msg or arg1
		if type(msg) ~= "string" then return end
		local _, _, src, spell = find(msg, "^(.+) begins to cast (.+)%.$")
		if spell then Record("START", spell, src) return end
		_, _, src, spell = find(msg, "^(.+) casts (.+) on .+%.$")
		if spell then Record("CAST", spell, src) return end
		_, _, src, spell = find(msg, "^(.+) casts (.+)%.$")
		if spell then Record("CAST", spell, src) return end
		_, _, spell = find(msg, "afflicted by (.+)%.$")
		if spell then
			spell = gsub(spell, " %(%d+%)$", "")
			Record("AFFLICT", spell)
			return
		end
		-- skip "X gains 10 health from ..." and other "gains <number>" lines
		if find(msg, " gains %d+ ") then return end
		_, _, src, spell = find(msg, "^(.+) gains (.+)%.$")
		if spell then
			spell = gsub(spell, " %(%d+%)$", "")
			Record("GAIN", spell, src)
			return
		end
	end)
end
