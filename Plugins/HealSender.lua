-- Bigwigs-k5 fallback heal sender.
-- For healers who have no heal prediction addon: Big Wigs sends their heals in the two formats that raid frames
-- read, so players WITH prediction frames see the heals of players without them. Big Wigs draws nothing and registers
-- no library. On 1.14.2 it also relays the heals of 1.12.1 players to 1.14.2 frames (see "Relaying 1.12.1 heals").
--   "HealComm" prefix: the HealComm-1.0 text format (LunaUnitFrames 1.12.1 libs\HealComm-1.0, HealComm-1.0.lua
--     SendAddonMessage/SPELLCAST_*/TriggerRegrowthHot, read in CHAT_MSG_ADDON). Read by Luna, NotGrid and pfUI on 1.12.1.
--     Sent from both clients: JimsProxy passes a 1.14.2 addon message to the server as "prefix<tab>text"
--     (HermesProxy ChatHandler.cs HandleAddonMessage), the same message a 1.12.1 client sends.
--   "LHC40" prefix: the LibHealComm-4.0 format (Azilroka LibHealComm-4.0.lua sendMessage, CHAT_MSG_ADDON), keyed by
--     GUID and spell ID. Read by Luna, ZPerl, Grid2 and ElvUI on 1.14.2. Sent from 1.14.2 only: 1.12.1 has no
--     player GUIDs (Plugins\ThreatCount.lua C.Guid), and the format names every target by GUID.
-- Each format stays silent while the player has an addon that already sends it:
--   HealComm: any copy of HealComm-1.0 (AceLibrary:HasInstance) or pfUI's libpredict (pfUI.api.libpredict).
--   LHC40:    any copy of LibHealComm-4.0 (LibStub("LibHealComm-4.0", true)).
--   This is checked at every cast, so an addon loaded at any time is seen.
-- Heal sizes: the last normal (non-critical) size of each spell rank that this healer's own heal really did, kept
-- per character and renewed after a gear, talent or spell book change (pfUI libs\libpredict.lua UpdateCache, MIT).
-- A rank is sent from its second cast on; the first one only measures.
-- Lua 5.0 syntax only (no "#", no "...", no "%" operator).

local Compat = BigWigsK5Compat
local BS = AceLibrary("Babble-Spell-2.2")
local L = AceLibrary("AceLocale-2.2"):new("BigWigsHealSender")

L:RegisterTranslations("enUS", function() return {
	["Heal sender"] = true,
	["healsender"] = true,
	["Options for the heal sender."] = true,
	["Send my heals"] = true,
	["send_desc"] = "When you heal and have no heal prediction addon, Big Wigs sends your heals so the raid frames of other players show them. It stays silent while another addon already sends them.",
} end)

BigWigsHealSender = BigWigs:NewModule(L["Heal sender"])
local H = BigWigsHealSender
H.revision = 1
H.defaultDB = {
	send = true,
}
H.consoleCmd = L["healsender"]
H.consoleOptions = {
	type = "group",
	name = L["Heal sender"],
	desc = L["Options for the heal sender."],
	args = {
		send = {
			type = "toggle",
			name = L["Send my heals"],
			desc = L["send_desc"],
			order = 1,
			get = function() return H.db.profile.send end,
			set = function(v) H.db.profile.send = v end,
		},
	},
}

local HC, LHC = "HealComm", "LHC40"
local vanilla = Compat.isVanilla
local HEALERS = {PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true}

-- the spells HealComm-1.0 sends (HealComm-1.0.lua HealComm.Spells, Resurrections, Hots)
local DIRECT = {
	[BS["Holy Light"]] = true, [BS["Flash of Light"]] = true, [BS["Healing Wave"]] = true, [BS["Lesser Healing Wave"]] = true,
	[BS["Chain Heal"]] = true, [BS["Lesser Heal"]] = true, [BS["Heal"]] = true, [BS["Flash Heal"]] = true,
	[BS["Greater Heal"]] = true, [BS["Prayer of Healing"]] = true, [BS["Healing Touch"]] = true, [BS["Regrowth"]] = true,
}
local GROUP = BS["Prayer of Healing"]
local REGROWTH = BS["Regrowth"]
-- HoT -> HealComm-1.0 word and default duration (HealComm-1.0.lua SPELLCAST_STOP, TriggerRegrowthHot)
local HOT = {
	[BS["Renew"]] = {word = "Renew", dur = 15},
	[BS["Rejuvenation"]] = {word = "Reju", dur = 12},
	[BS["Regrowth"]] = {word = "Regr", dur = 21},
}
local RES = {[BS["Resurrection"]] = true, [BS["Rebirth"]] = true, [BS["Redemption"]] = true, [BS["Ancestral Spirit"]] = true}
local function Wanted(name) return name and (DIRECT[name] or HOT[name] or RES[name]) end

local cache, ticks -- [spell key] = {size, renew}: direct heal sizes / HoT tick sizes (1.14.2, by spell ID)
local healer

------------------------------
--   Who already sends      --
------------------------------

-- another addon of this player sends the HealComm format
function H:OtherHealComm()
	if AceLibrary:HasInstance("HealComm-1.0") then return true end
	if type(pfUI) == "table" and type(pfUI.api) == "table" and pfUI.api.libpredict then return true end
	return false
end

-- another addon of this player sends the LHC40 format
function H:OtherLHC()
	if type(LibStub) == "table" and LibStub("LibHealComm-4.0", true) then return true end
	return false
end

function H:On()
	return healer and self.db and self.db.profile.send
end

------------------------------
--      Group helpers       --
------------------------------

local function Bare(name)
	if not name then return nil end
	local dash = string.find(name, "-", 1, true)
	if dash then return string.sub(name, 1, dash - 1) end
	return name
end

-- the group unit of a player name, or nil when that player is not in your group
local function UnitFor(name)
	if not name then return nil end
	if UnitName("player") == name then return "player" end
	local i, u
	local n = Compat:GetRaidCount()
	if n > 0 then
		for i = 1, n do
			u = "raid" .. i
			if UnitName(u) == name then return u end
		end
		return nil
	end
	for i = 1, Compat:GetPartyCount() do
		u = "party" .. i
		if UnitName(u) == name then return u end
	end
	return nil
end

-- the channel group members read: 1.12.1 like HealComm-1.0 (HealComm-1.0.lua SendAddonMessage: BATTLEGROUND in a
-- battleground, else RAID, which a party also gets). 1.14.2: RAID or PARTY like LibHealComm-4.0
-- (updateDistributionChannel); nothing in a battleground, where LibHealComm-4.0 uses INSTANCE_CHAT, which JimsProxy
-- cannot pass on (no such vanilla chat type, HermesProxy ChatMessageType.cs).
local function Channel()
	local bg = BigWigs.InBattleground and BigWigs:InBattleground()
	if vanilla then
		if bg then return "BATTLEGROUND" end
		if Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0 then return "RAID" end
		return nil
	end
	if bg then return nil end
	if Compat:GetRaidCount() > 0 then return "RAID" end
	if Compat:GetPartyCount() > 0 then return "PARTY" end
	return nil
end

-- send in the HealComm format (to 1.12.1 frames)
local function SendHC(text)
	if H:OtherHealComm() then return end
	local ch = Channel()
	if not ch then return end
	Compat:SendAddonMessage(HC, text, ch)
end

-- send in the LHC40 format (to 1.14.2 frames). LibHealComm-4.0 drops messages over 240 characters (sendMessage).
local function SendLHC(text)
	if vanilla or H:OtherLHC() then return end
	local ch = Channel()
	if not ch or string.len(text) > 240 then return end
	Compat:SendAddonMessage(LHC, text, ch)
end

-- a GUID as LibHealComm-4.0 writes it: "Player-1-0000ABCD" -> "1-0000ABCD" (compressGUID)
local function Short(guid)
	if not guid then return nil end
	if string.sub(guid, 1, 6) ~= "Player" then return nil end
	local _, _, s = string.find(guid, "^%w*%-([%-%w]*)$")
	return s
end

------------------------------
--   Learned heal sizes     --
------------------------------

local function Learn(store, key, size, crit)
	size = tonumber(size)
	if not key or not size or size <= 0 then return end
	local e = store[key]
	if crit then size = math.floor(size * 2 / 3 + 0.5) end -- a critical heal is 150% (pfUI UpdateCache)
	if not e or e[2] then
		store[key] = {size, crit and true or nil}
	elseif not crit and e[1] < size then
		e[1] = size
	end
end

local function Size(store, key)
	local e = key and store[key]
	return e and e[1]
end

-- gear, talents or spell book changed: the next heal of each rank sets its size again
function H:Renew()
	local k, e
	for k, e in pairs(cache) do e[2] = true end
	for k, e in pairs(ticks) do e[2] = true end
end

function H:CheckGear()
	local gear, id = ""
	for id = 1, 18 do gear = gear .. (GetInventoryItemLink("player", id) or "") end
	if gear ~= self.db.char.gear then
		self.db.char.gear = gear
		self:Renew()
	end
end

------------------------------
--      Initialization      --
------------------------------

function H:OnEnable()
	local _, cls = UnitClass("player")
	healer = HEALERS[cls] and true or nil
	-- 1.14.2: every class relays the heals of 1.12.1 players (see "Relaying 1.12.1 heals" below)
	if not vanilla then self:EnableRelay() end
	if not healer then return end
	local c = self.db.char
	c.heals = c.heals or {}
	c.ticks = c.ticks or {}
	cache, ticks = c.heals, c.ticks
	self:RegisterEvent("UNIT_INVENTORY_CHANGED")
	self:RegisterEvent("CHARACTER_POINTS_CHANGED", "Renew")
	self:RegisterEvent("LEARNED_SPELL_IN_TAB", "Renew")
	self:CheckGear()
	if vanilla then self:Enable112() else self:Enable114() end
end

function H:UNIT_INVENTORY_CHANGED(unit)
	if unit == "player" then self:CheckGear() end
end

------------------------------
--   1.12.1: casts by hooks --
------------------------------
-- 1.12.1 events do not name the cast's target, so the target is taken when the cast is started, the same way as
-- HealComm-1.0.lua does it (CastSpell, CastSpellByName, UseAction, SpellTargetUnit, TargetUnit, SpellStopTargeting,
-- WorldFrame OnMouseDown). The hooks call the original first and change nothing.

local pend = {}  -- the cast being started: name, rank, target, at (time it was chosen)
local cast       -- the cast in progress: {name, key, target, kind = "heal"/"group"/"res"}
local last = {}  -- the last cast: name and key, to learn its size from the combat text
local failedAt   -- time of the last SPELLCAST_FAILED: a cast that fails inside the call is not recorded
local tip

-- a cast was already chosen in this same call chain (a macro calls several functions at once)
local function Busy()
	return pend.name and pend.at == GetTime() and not SpellIsTargeting()
end
local function Failed()
	if failedAt == GetTime() then failedAt = nil return true end
	return false
end

local function Rank(text)
	if not text then return "" end
	local _, _, r = string.find(text, "(%d+)")
	return r or ""
end

local function Pick(unit)
	if pend.name and not pend.target and UnitExists(unit) and UnitIsPlayer(unit) then pend.target = UnitName(unit) end
end

local function Chose(name, rank, onSelf)
	if not Wanted(name) or not H:On() then return end
	pend.name, pend.rank, pend.target, pend.at = name, rank or "", nil, GetTime()
	if not SpellIsTargeting() then
		if UnitIsVisible("target") and UnitIsConnected("target") and UnitCanAssist("player", "target") and onSelf ~= 1 then
			Pick("target")
		else
			Pick("player")
		end
	end
end

-- highest rank of a spell in the spell book (HealComm-1.0.lua CastSpellByName)
local function BookRank(name)
	local i, r = 1, nil
	local s, sr = GetSpellName(i, BOOKTYPE_SPELL)
	while s do
		if s == name then r = sr end
		i = i + 1
		s, sr = GetSpellName(i, BOOKTYPE_SPELL)
	end
	return Rank(r)
end

-- "Flash Heal(Rank 3)" -> "Flash Heal", "3"; the book name when the case differs
local function ByName(text)
	local _, _, name = string.find(text, "^([^%(]+)")
	if not name then return nil end
	local rank
	if string.find(text, "%(") then rank = Rank(string.sub(text, string.len(name) + 1)) end
	local low = string.lower(name)
	local i = 1
	local s = GetSpellName(i, BOOKTYPE_SPELL)
	while s do
		if string.lower(s) == low then name = s break end
		i = i + 1
		s = GetSpellName(i, BOOKTYPE_SPELL)
	end
	if not rank or rank == "" then rank = BookRank(name) end
	return name, rank
end

function H:Enable112()
	self:RegisterEvent("SPELLCAST_START")
	self:RegisterEvent("SPELLCAST_DELAYED")
	self:RegisterEvent("SPELLCAST_INTERRUPTED", "Stop112")
	self:RegisterEvent("SPELLCAST_FAILED", "Failed112")
	self:RegisterEvent("SPELLCAST_STOP")
	self:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF")
	if self.hooked then return end
	self.hooked = true
	tip = CreateFrame("GameTooltip", "BigWigsK5HealTip", nil, "GameTooltipTemplate")
	tip:SetOwner(WorldFrame, "ANCHOR_NONE")
	local G = getfenv(0)

	local oCastSpell = G.CastSpell
	G.CastSpell = function(id, book)
		local a, b = oCastSpell(id, book)
		if Failed() or Busy() then return a, b end
		local name, rank = GetSpellName(id, book)
		Chose(name, Rank(rank))
		return a, b
	end

	local oCastSpellByName = G.CastSpellByName
	G.CastSpellByName = function(text, onSelf)
		local a, b = oCastSpellByName(text, onSelf)
		if Failed() or type(text) ~= "string" or Busy() then return a, b end
		local name, rank = ByName(text)
		Chose(name, rank, onSelf)
		return a, b
	end

	local oUseAction = G.UseAction
	G.UseAction = function(slot, checkCursor, onSelf)
		tip:ClearLines()
		tip:SetAction(slot)
		local left, right = getglobal("BigWigsK5HealTipTextLeft1"), getglobal("BigWigsK5HealTipTextRight1")
		local name = left and left:GetText()
		local rank = right and right:GetText()
		local a, b = oUseAction(slot, checkCursor, onSelf)
		-- a macro is left alone: its CastSpellByName call is seen by the hook above
		if Failed() or GetActionText(slot) or Busy() then return a, b end
		Chose(name, Rank(rank), onSelf)
		return a, b
	end

	local oSpellTargetUnit = G.SpellTargetUnit
	G.SpellTargetUnit = function(unit)
		local targeting = SpellIsTargeting()
		local a, b = oSpellTargetUnit(unit)
		if targeting and pend.name and not SpellIsTargeting() then Pick(unit) end
		return a, b
	end

	local oTargetUnit = G.TargetUnit
	G.TargetUnit = function(unit)
		if pend.name and SpellIsTargeting() then Pick(unit) end
		return oTargetUnit(unit)
	end

	local oSpellStopTargeting = G.SpellStopTargeting
	G.SpellStopTargeting = function()
		local a, b = oSpellStopTargeting()
		pend.name, pend.target = nil, nil
		return a, b
	end

	-- a click into the world while a heal waits for its target (also on a corpse, by its tooltip)
	local oMouseDown = WorldFrame:GetScript("OnMouseDown")
	WorldFrame:SetScript("OnMouseDown", function(a1, a2, a3)
		if pend.name and SpellIsTargeting() then
			local unit = "mouseover"
			local line = GameTooltipTextLeft1
			if line and line:IsVisible() and line:GetText() then
				local _, _, who = string.find(line:GetText(), "^Corpse of (.+)$")
				if who then unit = UnitFor(who) or unit end
			end
			if UnitExists(unit) then Pick(unit) end
		end
		if oMouseDown then return oMouseDown(a1, a2, a3) end
	end)
end

function H:SPELLCAST_START(name, ms)
	if not pend.name or pend.name ~= name or not pend.target then
		pend.name, pend.target = nil, nil
		return
	end
	local key = name .. "|" .. pend.rank
	cast = {name = name, key = key, target = pend.target}
	last.name, last.key = name, key
	pend.name, pend.target = nil, nil
	if not self:On() then return end
	if DIRECT[name] then
		local size = Size(cache, key)
		if not size then return end
		if name == GROUP then
			local list = UnitName("player") .. "/"
			local i
			for i = 1, 4 do
				if UnitExists("party" .. i) and CheckInteractDistance("party" .. i, 4) then list = list .. UnitName("party" .. i) .. "/" end
			end
			cast.kind = "group"
			SendHC("GrpHeal/" .. size .. "/" .. ms .. "/" .. list)
		else
			cast.kind = "heal"
			SendHC("Heal/" .. cast.target .. "/" .. size .. "/" .. ms .. "/")
		end
	elseif RES[name] then
		cast.kind = "res"
		SendHC("Resurrection/" .. cast.target .. "/start/")
	end
end

function H:SPELLCAST_DELAYED(ms)
	if not cast or not self:On() then return end
	if cast.kind == "group" then SendHC("GrpHealdelay/" .. ms .. "/")
	elseif cast.kind == "heal" then SendHC("Healdelay/" .. ms .. "/") end
end

function H:Failed112()
	failedAt = GetTime()
	pend.name, pend.target = nil, nil
	self:Stop112()
end

function H:Stop112()
	if cast and self:On() then
		if cast.kind == "group" then SendHC("GrpHealstop")
		elseif cast.kind == "heal" then SendHC("Healstop")
		elseif cast.kind == "res" then SendHC("Resurrection/stop/") end
	end
	cast = nil
	if self:IsEventScheduled("BigWigsHealSenderRegrowth") then self:CancelScheduledEvent("BigWigsHealSenderRegrowth") end
end

-- the cast went off. Instant HoTs start no cast, so their target is still in pend.
function H:SPELLCAST_STOP()
	local name, target = cast and cast.name, cast and cast.target
	if not cast and pend.name and HOT[pend.name] and pend.name ~= REGROWTH then
		name, target = pend.name, pend.target
		last.name, last.key = name, name .. "|" .. pend.rank
	end
	pend.name, pend.target = nil, nil
	cast = nil
	if not name or not target or not self:On() or not HOT[name] or not UnitFor(target) then return end
	if name == REGROWTH then
		-- the HoT part starts after the direct heal (HealComm-1.0.lua TriggerRegrowthHot, 0.3 s)
		self:ScheduleEvent("BigWigsHealSenderRegrowth", function() SendHC("Regr/" .. target .. "/" .. HOT[REGROWTH].dur .. "/") end, 0.3)
	else
		SendHC(HOT[name].word .. "/" .. target .. "/" .. self:HotDuration(name) .. "/")
	end
end

-- Renew and Rejuvenation last 3 s longer with the set bonus (pfUI libs\libpredict.lua: 5 items with the Renew line,
-- 8 with the Rejuvenation line)
local SETLINE = {
	[BS["Renew"]] = {"Increases the duration of your Renew spell by 3 sec.", 5},
	[BS["Rejuvenation"]] = {"Increases the duration of your Rejuvenation spell by 3 sec.", 8},
}
function H:HotDuration(name)
	local s = SETLINE[name]
	local d = HOT[name].dur
	if not s or not tip then return d end
	local n, slot, i = 0
	for slot = 1, 10 do
		tip:ClearLines()
		tip:SetInventoryItem("player", slot)
		for i = 1, tip:NumLines() or 0 do
			local line = getglobal("BigWigsK5HealTipTextLeft" .. i)
			local t = line and line:GetText()
			if t and string.find(t, s[1], 1, true) then n = n + 1 break end
		end
	end
	if n >= s[2] then return d + 3 end
	return d
end

-- "Your %s heals %s for %d." and the other three, as patterns with the fields in order
local function Pattern(fmt)
	if not fmt then return nil end
	local p = string.gsub(fmt, "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	p = string.gsub(p, "%%s", "(.+)")
	p = string.gsub(p, "%%d", "(%%d+)")
	return "^" .. p .. "$"
end

function H:CHAT_MSG_SPELL_SELF_BUFF(msg)
	if not msg or not last.name then return end
	local P = self.patterns
	if not P then
		P = {
			{Pattern(HEALEDCRITSELFOTHER), 1, 3, true}, {Pattern(HEALEDCRITSELFSELF), 1, 2, true},
			{Pattern(HEALEDSELFOTHER), 1, 3}, {Pattern(HEALEDSELFSELF), 1, 2},
		}
		self.patterns = P
	end
	local i, p
	for i, p in ipairs(P) do
		if p[1] then
			local _, _, a, b, c = string.find(msg, p[1])
			if a then
				local f = {a, b, c}
				if f[p[2]] == last.name then Learn(cache, last.key, f[p[3]], p[4]) end
				return
			end
		end
	end
end

------------------------------
--  1.14.2: casts by events --
------------------------------

local sent      -- UNIT_SPELLCAST_SENT: {id, name, target}
local live      -- the cast in progress: {id, name, target, unit, kind, start, finish, done}
local playerGUID

function H:Enable114()
	playerGUID = UnitGUID("player")
	self:RegisterEvent("UNIT_SPELLCAST_SENT")
	self:RegisterEvent("UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_DELAYED")
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
	self:RegisterEvent("UNIT_SPELLCAST_STOP")
end

function H:UNIT_SPELLCAST_SENT(unit, target, castGUID, id)
	if unit ~= "player" then return end
	local name = GetSpellInfo(id)
	if not Wanted(name) then return end
	if not target or target == "" then target = UnitName("player") end
	sent = {id = id, name = name, target = Bare(target)}
end

-- the targets of a heal in the LHC40 format, "a,b,c", and in the HealComm format, "a/b/c/"
local function Targets(c)
	if c.name ~= GROUP then return Short(UnitGUID(c.unit)), c.target .. "/" end
	local g, n = Short(playerGUID), UnitName("player") .. "/"
	local i
	for i = 1, 4 do
		local u = "party" .. i
		if UnitExists(u) and CheckInteractDistance(u, 4) then
			local s = Short(UnitGUID(u))
			if s then g = g .. "," .. s end
			n = n .. UnitName(u) .. "/"
		end
	end
	return g, n
end

function H:UNIT_SPELLCAST_START(unit, castGUID, id)
	if unit ~= "player" then return end
	if not sent or sent.id ~= id then sent = nil return end
	local c = sent
	sent = nil
	c.unit = UnitFor(c.target)
	if not c.unit then return end
	live = c
	if not self:On() then return end
	local _, _, _, start, finish = CastingInfo()
	if not start or not finish then return end
	c.start, c.finish = start, finish
	if DIRECT[c.name] then
		local size = Size(cache, id)
		if not size then return end
		local g, n = Targets(c)
		c.kind = c.name == GROUP and "group" or "heal"
		if g then SendLHC(string.format("D:%.3f:%d:%d:%s", (finish - start) / 1000, id, size, g)) end
		if c.kind == "group" then SendHC("GrpHeal/" .. size .. "/" .. (finish - start) .. "/" .. n)
		else SendHC("Heal/" .. c.target .. "/" .. size .. "/" .. (finish - start) .. "/") end
	elseif RES[c.name] then
		c.kind = "res"
		SendHC("Resurrection/" .. c.target .. "/start/")
	end
end

function H:UNIT_SPELLCAST_DELAYED(unit, castGUID, id)
	if unit ~= "player" or not live or live.id ~= id or not live.kind or not self:On() then return end
	local _, _, _, start, finish = CastingInfo()
	if not start or not finish or not live.finish then return end
	local delay = finish - live.finish
	live.start, live.finish = start, finish
	if live.kind == "res" then return end
	local now = GetTime()
	SendLHC(string.format("F::%d:%.3f:%.3f", id, start / 1000 - now, finish / 1000 - now))
	if delay > 0 then
		if live.kind == "group" then SendHC("GrpHealdelay/" .. delay .. "/") else SendHC("Healdelay/" .. delay .. "/") end
	end
end

-- [spell name] = spell ID (rank) of the own last cast of it. The 1.14.2 combat log hands addons spell id 0, so the
-- own heals in it are matched to this by name (UNIT_SPELLCAST_SUCCEEDED has the real ID).
local ownId = {}

function H:UNIT_SPELLCAST_SUCCEEDED(unit, castGUID, id)
	if unit ~= "player" then return end
	local name = id and GetSpellInfo(id)
	if name then ownId[name] = id end
	if live and live.id == id then
		live.done = true
		if (live.kind == "heal" or live.kind == "group") and self:On() then SendLHC(string.format("S::%d:0", id)) end
	end
end

function H:UNIT_SPELLCAST_STOP(unit, castGUID, id)
	if unit ~= "player" or not live or live.id ~= id then return end
	local c = live
	live = nil
	if c.done or not c.kind or not self:On() then return end
	if c.kind == "res" then
		SendHC("Resurrection/stop/")
		return
	end
	SendLHC(string.format("S::%d:1", id))
	if c.kind == "group" then SendHC("GrpHealstop") else SendHC("Healstop") end
end

-- the HoT of this name that the caster with this GUID put on a unit: its spell ID (rank) and duration
-- (UnitAura: 5 duration, 7 source, 10 spell ID). LibHealComm-4.0 reads the rank the same way (unitHasAura), since the
-- 1.14.2 combat log hands addons spell id 0.
local function AuraOf(unit, spell, guid)
	local i = 1
	local name, _, _, _, duration, _, source, _, _, id = UnitAura(unit, i, "HELPFUL")
	while name do
		if name == spell and source and UnitGUID(source) == guid then return id, duration end
		i = i + 1
		name, _, _, _, duration, _, source, _, _, id = UnitAura(unit, i, "HELPFUL")
	end
	return nil
end
local ownHot = {} -- ["spell name|target GUID"] = spell ID of the own HoT on it, for its SPELL_AURA_REMOVED

function H:COMBAT_LOG_EVENT_UNFILTERED()
	local _, sub, _, sGUID, sName, _, _, dGUID, dName, _, _, _, name, _, amount, _, _, crit = CombatLogGetCurrentEventInfo()
	if not name then return end
	if sGUID ~= playerGUID then
		self:RelayLog(sub, sGUID, sName, dGUID, dName, name, amount)
		return
	end
	if not healer then return end
	if sub == "SPELL_HEAL" then
		if DIRECT[name] then Learn(cache, ownId[name], amount, crit) end
		return
	end
	if not HOT[name] then return end
	local who = Bare(dName)
	local unit = UnitFor(who)
	local hotKey = name .. "|" .. (dGUID or "")
	local id, dur
	if unit then id, dur = AuraOf(unit, name, playerGUID) end
	if sub == "SPELL_PERIODIC_HEAL" then
		Learn(ticks, id or ownHot[hotKey], amount, crit)
		return
	end
	if sub ~= "SPELL_AURA_APPLIED" and sub ~= "SPELL_AURA_REFRESH" and sub ~= "SPELL_AURA_REMOVED" then return end
	if sub == "SPELL_AURA_REMOVED" then
		id = ownHot[hotKey]
		ownHot[hotKey] = nil
	else
		id = id or ownId[name]
		ownHot[hotKey] = id
	end
	if not id or not self:On() then return end
	local short = Short(dGUID)
	if not unit or not short then return end
	if sub == "SPELL_AURA_REMOVED" then
		SendLHC(string.format("HS::%d::%s", id, short))
		return
	end
	if not dur or dur <= 0 then dur = HOT[name].dur end
	dur = math.floor(dur + 0.5)
	-- HoT ticks every 3 s (LibHealComm-4.0.lua hotData Renew/Rejuvenation/Regrowth interval = 3)
	local size = Size(ticks, id)
	if size then SendLHC(string.format("H:%d:%d:%d::%d:%s", math.floor(dur / 3), id, size, 3, short)) end
	SendHC(HOT[name].word .. "/" .. who .. "/" .. dur .. "/")
end

------------------------------
-- Relaying 1.12.1 heals    --
------------------------------
-- 1.14.2 frames read only LHC40, so a 1.12.1 healer's "HealComm" heals (Luna, pfUI or Big Wigs on 1.12.1) are not
-- shown there. Every Big Wigs on 1.14.2 reads them and:
--   * puts them into its own LibHealComm-4.0, under the real healer's name, by handing the library the LHC40 message
--     that healer would send (LibHealComm-4.0.lua HealComm:CHAT_MSG_ADDON takes the caster from the sender name).
--     Nothing is sent for this.
--   * one of them, the relayer, also sends them as LHC40 for 1.14.2 players without Big Wigs. LibHealComm-4.0 files a
--     message under its sender, so those players see the heal under the relayer's name (LibHealComm-4.0.lua
--     CHAT_MSG_ADDON). The relayer is the 1.14.2 Big Wigs group member with the lowest GUID; when it leaves, the next
--     one takes over by the same rule.
--   * a Big Wigs that gets the relayer's copy takes that copy out of its own library again, so it counts each heal once.
-- LibHealComm-4.0 keeps one heal per caster and spell name (parseDirectHeal wipes the old one), so the relayer sends each
-- 1.12.1 healer's heal under a spell of its own: a heal of a class the relayer is not, which it cannot cast itself.
-- HoTs: the 1.12.1 message has only the duration (HealComm-1.0.lua SPELLCAST_STOP "Renew/<target>/<dur>/"). The tick is
-- measured from the combat log (that healer's SPELL_PERIODIC_HEAL), and the remaining ticks go into the own library
-- under the healer's name. They are not relayed: LibHealComm-4.0 drops a HoT unless the target has that aura from the
-- message's sender (findAura in parseHotHeal), and the relayer is never that sender.
-- Players who already send LHC40 are not relayed: 1.14.2 Big Wigs users (they say so on BWK5Heal) and anyone seen
-- sending LHC40. Nothing is relayed in a battleground (no LHC40 channel there, see Channel above).

local K5P = "BWK5Heal"
-- the relayer's spells: the vanilla heals LibHealComm-4.0 names by these IDs (LibHealComm-4.0.lua GetSpellInfo calls),
-- each with its class. Regrowth, Rejuvenation, Renew and Tranquility are left out (HoTs; LibHealComm-4.0 ticks
-- Tranquility every 2 s).
local SLOTS = {
	{2050, "PRIEST"}, {2054, "PRIEST"}, {2060, "PRIEST"}, {2061, "PRIEST"}, {596, "PRIEST"},
	{635, "PALADIN"}, {19750, "PALADIN"}, {331, "SHAMAN"}, {8004, "SHAMAN"}, {1064, "SHAMAN"}, {5185, "DRUID"},
}
local SLOTCLASS = {}
do local i, s for i, s in ipairs(SLOTS) do SLOTCLASS[s[1]] = s[2] end end
-- the spell a 1.12.1 heal goes under in the own library (the message does not name the spell): the class's main heal;
-- Prayer of Healing for a group heal
local OWN = {PRIEST = 2054, PALADIN = 635, SHAMAN = 331, DRUID = 5185}
local GROUPID = 596
local WORD = {Renew = BS["Renew"], Reju = BS["Rejuvenation"], Regr = BS["Regrowth"]}

local k5 = {}        -- [name] = time from which that 1.14.2 Big Wigs member may be the relayer
local lhcFrom = {}   -- [name] = true: sends LHC40
local readyAt        -- time from which this client may be the relayer
local grouped
local casts = {}     -- [healer] = {id, slot, start, finish, targets}: the 1.12.1 heal in progress
local slotUsed = {}  -- [slot spell ID] = healer
local hotTick = {}   -- ["guid:spellID"] = last tick size of that 1.12.1 healer's HoT
local waiting = {}   -- ["guid|spell name|target guid"] = {who, finish}: a HoT that waits for its tick size
local hots = {}      -- the same keys: HoTs put into the own library
local lib            -- LibHealComm-4.0 of this client, once seen

-- this client's LibHealComm-4.0; takes the relayer's copies out of it (once registered)
local function Lib()
	if lib or type(LibStub) ~= "table" then return lib end
	lib = LibStub("LibHealComm-4.0", true)
	if lib then lib.RegisterCallback(H, "HealComm_HealStarted", function(ev, caster, id, kind) H:RelayCopy(caster, id, kind) end) end
	return lib
end

-- the class of the 1.14.2 Big Wigs member with this GUID
local function K5Class(guid)
	local name
	for name in pairs(k5) do
		local u = UnitFor(name)
		if u and UnitGUID(u) == guid then
			local _, cls = UnitClass(u)
			return cls
		end
	end
	return nil
end

-- a relayer's copy of a 1.12.1 heal reached this library: this client has the heal under the healer's own name
function H:RelayCopy(caster, id, kind)
	if not lib or kind ~= lib.DIRECT_HEALS or not SLOTCLASS[id] then return end
	local cls = K5Class(caster)
	if cls and SLOTCLASS[id] ~= cls then lib.parseHealEnd(caster, nil, "name", id, false) end
end

-- hand the own library the LHC40 message the 1.12.1 healer would send
local function Inject(who, text)
	local ch = Channel()
	if Lib() and ch then lib:CHAT_MSG_ADDON(LHC, text, ch, who) end
end

-- the relayer's LHC40 message (ChatThrottleLib when loaded, as LibHealComm-4.0 sendMessage does)
local function SendRelay(text)
	local ch = Channel()
	if not ch or string.len(text) > 240 then return end
	if type(ChatThrottleLib) == "table" and ChatThrottleLib.SendAddonMessage then
		ChatThrottleLib:SendAddonMessage("ALERT", LHC, text, ch)
	else
		Compat:SendAddonMessage(LHC, text, ch)
	end
end

local function Hello(kind)
	local ch = Channel()
	if ch then Compat:SendAddonMessage(K5P, kind, ch) end
end

-- the relayer: lowest GUID among the 1.14.2 Big Wigs members that may relay
function H:Relayer()
	local now = GetTime()
	local best, bestGUID
	if readyAt and now >= readyAt then best, bestGUID = UnitName("player"), playerGUID end
	local name, at
	for name, at in pairs(k5) do
		local u = UnitFor(name)
		local g = u and UnitGUID(u)
		if g and now >= at and (not bestGUID or g < bestGUID) then best, bestGUID = name, g end
	end
	return best
end

function H:EnableRelay()
	playerGUID = UnitGUID("player")
	Compat:RegisterAddonPrefix(HC)
	Compat:RegisterAddonPrefix(LHC)
	Compat:RegisterAddonPrefix(K5P)
	self:RegisterEvent("CHAT_MSG_ADDON")
	self:RegisterEvent("GROUP_ROSTER_UPDATE")
	self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	Lib()
	self:GROUP_ROSTER_UPDATE()
end

-- joining a group: say so, and wait 2 s for the others' answers before relaying
function H:GROUP_ROSTER_UPDATE()
	Lib()
	local now = Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0
	if now and not grouped then
		readyAt = GetTime() + 2
		Hello("Q")
	elseif not now then
		readyAt = nil
		local k
		for k in pairs(k5) do k5[k] = nil end
	end
	grouped = now
end

function H:CHAT_MSG_ADDON(prefix, text, channel, sender)
	local who = Bare(sender)
	if not who or who == UnitName("player") then return end
	if prefix == LHC then
		lhcFrom[who] = true
	elseif prefix == K5P then
		if text == "Q" then
			-- a new member: it may relay 2 s from now, like it waits itself; answer once
			k5[who] = GetTime() + 2
			self:ScheduleEvent("BigWigsHealSenderHello", Hello, 1, "A")
		elseif text == "A" then
			k5[who] = GetTime()
		end
	elseif prefix == HC then
		self:Relay112(who, text)
	end
end

local function Split(text)
	local out, pos = {}, 1
	while true do
		local a = string.find(text, "/", pos, true)
		if not a then
			if pos <= string.len(text) then table.insert(out, string.sub(text, pos)) end
			return out
		end
		table.insert(out, string.sub(text, pos, a - 1))
		pos = a + 1
	end
end

-- "Heal/<target>/<amount>/<ms>/", "GrpHeal/<amount>/<ms>/<t1>/<t2>/...", "Healdelay/<ms>/", "Healstop", the GrpHeal
-- forms, and "Renew|Reju|Regr/<target>/<duration>/" (HealComm-1.0.lua CHAT_MSG_ADDON)
function H:Relay112(who, text)
	-- for 2 s after joining, this client does not know the other Big Wigs members yet; it would count the relayer's copy too
	if not readyAt or GetTime() < readyAt then return end
	if k5[who] or lhcFrom[who] or not Channel() then return end
	local unit = UnitFor(who)
	local guid = unit and UnitGUID(unit)
	if not guid then return end
	local f = Split(text)
	local cmd = f[1]
	if cmd == "Heal" then
		self:RelayStart(who, unit, tonumber(f[3]), tonumber(f[4]), {f[2]}, false)
	elseif cmd == "GrpHeal" then
		local list, i = {}
		for i = 4, table.getn(f) do if f[i] ~= "" then table.insert(list, f[i]) end end
		self:RelayStart(who, unit, tonumber(f[2]), tonumber(f[3]), list, true)
	elseif cmd == "Healdelay" or cmd == "GrpHealdelay" then
		self:RelayDelay(who, tonumber(f[2]))
	elseif cmd == "Healstop" or cmd == "GrpHealstop" then
		self:RelayEnd(who, 1)
	elseif WORD[cmd] then
		self:RelayHot(who, guid, WORD[cmd], f[2], tonumber(f[3]))
	end
end

function H:RelayStart(who, unit, amount, ms, names, group)
	if not amount or not ms or amount <= 0 then return end
	amount = math.floor(amount)
	local list, i, n = ""
	for i, n in ipairs(names) do
		local u = UnitFor(n)
		local s = u and Short(UnitGUID(u))
		if s then list = list == "" and s or (list .. "," .. s) end
	end
	if list == "" then return end
	if casts[who] then self:RelayEnd(who, 0) end
	local _, cls = UnitClass(unit)
	local now = GetTime()
	local c = {id = group and GROUPID or OWN[cls] or OWN.PRIEST, start = now, finish = now + ms / 1000, targets = list}
	casts[who] = c
	Inject(who, string.format("D:%.3f:%d:%d:%s", ms / 1000, c.id, amount, list))
	if self:Relayer() == UnitName("player") then
		local _, mine = UnitClass("player")
		local s
		for i, s in ipairs(SLOTS) do
			if s[2] ~= mine and not slotUsed[s[1]] then c.slot = s[1] break end
		end
		if c.slot then
			slotUsed[c.slot] = who
			SendRelay(string.format("D:%.3f:%d:%d:%s", ms / 1000, c.slot, amount, list))
		end
	end
	-- HealComm-1.0 sends nothing when a heal lands; it ends at its cast time (HealComm-1.0.lua startHeal)
	self:ScheduleEvent("BigWigsHealSenderRelay" .. who, self.RelayEnd, ms / 1000, self, who, 0)
end

function H:RelayDelay(who, ms)
	local c = casts[who]
	if not c or not ms then return end
	c.finish = c.finish + ms / 1000
	local now = GetTime()
	Inject(who, string.format("F::%d:%.3f:%.3f", c.id, c.start - now, c.finish - now))
	if c.slot then SendRelay(string.format("F::%d:%.3f:%.3f", c.slot, c.start - now, c.finish - now)) end
	self:ScheduleEvent("BigWigsHealSenderRelay" .. who, self.RelayEnd, c.finish - now, self, who, 0)
end

-- the heal landed (0) or was stopped (1)
function H:RelayEnd(who, stopped)
	local c = casts[who]
	if not c then return end
	casts[who] = nil
	if self:IsEventScheduled("BigWigsHealSenderRelay" .. who) then self:CancelScheduledEvent("BigWigsHealSenderRelay" .. who) end
	Inject(who, "S::" .. c.id .. ":" .. stopped)
	if c.slot then
		slotUsed[c.slot] = nil
		SendRelay("S::" .. c.slot .. ":" .. stopped)
	end
end

-- a 1.12.1 HoT went on: put its ticks into the own library once the tick size is known
function H:RelayHot(who, guid, spell, target, dur)
	if not dur or dur <= 0 or not Lib() then return end
	local unit = UnitFor(target)
	local tguid = unit and UnitGUID(unit)
	local short = Short(tguid)
	if not short then return end
	-- the aura's rank: LibHealComm-4.0 needs the spell ID of the aura that this healer put on the target (findAura)
	local id = AuraOf(unit, spell, guid)
	local key = guid .. "|" .. spell .. "|" .. tguid
	local tick = id and hotTick[guid .. ":" .. id]
	if tick then
		waiting[key] = nil
		hots[key] = id
		Inject(who, string.format("H:%d:%d:%d::%d:%s", math.floor(dur / 3), id, tick, 3, short))
	else
		waiting[key] = {who = who, finish = GetTime() + dur}
	end
end

-- the combat log of other players: tick sizes, the first tick of a waiting HoT, a HoT that ended early
-- (the combat log has spell id 0 on 1.14.2: the rank is the spell ID of that healer's aura on the target)
function H:RelayLog(sub, sGUID, sName, dGUID, dName, name, amount)
	if not HOT[name] or not sGUID then return end
	local key = sGUID .. "|" .. name .. "|" .. (dGUID or "")
	if sub == "SPELL_PERIODIC_HEAL" then
		local unit = dName and UnitFor(Bare(dName))
		local id = unit and AuraOf(unit, name, sGUID)
		if not id then return end
		if amount and amount > 0 then hotTick[sGUID .. ":" .. id] = amount end
		local w = waiting[key]
		if w then
			waiting[key] = nil
			-- after the library has counted this tick (it reads the same event)
			self:ScheduleEvent("BigWigsHealSenderHot" .. key, self.RelayTicks, 0.1, self, key, w.who, sGUID, id, w.finish, dGUID)
		end
	elseif sub == "SPELL_AURA_REMOVED" then
		waiting[key] = nil
		local hid = hots[key]
		if hid then
			hots[key] = nil
			local short = Short(dGUID)
			if short and sName then Inject(Bare(sName), string.format("HS::%d::%s", hid, short)) end
		end
	end
end

function H:RelayTicks(key, who, guid, id, finish, dGUID)
	local left = math.floor((finish - GetTime()) / 3 + 0.5)
	local tick = hotTick[guid .. ":" .. id]
	local short = Short(dGUID)
	if left < 1 or not tick or not short then return end
	hots[key] = id
	Inject(who, string.format("H:%d:%d:%d::%d:%s", left, id, tick, 3, short))
end
