-- Bigwigs-k5 boss timer logger.
-- Records, per boss attempt, the time since engage of every hostile cast and aura, into the
-- SavedVariable BigWigsK5TimerLogDB. Purpose: find out whether boss spell intervals differ
-- between attempts on KronosV. Analysis is done offline from the SavedVariables file.
-- 1.14.2: reads COMBAT_LOG_EVENT_UNFILTERED directly (spell IDs, cast start and success).
-- 1.12.1: reads the CHAT_MSG_SPELL_* combat text.
-- Called from Core.lua modulePrototype:Engage(), :Victory() and :Disengage().
-- Lua 5.0 syntax only.

local Compat = BigWigsK5Compat
local MAX_ATTEMPTS = 50
local MAX_EVENTS = 4000
local DEDUPE_SECONDS = 1.0

BigWigsK5TimerLog = {}
local TimerLog = BigWigsK5TimerLog

local current -- attempt being recorded, or nil
local lastSeen = {} -- dedupe key -> time since engage

local function DB()
	if type(BigWigsK5TimerLogDB) ~= "table" then BigWigsK5TimerLogDB = {} end
	if type(BigWigsK5TimerLogDB.attempts) ~= "table" then BigWigsK5TimerLogDB.attempts = {} end
	return BigWigsK5TimerLogDB
end

local function Record(kind, spell, spellId, source)
	if not current or not spell then return end
	local t = GetTime() - current.start
	if kind == "AURA" or kind == "AFFLICT" or kind == "GAIN" then
		local key = kind .. "|" .. (source or "") .. "|" .. spell
		local last = lastSeen[key]
		if last and t - last < DEDUPE_SECONDS then return end
		lastSeen[key] = t
	end
	local events = current.events
	if table.getn(events) >= MAX_EVENTS then return end
	table.insert(events, string.format("%.2f|%s|%s|%s|%s", t, kind, spell, tostring(spellId or ""), source or ""))
end

function TimerLog:Start(module)
	if current then return end
	local name = module and module.ToString and module:ToString() or "unknown"
	current = {
		boss = name,
		zone = GetRealZoneText and GetRealZoneText() or "",
		date = date and date("%Y-%m-%d %H:%M:%S") or "",
		client = Compat and Compat.clientVersion or "",
		start = GetTime(),
		events = {},
	}
	for k in pairs(lastSeen) do lastSeen[k] = nil end
end

function TimerLog:Stop(module, result)
	if not current then return end
	local name = module and module.ToString and module:ToString() or "unknown"
	if name ~= current.boss then return end
	current.duration = string.format("%.2f", GetTime() - current.start)
	current.result = result or "end"
	current.start = nil
	local attempts = DB().attempts
	table.insert(attempts, current)
	while table.getn(attempts) > MAX_ATTEMPTS do
		table.remove(attempts, 1)
	end
	current = nil
end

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
		if sub == "SPELL_CAST_START" then
			Record("START", spellName, spellId, sName)
		elseif sub == "SPELL_CAST_SUCCESS" then
			Record("CAST", spellName, spellId, sName)
		elseif sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_APPLIED_DOSE" then
			Record("AURA", spellName, spellId, sName)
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
		if spell then Record("START", spell, nil, src) return end
		_, _, src, spell = find(msg, "^(.+) casts (.+) on .+%.$")
		if spell then Record("CAST", spell, nil, src) return end
		_, _, src, spell = find(msg, "^(.+) casts (.+)%.$")
		if spell then Record("CAST", spell, nil, src) return end
		_, _, spell = find(msg, "afflicted by (.+)%.$")
		if spell then
			spell = gsub(spell, " %(%d+%)$", "")
			Record("AFFLICT", spell, nil, nil)
			return
		end
		-- skip "X gains 10 health from ..." and other "gains <number>" lines
		if find(msg, " gains %d+ ") then return end
		_, _, src, spell = find(msg, "^(.+) gains (.+)%.$")
		if spell then
			spell = gsub(spell, " %(%d+%)$", "")
			Record("GAIN", spell, nil, src)
			return
		end
	end)
end
