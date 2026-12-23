-- Bigwigs-k5 combat event translator (1.14.2 client only).
-- 1.14.2 has no CHAT_MSG_SPELL_* / CHAT_MSG_COMBAT_* events; it has COMBAT_LOG_EVENT_UNFILTERED.
-- This file rebuilds the 1.12.1 English combat text from the 1.14.2 combat log fields and hands it
-- to the AceEvent-2.0 handlers that the raid modules registered for the old event names.
-- On the 1.12.1 client this file does nothing.
-- Text templates: copied from the 1.12.1 FrameXML\GlobalStrings.lua (enUS).
-- Field order: 1.14.2 Blizzard_CombatLog\blizzard_combatlog.lua (CombatLog_OnEvent).
-- Lua 5.0 syntax only (no "...", no "#", no "%" operator).

local Compat = BigWigsK5Compat
if not Compat or Compat.isVanilla or not Compat.hasCombatLog then
	return
end

local AceEvent = AceLibrary("AceEvent-2.0")
local _G = getfenv(0)
local band = bit.band
local format = string.format
local sfind = string.find
local ssub = string.sub

-- Old event names the addon registers (grep of Bigwigs-k5, 2026-12-08). None exist on 1.14.2.
local translatedEvents = {}
local function Old(name)
	local full = "CHAT_MSG_" .. name
	translatedEvents[full] = true
	return full
end

-- Keep AceEvent-2.0 from registering the old names with the 1.14.2 client.
-- The frame survives AceEvent-2.0 upgrades (AceEvent-2.0.lua: self.frame = oldLib.frame).
local aceFrame = AceEvent.frame
local origRegister = aceFrame.RegisterEvent
local origUnregister = aceFrame.UnregisterEvent
aceFrame.RegisterEvent = function(frame, event)
	if translatedEvents[event] then return end
	return origRegister(frame, event)
end
aceFrame.UnregisterEvent = function(frame, event)
	if translatedEvents[event] then return end
	return origUnregister(frame, event)
end

-- 1.12.1 GlobalStrings.lua templates (line numbers from the 1.12.1 file).
local T = {
	AURAADDEDOTHERHARMFUL = "%s is afflicted by %s.", -- 99
	AURAADDEDOTHERHELPFUL = "%s gains %s.", -- 100
	AURAADDEDSELFHARMFUL = "You are afflicted by %s.", -- 101
	AURAADDEDSELFHELPFUL = "You gain %s.", -- 102
	AURAAPPLICATIONADDEDOTHERHARMFUL = "%s is afflicted by %s (%d).", -- 103
	AURAAPPLICATIONADDEDOTHERHELPFUL = "%s gains %s (%d).", -- 104
	AURAAPPLICATIONADDEDSELFHARMFUL = "You are afflicted by %s (%d).", -- 105
	AURAAPPLICATIONADDEDSELFHELPFUL = "You gain %s (%d).", -- 106
	AURAREMOVEDOTHER = "%s fades from %s.", -- 111
	AURAREMOVEDSELF = "%s fades from you.", -- 112
	COMBATHITCRITOTHEROTHER = "%s crits %s for %d.", -- 770
	COMBATHITCRITOTHERSELF = "%s crits you for %d.", -- 771
	COMBATHITCRITSELFOTHER = "You crit %s for %d.", -- 775
	COMBATHITOTHEROTHER = "%s hits %s for %d.", -- 776
	COMBATHITOTHERSELF = "%s hits you for %d.", -- 777
	COMBATHITSELFOTHER = "You hit %s for %d.", -- 781
	DAMAGESHIELDOTHEROTHER = "%s reflects %d %s damage to %s.", -- 883
	DAMAGESHIELDOTHERSELF = "%s reflects %d %s damage to you.", -- 884
	DAMAGESHIELDSELFOTHER = "You reflect %d %s damage to %s.", -- 885
	IMMUNEOTHEROTHER = "%s hits %s, who is  immune.", -- 2311 (two spaces in the original)
	IMMUNEOTHERSELF = "%s hits you, but you are immune.", -- 2312
	IMMUNESELFOTHER = "You hit %s, who is immune.", -- 2313
	MISSEDOTHEROTHER = "%s misses %s.", -- 2696
	MISSEDOTHERSELF = "%s misses you.", -- 2697
	MISSEDSELFOTHER = "You miss %s.", -- 2698
	PERIODICAURADAMAGEOTHEROTHER = "%s suffers %d %s damage from %s's %s.", -- 2999
	PERIODICAURADAMAGEOTHERSELF = "You suffer %d %s damage from %s's %s.", -- 3000
	PERIODICAURADAMAGESELFOTHER = "%s suffers %d %s damage from your %s.", -- 3001
	PERIODICAURADAMAGESELFSELF = "You suffer %d %s damage from your %s.", -- 3002
	PERIODICAURAHEALOTHEROTHER = "%s gains %d health from %s's %s.", -- 3003
	PERIODICAURAHEALOTHERSELF = "You gain %d health from %s's %s.", -- 3004
	PERIODICAURAHEALSELFOTHER = "%s gains %d health from your %s.", -- 3005
	SPELLLOGABSORBOTHEROTHER = "%s's %s is absorbed by %s.", -- 3864
	SPELLLOGABSORBOTHERSELF = "You absorb %s's %s.", -- 3865
	SPELLLOGABSORBSELFOTHER = "Your %s is absorbed by %s.", -- 3866
	HEALEDCRITSELFOTHER = "Your %s critically heals %s for %d.",
	HEALEDCRITSELFSELF = "Your %s critically heals you for %d.",
	HEALEDSELFOTHER = "Your %s heals %s for %d.",
	HEALEDSELFSELF = "Your %s heals you for %d.",
	POWERGAINSELFSELF = "You gain %d %s from %s.",
	PERIODICAURAHEALSELFSELF = "You gain %d health from %s.", -- 3006
	SPELLBLOCKEDOTHEROTHER = "%s's %s was blocked by %s.", -- 3815
	SPELLBLOCKEDOTHERSELF = "%s's %s was blocked.", -- 3816
	SPELLBLOCKEDSELFOTHER = "Your %s was blocked by %s.", -- 3817
	SPELLCASTGOOTHER = "%s casts %s.", -- 3821
	SPELLCASTGOOTHERTARGETTED = "%s casts %s on %s.", -- 3822
	SPELLCASTGOSELF = "You cast %s.", -- 3823
	SPELLCASTGOSELFTARGETTED = "You cast %s on %s.", -- 3824
	SPELLCASTOTHERSTART = "%s begins to cast %s.", -- 3825
	SPELLCASTSELFSTART = "You begin to cast %s.", -- 3826
	SPELLDEFLECTEDOTHEROTHER = "%s's %s was deflected by %s.", -- 3827
	SPELLDEFLECTEDOTHERSELF = "%s's %s was deflected.", -- 3828
	SPELLDEFLECTEDSELFOTHER = "Your %s was deflected by %s.", -- 3829
	SPELLDODGEDOTHEROTHER = "%s's %s was dodged by %s.", -- 3833
	SPELLDODGEDOTHERSELF = "%s's %s was dodged.", -- 3834
	SPELLDODGEDSELFOTHER = "Your %s was dodged by %s.", -- 3835
	SPELLEVADEDOTHEROTHER = "%s's %s was evaded by %s.", -- 3843
	SPELLEVADEDOTHERSELF = "%s's %s was evaded.", -- 3844
	SPELLEVADEDSELFOTHER = "Your %s was evaded by %s.", -- 3845
	SPELLFAILCASTSELF = "You fail to cast %s: %s.", -- 3852
	SPELLIMMUNEOTHEROTHER = "%s's %s fails. %s is immune.", -- 3857
	SPELLIMMUNEOTHERSELF = "%s's %s failed. You are immune.", -- 3858
	SPELLIMMUNESELFOTHER = "Your %s failed. %s is immune.", -- 3859
	SPELLLOGCRITOTHEROTHER = "%s's %s crits %s for %d.", -- 3868
	SPELLLOGCRITOTHERSELF = "%s's %s crits you for %d.", -- 3869
	SPELLLOGCRITSCHOOLOTHEROTHER = "%s's %s crits %s for %d %s damage.", -- 3870
	SPELLLOGCRITSCHOOLOTHERSELF = "%s's %s crits you for %d %s damage.", -- 3871
	SPELLLOGCRITSCHOOLSELFOTHER = "Your %s crits %s for %d %s damage.", -- 3872
	SPELLLOGCRITSELFOTHER = "Your %s crits %s for %d.", -- 3874
	SPELLLOGOTHEROTHER = "%s's %s hits %s for %d.", -- 3876
	SPELLLOGOTHERSELF = "%s's %s hits you for %d.", -- 3877
	SPELLLOGSCHOOLOTHEROTHER = "%s's %s hits %s for %d %s damage.", -- 3878
	SPELLLOGSCHOOLOTHERSELF = "%s's %s hits you for %d %s damage.", -- 3879
	SPELLLOGSCHOOLSELFOTHER = "Your %s hits %s for %d %s damage.", -- 3880
	SPELLLOGSELFOTHER = "Your %s hits %s for %d.", -- 3882
	SPELLMISSOTHEROTHER = "%s's %s missed %s.", -- 3884
	SPELLMISSOTHERSELF = "%s's %s misses you.", -- 3885
	SPELLMISSSELFOTHER = "Your %s missed %s.", -- 3886
	SPELLPARRIEDOTHEROTHER = "%s's %s was parried by %s.", -- 3888
	SPELLPARRIEDOTHERSELF = "%s's %s was parried.", -- 3889
	SPELLPARRIEDSELFOTHER = "Your %s is parried by %s.", -- 3890
	SPELLREFLECTOTHEROTHER = "%s's %s is reflected back by %s.", -- 3905
	SPELLREFLECTOTHERSELF = "You reflect %s's %s.", -- 3906
	SPELLREFLECTSELFOTHER = "Your %s is reflected back by %s.", -- 3907
	SPELLRESISTOTHEROTHER = "%s's %s was resisted by %s.", -- 3909
	SPELLRESISTOTHERSELF = "%s's %s was resisted.", -- 3910
	SPELLRESISTSELFOTHER = "Your %s was resisted by %s.", -- 3911
	UNITDIESOTHER = "%s dies.", -- 4423
	UNITDIESSELF = "You die.", -- 4424
	VSABSORBOTHEROTHER = "%s attacks. %s absorbs all the damage.", -- 5389
	VSABSORBOTHERSELF = "%s attacks. You absorb all the damage.", -- 5390
	VSABSORBSELFOTHER = "You attack. %s absorbs all the damage.", -- 5391
	VSBLOCKOTHEROTHER = "%s attacks. %s blocks.", -- 5392
	VSBLOCKOTHERSELF = "%s attacks. You block.", -- 5393
	VSBLOCKSELFOTHER = "You attack. %s blocks.", -- 5394
	VSDODGEOTHEROTHER = "%s attacks. %s dodges.", -- 5398
	VSDODGEOTHERSELF = "%s attacks. You dodge.", -- 5399
	VSDODGESELFOTHER = "You attack. %s dodges.", -- 5400
	VSEVADEOTHEROTHER = "%s attacks. %s evades.", -- 5413
	VSEVADEOTHERSELF = "%s attacks. You evade.", -- 5414
	VSEVADESELFOTHER = "You attack. %s evades.", -- 5415
	VSIMMUNEOTHEROTHER = "%s attacks but %s is immune.", -- 5416
	VSIMMUNEOTHERSELF = "%s attacks but you are immune.", -- 5417
	VSIMMUNESELFOTHER = "You attack but %s is immune.", -- 5418
	VSPARRYOTHEROTHER = "%s attacks. %s parries.", -- 5419
	VSPARRYOTHERSELF = "%s attacks. You parry.", -- 5420
	VSPARRYSELFOTHER = "You attack. %s parries.", -- 5421
	VSRESISTOTHEROTHER = "%s attacks. %s resists all the damage.", -- 5422
	VSRESISTOTHERSELF = "%s attacks. You resist all the damage.", -- 5423
	VSRESISTSELFOTHER = "You attack. %s resists all the damage.", -- 5424
}

-- 1.12.1 GlobalStrings.lua SPELL_SCHOOLn_CAP (lines 4099-4111), keyed by 1.14.2 SCHOOL_MASK_* globals.
-- The 1.12.1 combat text writes the school capitalized ("hits Firelord for 917 Fire damage.",
-- "suffers 41 Physical damage from", "reflects 18 Nature damage to": L's 1.12 MC log WoWCombatLog2.zip).
local schoolNames = {}
local function School(mask, name)
	if mask then schoolNames[mask] = name end
end
School(SCHOOL_MASK_PHYSICAL, "Physical")
School(SCHOOL_MASK_HOLY, "Holy")
School(SCHOOL_MASK_FIRE, "Fire")
School(SCHOOL_MASK_NATURE, "Nature")
School(SCHOOL_MASK_FROST, "Frost")
School(SCHOOL_MASK_SHADOW, "Shadow")
School(SCHOOL_MASK_ARCANE, "Arcane")
local function SchoolName(mask)
	return schoolNames[mask] or "Physical"
end

-- Unit categories, as the 1.12.1 event names use them.
local TYPE_PLAYER = COMBATLOG_OBJECT_TYPE_PLAYER or 0
local TYPE_PET = COMBATLOG_OBJECT_TYPE_PET or 0
local AFFIL_MINE = COMBATLOG_OBJECT_AFFILIATION_MINE or 0
local AFFIL_PARTY = COMBATLOG_OBJECT_AFFILIATION_PARTY or 0
local REACT_HOSTILE = COMBATLOG_OBJECT_REACTION_HOSTILE or 0

local playerGUID
local function Category(guid, flags)
	if not playerGUID then playerGUID = UnitGUID("player") end
	if guid and guid == playerGUID then return "SELF" end
	if not flags then return "CREATURE" end
	if band(flags, TYPE_PLAYER) > 0 then
		if band(flags, AFFIL_PARTY) > 0 then return "PARTY" end
		if band(flags, REACT_HOSTILE) > 0 then return "HOSTILEPLAYER" end
		return "FRIENDLYPLAYER"
	end
	if band(flags, TYPE_PET) > 0 and band(flags, AFFIL_MINE) > 0 then return "PET" end
	return "CREATURE"
end

-- 1.12.1 shows player names without realm.
local function CleanName(name, flags)
	if not name then return "Unknown" end
	if flags and band(flags, TYPE_PLAYER) > 0 then
		local dash = sfind(name, "-", 1, true)
		if dash then return ssub(name, 1, dash - 1) end
	end
	return name
end

-- Old event name lists. The first entry is the exact 1.12.1 event; the rest are fallbacks so that a
-- handler registered only for a neighbouring event still receives the line. Each handler object is
-- called at most once per line (see Dispatch).
local SPELL_SELF = { Old("SPELL_SELF_DAMAGE"), Old("SPELL_SELF_BUFF") }
local SPELL_PET = { Old("SPELL_PET_DAMAGE"), Old("SPELL_PET_BUFF") }
local SPELL_PARTY = { Old("SPELL_PARTY_DAMAGE"), Old("SPELL_PARTY_BUFF"), Old("SPELL_FRIENDLYPLAYER_DAMAGE"), Old("SPELL_FRIENDLYPLAYER_BUFF") }
local SPELL_FRIENDLY = { Old("SPELL_FRIENDLYPLAYER_DAMAGE"), Old("SPELL_FRIENDLYPLAYER_BUFF"), Old("SPELL_PARTY_DAMAGE"), Old("SPELL_PARTY_BUFF") }
local SPELL_HOSTILEPLAYER = { Old("SPELL_HOSTILEPLAYER_DAMAGE"), Old("SPELL_HOSTILEPLAYER_BUFF") }
local CREATURE_ALL = {
	Old("SPELL_CREATURE_VS_CREATURE_DAMAGE"), Old("SPELL_CREATURE_VS_SELF_DAMAGE"), Old("SPELL_CREATURE_VS_PARTY_DAMAGE"),
	Old("SPELL_CREATURE_VS_PLAYER_DAMAGE"), Old("SPELL_CREATURE_VS_FRIENDLYPLAYER_DAMAGE"),
	Old("SPELL_CREATURE_VS_CREATURE_BUFF"), Old("SPELL_CREATURE_VS_SELF_BUFF"), Old("SPELL_CREATURE_VS_PARTY_BUFF"),
	Old("SPELL_CREATURE_VS_SELF_HITS"), Old("SPELL_CREATURE_VS_SELF_MISSES"),
	Old("SPELL_CREATURE_VS_PARTY_HITS"), Old("SPELL_CREATURE_VS_PARTY_MISSES"),
	Old("SPELL_CREATURE_VS_CREATURE_HITS"), Old("SPELL_CREATURE_VS_CREATURE_MISSES"),
}
local CREATURE_FIRST = {
	SELF = "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE",
	PARTY = "CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE",
	FRIENDLYPLAYER = "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE",
	PET = "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE",
	CREATURE = "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE",
	HOSTILEPLAYER = "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE",
}

local PERIODIC_DAMAGE_ALL = {
	Old("SPELL_PERIODIC_SELF_DAMAGE"), Old("SPELL_PERIODIC_PARTY_DAMAGE"), Old("SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE"),
	Old("SPELL_PERIODIC_HOSTILEPLAYER_DAMAGE"), Old("SPELL_PERIODIC_CREATURE_DAMAGE"), Old("SPELL_PERIODIC_OTHER_DAMAGE"),
}
local PERIODIC_BUFFS_ALL = {
	Old("SPELL_PERIODIC_SELF_BUFFS"), Old("SPELL_PERIODIC_PARTY_BUFFS"), Old("SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS"),
	Old("SPELL_PERIODIC_HOSTILEPLAYER_BUFFS"), Old("SPELL_PERIODIC_CREATURE_BUFFS"),
}
local AURA_GONE_ALL = { Old("SPELL_AURA_GONE_SELF"), Old("SPELL_AURA_GONE_PARTY"), Old("SPELL_AURA_GONE_OTHER"), Old("SPELL_BREAK_AURA") }
local AURA_GONE_FIRST = { SELF = "CHAT_MSG_SPELL_AURA_GONE_SELF", PARTY = "CHAT_MSG_SPELL_AURA_GONE_PARTY" }

local COMBAT_CREATURE_ALL = {
	Old("COMBAT_CREATURE_VS_SELF_HITS"), Old("COMBAT_CREATURE_VS_SELF_MISSES"),
	Old("COMBAT_CREATURE_VS_PARTY_HITS"), Old("COMBAT_CREATURE_VS_PARTY_MISSES"),
	Old("COMBAT_CREATURE_VS_CREATURE_HITS"), Old("COMBAT_CREATURE_VS_CREATURE_MISSES"),
}
local COMBAT_SELF = { Old("COMBAT_SELF_HITS"), Old("COMBAT_SELF_MISSES") }
local COMBAT_PET = { Old("COMBAT_PET_HITS"), Old("COMBAT_PET_MISSES") }
local COMBAT_PARTY = { Old("COMBAT_PARTY_HITS"), Old("COMBAT_PARTY_MISSES"), Old("COMBAT_FRIENDLYPLAYER_HITS"), Old("COMBAT_FRIENDLYPLAYER_MISSES") }
local COMBAT_FRIENDLY = { Old("COMBAT_FRIENDLYPLAYER_HITS"), Old("COMBAT_FRIENDLYPLAYER_MISSES"), Old("COMBAT_PARTY_HITS"), Old("COMBAT_PARTY_MISSES") }
local COMBAT_HOSTILEPLAYER = { Old("COMBAT_HOSTILEPLAYER_HITS"), Old("COMBAT_HOSTILEPLAYER_MISSES") }

local HOSTILE_DEATH = { Old("COMBAT_HOSTILE_DEATH") }
local FRIENDLY_DEATH = { Old("COMBAT_FRIENDLY_DEATH") }
local FAILED_LOCAL = { Old("SPELL_FAILED_LOCALPLAYER") }
local DAMAGESHIELD_SELF = { Old("SPELL_DAMAGESHIELDS_ON_SELF"), Old("SPELL_DAMAGESHIELDS_ON_OTHERS") }
local DAMAGESHIELD_OTHERS = { Old("SPELL_DAMAGESHIELDS_ON_OTHERS"), Old("SPELL_DAMAGESHIELDS_ON_SELF") }

-- Dispatch: call every AceEvent-2.0 handler registered for the first event of the list that the
-- handler object has, once per object. Global event/arg1 are set like the 1.12.1 client did.
local called = {}
local function CallEvent(event, text)
	local handlers = AceEvent.registry[event]
	if not handlers then return end
	for obj, method in pairs(handlers) do
		if not called[obj] then
			called[obj] = true
			local oldEvent, oldArg1, oldCurrent = _G.event, _G.arg1, AceEvent.currentEvent
			_G.event, _G.arg1, AceEvent.currentEvent = event, text, event
			if type(method) == "string" then
				local f = obj[method]
				if f then f(obj, text) end
			elseif type(method) == "function" then
				method(text)
			end
			_G.event, _G.arg1, AceEvent.currentEvent = oldEvent, oldArg1, oldCurrent
		end
	end
end
local function CallList(list, first, text)
	-- cleared first as well, in case a handler error left entries behind
	for k in pairs(called) do called[k] = nil end
	if first then CallEvent(first, text) end
	local n = table.getn(list)
	for i = 1, n do
		CallEvent(list[i], text)
	end
	for k in pairs(called) do called[k] = nil end
end

-- Source-side spell list and its first event.
local function SpellList(srcCat, dstCat)
	if srcCat == "SELF" then return SPELL_SELF, SPELL_SELF[1] end
	if srcCat == "PET" then return SPELL_PET, SPELL_PET[1] end
	if srcCat == "PARTY" then return SPELL_PARTY, SPELL_PARTY[1] end
	if srcCat == "FRIENDLYPLAYER" then return SPELL_FRIENDLY, SPELL_FRIENDLY[1] end
	if srcCat == "HOSTILEPLAYER" then return SPELL_HOSTILEPLAYER, SPELL_HOSTILEPLAYER[1] end
	return CREATURE_ALL, CREATURE_FIRST[dstCat or "CREATURE"]
end

local function CombatList(srcCat, dstCat, hits)
	if srcCat == "SELF" then return COMBAT_SELF, hits and COMBAT_SELF[1] or COMBAT_SELF[2] end
	if srcCat == "PET" then return COMBAT_PET, hits and COMBAT_PET[1] or COMBAT_PET[2] end
	if srcCat == "PARTY" then return COMBAT_PARTY, hits and COMBAT_PARTY[1] or COMBAT_PARTY[2] end
	if srcCat == "FRIENDLYPLAYER" then return COMBAT_FRIENDLY, hits and COMBAT_FRIENDLY[1] or COMBAT_FRIENDLY[2] end
	if srcCat == "HOSTILEPLAYER" then return COMBAT_HOSTILEPLAYER, hits and COMBAT_HOSTILEPLAYER[1] or COMBAT_HOSTILEPLAYER[2] end
	local d = "CREATURE"
	if dstCat == "SELF" or dstCat == "PARTY" then d = dstCat end
	return COMBAT_CREATURE_ALL, "CHAT_MSG_COMBAT_CREATURE_VS_" .. d .. (hits and "_HITS" or "_MISSES")
end

local function PeriodicFirst(dstCat, kind)
	if dstCat == "PET" then dstCat = "CREATURE" end
	return "CHAT_MSG_SPELL_PERIODIC_" .. dstCat .. kind
end

-- Text builders ------------------------------------------------------------------------------

local function SpellMissText(missType, srcSelf, dstSelf, src, spell, dst)
	local key
	if missType == "MISS" then key = "SPELLMISS"
	elseif missType == "RESIST" then key = "SPELLRESIST"
	elseif missType == "IMMUNE" then key = "SPELLIMMUNE"
	elseif missType == "DODGE" then key = "SPELLDODGED"
	elseif missType == "PARRY" then key = "SPELLPARRIED"
	elseif missType == "BLOCK" then key = "SPELLBLOCKED"
	elseif missType == "EVADE" then key = "SPELLEVADED"
	elseif missType == "DEFLECT" then key = "SPELLDEFLECTED"
	elseif missType == "REFLECT" then key = "SPELLREFLECT"
	elseif missType == "ABSORB" then key = "SPELLLOGABSORB"
	else return nil end
	if srcSelf then
		return format(T[key .. "SELFOTHER"], spell, dst)
	elseif dstSelf then
		if key == "SPELLREFLECT" then return format(T.SPELLREFLECTOTHERSELF, src, spell) end
		return format(T[key .. "OTHERSELF"], src, spell)
	end
	if key == "SPELLIMMUNE" then return format(T.SPELLIMMUNEOTHEROTHER, src, spell, dst) end
	return format(T[key .. "OTHEROTHER"], src, spell, dst)
end

local function SwingMissText(missType, srcSelf, dstSelf, src, dst)
	local key
	if missType == "MISS" then
		if srcSelf then return format(T.MISSEDSELFOTHER, dst) end
		if dstSelf then return format(T.MISSEDOTHERSELF, src) end
		return format(T.MISSEDOTHEROTHER, src, dst)
	elseif missType == "DODGE" then key = "VSDODGE"
	elseif missType == "PARRY" then key = "VSPARRY"
	elseif missType == "BLOCK" then key = "VSBLOCK"
	elseif missType == "EVADE" then key = "VSEVADE"
	elseif missType == "IMMUNE" then key = "VSIMMUNE"
	elseif missType == "ABSORB" then key = "VSABSORB"
	elseif missType == "RESIST" then key = "VSRESIST"
	else return nil end
	if srcSelf then return format(T[key .. "SELFOTHER"], dst) end
	if dstSelf then return format(T[key .. "OTHERSELF"], src) end
	return format(T[key .. "OTHEROTHER"], src, dst)
end

-- Main ---------------------------------------------------------------------------------------

-- what other files use: the GUIDs of the event being handed out, and a function for the raw fields
local api = {translatedEvents = translatedEvents, templates = T}
BigWigsK5CombatTranslator = api

local function OnCombatLog()
	local timestamp, sub, hideCaster, sGUID, sName, sFlags, sRaidFlags, dGUID, dName, dFlags, dRaidFlags,
		p1, p2, p3, p4, p5, p6, p7, p8, p9, p10 = CombatLogGetCurrentEventInfo()
	if not sub then return end

	local srcCat = Category(sGUID, sFlags)
	local dstCat = Category(dGUID, dFlags)
	local srcSelf = srcCat == "SELF"
	local dstSelf = dstCat == "SELF"
	local src = CleanName(sName, sFlags)
	local dst = CleanName(dName, dFlags)
	local list, first, text

	api.sGUID, api.dGUID = sGUID, dGUID
	-- threat of the other group members (Plugins\ThreatWatch.lua); your own is counted from the text below
	if api.watch and not srcSelf then api.watch(sub, sGUID, src, dGUID, dst, p1, p2, p3, p4, p5, p6, p7, p10) end

	if sub == "SWING_DAMAGE" then
		-- p1 amount, p2 overkill, p3 school, p4 resisted, p5 blocked, p6 absorbed, p7 critical
		local amount = p1 or 0
		if p7 then
			if srcSelf then text = format(T.COMBATHITCRITSELFOTHER, dst, amount)
			elseif dstSelf then text = format(T.COMBATHITCRITOTHERSELF, src, amount)
			else text = format(T.COMBATHITCRITOTHEROTHER, src, dst, amount) end
		else
			if srcSelf then text = format(T.COMBATHITSELFOTHER, dst, amount)
			elseif dstSelf then text = format(T.COMBATHITOTHERSELF, src, amount)
			else text = format(T.COMBATHITOTHEROTHER, src, dst, amount) end
		end
		list, first = CombatList(srcCat, dstCat, true)

	elseif sub == "SWING_MISSED" then
		-- p1 missType
		text = SwingMissText(p1, srcSelf, dstSelf, src, dst)
		list, first = CombatList(srcCat, dstCat, false)

	elseif sub == "SPELL_CAST_START" then
		-- p1 spellId, p2 spellName
		if srcSelf then text = format(T.SPELLCASTSELFSTART, p2 or "")
		else text = format(T.SPELLCASTOTHERSTART, src, p2 or "") end
		list, first = SpellList(srcCat, nil)

	elseif sub == "SPELL_CAST_SUCCESS" then
		local spell = p2 or ""
		local targeted = dName and dGUID ~= sGUID and not dstSelf
		if srcSelf then
			if targeted then text = format(T.SPELLCASTGOSELFTARGETTED, spell, dst)
			else text = format(T.SPELLCASTGOSELF, spell) end
		else
			if targeted then text = format(T.SPELLCASTGOOTHERTARGETTED, src, spell, dst)
			else text = format(T.SPELLCASTGOOTHER, src, spell) end
		end
		list, first = SpellList(srcCat, dName and dstCat or nil)

	elseif sub == "SPELL_CAST_FAILED" then
		-- p4 failedType; only the player's own failures were shown in 1.12.1
		if srcSelf then
			text = format(T.SPELLFAILCASTSELF, p2 or "", p4 or "")
			list, first = FAILED_LOCAL, FAILED_LOCAL[1]
		end

	elseif sub == "SPELL_DAMAGE" or sub == "RANGE_DAMAGE" then
		-- p4 amount, p5 overkill, p6 school, p7 resisted, p8 blocked, p9 absorbed, p10 critical
		local spell, amount = p2 or "", p4 or 0
		local physical = p6 == SCHOOL_MASK_PHYSICAL
		local school = SchoolName(p6)
		if p10 then
			if srcSelf then
				if physical then text = format(T.SPELLLOGCRITSELFOTHER, spell, dst, amount)
				else text = format(T.SPELLLOGCRITSCHOOLSELFOTHER, spell, dst, amount, school) end
			elseif dstSelf then
				if physical then text = format(T.SPELLLOGCRITOTHERSELF, src, spell, amount)
				else text = format(T.SPELLLOGCRITSCHOOLOTHERSELF, src, spell, amount, school) end
			else
				if physical then text = format(T.SPELLLOGCRITOTHEROTHER, src, spell, dst, amount)
				else text = format(T.SPELLLOGCRITSCHOOLOTHEROTHER, src, spell, dst, amount, school) end
			end
		else
			if srcSelf then
				if physical then text = format(T.SPELLLOGSELFOTHER, spell, dst, amount)
				else text = format(T.SPELLLOGSCHOOLSELFOTHER, spell, dst, amount, school) end
			elseif dstSelf then
				if physical then text = format(T.SPELLLOGOTHERSELF, src, spell, amount)
				else text = format(T.SPELLLOGSCHOOLOTHERSELF, src, spell, amount, school) end
			else
				if physical then text = format(T.SPELLLOGOTHEROTHER, src, spell, dst, amount)
				else text = format(T.SPELLLOGSCHOOLOTHEROTHER, src, spell, dst, amount, school) end
			end
		end
		list, first = SpellList(srcCat, dstCat)

	elseif sub == "SPELL_MISSED" or sub == "RANGE_MISSED" then
		-- p4 missType
		text = SpellMissText(p4, srcSelf, dstSelf, src, p2 or "", dst)
		list, first = SpellList(srcCat, dstCat)

	elseif sub == "SPELL_PERIODIC_DAMAGE" then
		-- p4 amount, p6 school
		local spell, amount, school = p2 or "", p4 or 0, SchoolName(p6)
		if srcSelf and dstSelf then text = format(T.PERIODICAURADAMAGESELFSELF, amount, school, spell)
		elseif srcSelf then text = format(T.PERIODICAURADAMAGESELFOTHER, dst, amount, school, spell)
		elseif dstSelf then text = format(T.PERIODICAURADAMAGEOTHERSELF, amount, school, src, spell)
		else text = format(T.PERIODICAURADAMAGEOTHEROTHER, dst, amount, school, src, spell) end
		list, first = PERIODIC_DAMAGE_ALL, PeriodicFirst(dstCat, "_DAMAGE")

	elseif sub == "SPELL_PERIODIC_HEAL" then
		-- p4 amount, p5 overhealing (threat counts only what was healed)
		local spell, amount = p2 or "", p4 or 0
		if srcSelf then amount = amount - (p5 or 0) end
		if srcSelf and dstSelf then text = format(T.PERIODICAURAHEALSELFSELF, amount, spell)
		elseif srcSelf then text = format(T.PERIODICAURAHEALSELFOTHER, dst, amount, spell)
		elseif dstSelf then text = format(T.PERIODICAURAHEALOTHERSELF, amount, src, spell)
		else text = format(T.PERIODICAURAHEALOTHEROTHER, dst, amount, src, spell) end
		list, first = PERIODIC_BUFFS_ALL, PeriodicFirst(dstCat, "_BUFFS")

	elseif sub == "SPELL_HEAL" and srcSelf then
		-- p4 amount, p5 overhealing, p7 critical (blizzard_combatlog.lua). Only your own heals, for the threat count.
		local spell, amount = p2 or "", (p4 or 0) - (p5 or 0)
		if dstSelf then text = format(p7 and T.HEALEDCRITSELFSELF or T.HEALEDSELFSELF, spell, amount)
		else text = format(p7 and T.HEALEDCRITSELFOTHER or T.HEALEDSELFOTHER, spell, dst, amount) end
		list, first = SPELL_SELF, SPELL_SELF[2]

	elseif (sub == "SPELL_ENERGIZE" or sub == "SPELL_PERIODIC_ENERGIZE") and srcSelf and dstSelf then
		-- p4 amount, p6 power type (0 mana, 1 rage, 3 energy)
		local power = p6 == 0 and "Mana" or p6 == 1 and "Rage" or p6 == 3 and "Energy"
		if power then
			text = format(T.POWERGAINSELFSELF, p4 or 0, power, p2 or "")
			list, first = SPELL_SELF, SPELL_SELF[2]
		end

	elseif sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_APPLIED_DOSE" then
		-- p4 auraType ("BUFF"/"DEBUFF"), p5 stack count on _DOSE
		local spell = p2 or ""
		local harmful = p4 == "DEBUFF"
		if sub == "SPELL_AURA_APPLIED_DOSE" and p5 then
			if harmful then
				if dstSelf then text = format(T.AURAAPPLICATIONADDEDSELFHARMFUL, spell, p5)
				else text = format(T.AURAAPPLICATIONADDEDOTHERHARMFUL, dst, spell, p5) end
			else
				if dstSelf then text = format(T.AURAAPPLICATIONADDEDSELFHELPFUL, spell, p5)
				else text = format(T.AURAAPPLICATIONADDEDOTHERHELPFUL, dst, spell, p5) end
			end
		else
			if harmful then
				if dstSelf then text = format(T.AURAADDEDSELFHARMFUL, spell)
				else text = format(T.AURAADDEDOTHERHARMFUL, dst, spell) end
			else
				if dstSelf then text = format(T.AURAADDEDSELFHELPFUL, spell)
				else text = format(T.AURAADDEDOTHERHELPFUL, dst, spell) end
			end
		end
		if harmful then
			list, first = PERIODIC_DAMAGE_ALL, PeriodicFirst(dstCat, "_DAMAGE")
		else
			list, first = PERIODIC_BUFFS_ALL, PeriodicFirst(dstCat, "_BUFFS")
		end

	elseif sub == "SPELL_AURA_REMOVED" then
		local spell = p2 or ""
		if dstSelf then text = format(T.AURAREMOVEDSELF, spell)
		else text = format(T.AURAREMOVEDOTHER, spell, dst) end
		list, first = AURA_GONE_ALL, AURA_GONE_FIRST[dstCat] or "CHAT_MSG_SPELL_AURA_GONE_OTHER"

	elseif sub == "DAMAGE_SHIELD" then
		-- p4 amount, p6 school
		local amount, school = p4 or 0, SchoolName(p6)
		if srcSelf then
			text = format(T.DAMAGESHIELDSELFOTHER, amount, school, dst)
			list, first = DAMAGESHIELD_SELF, DAMAGESHIELD_SELF[1]
		else
			if dstSelf then text = format(T.DAMAGESHIELDOTHERSELF, src, amount, school)
			else text = format(T.DAMAGESHIELDOTHEROTHER, src, amount, school, dst) end
			list, first = DAMAGESHIELD_OTHERS, DAMAGESHIELD_OTHERS[1]
		end

	elseif sub == "UNIT_DIED" then
		if dstSelf then
			text = T.UNITDIESSELF
			list, first = FRIENDLY_DEATH, FRIENDLY_DEATH[1]
		else
			text = format(T.UNITDIESOTHER, dst)
			if dstCat == "PARTY" or dstCat == "FRIENDLYPLAYER" then
				list, first = FRIENDLY_DEATH, FRIENDLY_DEATH[1]
			else
				list, first = HOSTILE_DEATH, HOSTILE_DEATH[1]
			end
		end
	end

	if text and list then
		CallList(list, first, text)
	end
end

local translatorFrame = CreateFrame("Frame")
translatorFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
translatorFrame:SetScript("OnEvent", OnCombatLog)
