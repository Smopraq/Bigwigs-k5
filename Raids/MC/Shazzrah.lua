
local module, L = BigWigs:ModuleDeclaration("Shazzrah", "Molten Core")

module.revision = 20052
module.enabletrigger = module.translatedName
module.toggleoptions = {"bigicon", "sounds", "curse", "deaden", "blink", "counterspell", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Shazzrah",

	counterspell_cmd = "counterspell",
	counterspell_name = "Counterspell alert",
	counterspell_desc = "Warn for Shazzrah's Counterspell",

	curse_cmd = "curse",
	curse_name = "Shazzrah's Curse alert",
	curse_desc = "Warn for Shazzrah's Curse",

	deaden_cmd = "deaden",
	deaden_name = "Deaden Magic alert",
	deaden_desc = "Warn when Shazzrah has Deaden Magic",

	blink_cmd = "blink",
	blink_name = "Blink alert",
	blink_desc = "Warn when Shazzrah Blinks",

	bigicon_cmd = "bigicon",
	bigicon_name = "Deaden big icon alert",
	bigicon_desc = "Shows a big icon when Deaden is up",
	
	sounds_cmd = "sounds",
	sounds_name = "Counterspell sound alert",
	sounds_desc = "Sound effect about counterspell",

	-- Neither client prints "Gate of Shazzrah" (16 recorded Kronos V kills). The blink shows in the targets of
	-- his Arcane Explosion instead, see BlinkCheck.
	explosion_trigger = "Shazzrah's Arcane Explosion",
	explosion_hit = "Explosion hits (.-) for",
	explosion_crit = "Explosion crits (.-) for",
	explosion_resist = "Explosion was resisted by (.+)",
	explosion_resist_you = "Explosion was resisted$",
	explosion_absorb = "Explosion is absorbed by (.+)",
	explosion_absorb_you = "^You absorb Shazzrah",
	melee_hit = "^Shazzrah hits (.-) for",
	melee_crit = "^Shazzrah crits (.-) for",
	melee_miss = "^Shazzrah misses (.+)",
	melee_avoid = "^Shazzrah attacks (.-) dodges/dodge/parries/parry/blocks/block/absorbs/absorb/resists/resist/evades/evade",
	you = "you",
	blink_warn = "Blink - next one in 44 to 50 seconds!",
	blink_soon_warn = "Blink possible in 3 seconds!",	
	blink_bar = "Possible Blink",
	
	deaden_trigger = "Shazzrah gains Deaden Magic",
	deaden_over_trigger = "Deaden Magic fades from Shazzrah",
	deaden_warn = "Deaden Magic is up! Dispel it!",	
	deaden_bar = "Deaden Magic",
	-- 1.12 prints no line when a hostile mob gains a buff (recorded Kronos V kill, 11 dispels: 0 "Deaden Magic" lines).
	-- Deaden Magic halves the magic damage he takes, so on 1.12 it shows in the spell hits on him, see SpellOnBoss.
	deaden_hit = "^(.+ [hc]r?its) Shazzrah for (%d+) %a+ damage%.(.*)$",
	deaden_resisted = "(%d+) resisted",
	deaden_absorbed = "(%d+) absorbed",
	deaden_wand = " Shoot ", -- wand damage varies too much to compare
	deaden_purge = "Purge on Shazzrah",
	deaden_dispel = "Dispel Magic on Shazzrah",
	
	curse_trigger = "afflicted by Shazzrah",
	curse_trigger2 = "Shazzrah's Curse was resisted",
	curse_cast_trigger = "^Shazzrah casts Shazzrah's Curse",
	curse_warn = "Shazzrah's Curse! Decurse NOW!",
	curse_bar = "Shazzrah's Curse",
	
	cs_trigger = "Shazzrah interrupts",
	cs_trigger2 = "^Shazzrah casts Counterspell",
	cs_soon_warn = "~16 seconds until next Counterspell!",
	cs_bar = "Counterspell CD",
} end)

local timer = {
	-- {earliest, latest}: 17 Kronos V kills, July to December 2026. The first ones count from the pull.
	cs = {15, 20},
	firstCS = {13.5, 20},
	curse = {20, 28},
	firstCurse = {19, 30},
	-- Kronos V combat logs, 18 kills with 14 Blinks: the first 39.7-48.7 s after the pull, then one every 44.0-50.0 s.
	blinkMin = 44,
	blinkMax = 50,
	firstBlinkMin = 39,
	firstBlinkMax = 49,
	deaden = 8,
	firstDeaden = 8,
	explosionCheck = 0.2, -- all lines of one Arcane Explosion arrive within 0.02 s
}

-- A blink lands him 30-48 yards away, out of Arcane Explosion range of his tank. Smallest real one: 9 new targets.
local blinkNewTargets = 5

local icon = {
	cs = "Spell_Frost_IceShock",
	curse = "Spell_Shadow_AntiShadow",
	blink = "Spell_Arcane_Blink",
	deaden = "Spell_Holy_SealOfSalvation",
}

local syncName = {
	cs = "ShazzrahCounterspell"..module.revision,
	curse = "ShazzrahCurse"..module.revision,
	blink = "ShazzrahRealBlink"..module.revision, -- not the old name: older versions send that one every 25 s
	deaden = "ShazzrahDeadenMagicOn"..module.revision,
	deadenOver = "ShazzrahDeadenMagicOff"..module.revision,
}

local _, playerClass = UnitClass("player")
local tank -- his last melee target
local explosionTank -- his melee target when the Arcane Explosion being collected hit
local explosion, lastExplosion = {}, {} -- player names hit by this and by the previous Arcane Explosion
local collecting

-- Deaden Magic on 1.12. No false alarm in 17 recorded Kronos V kills with these values.
local deadenHalved, deadenNormal = 0.6, 0.8 -- part of a spell's normal damage: up to 0.6 is halved, from 0.8 is normal
local deadenWitnesses = 2 -- different player spells that must agree
local deadenGrace = 1 -- hits already on their way when it was dispelled
local deadenUnsure = 3 -- damage first seen this shortly before the detection may have been halved already
local deadenUp, deadenChanged
local normalHit, normalSince = {}, {} -- [player's spell hits/crits] = highest damage, and when it was first seen
local witness, witnesses = {}, 0

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_DAMAGESHIELDS_ON_OTHERS", "Event")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_MISSES", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_PARTY_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_PARTY_MISSES", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_MISSES", "Melee")

	if BigWigsK5Compat.isVanilla then
		self:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE", "SpellOnBoss")
		self:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF", "SpellOnBoss")
		self:RegisterEvent("CHAT_MSG_SPELL_PARTY_DAMAGE", "SpellOnBoss")
		self:RegisterEvent("CHAT_MSG_SPELL_PARTY_BUFF", "SpellOnBoss")
		self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE", "SpellOnBoss")
		self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_BUFF", "SpellOnBoss")
	end

	self:ThrottleSync(10, syncName.blink)
	self:ThrottleSync(10, syncName.curse)
	self:ThrottleSync(5, syncName.deaden)
	self:ThrottleSync(5, syncName.deadenOver)
	self:ThrottleSync(0.5, syncName.cs)
	self:CastSync(38.5, syncName.blink)
	self:CastSync(19.5, syncName.curse)
	self:CastSync(6.5, syncName.deaden)
	self:CastSync(14.5, syncName.cs)
	self.nextCastBars = {[L["cs_bar"]] = true, [L["blink_bar"]] = true, [L["curse_bar"]] = true, [L["deaden_bar"]] = true}
end


function module:OnSetup()
	self:ResetExplosions()
	self:ResetDeaden()
end

function module:ResetDeaden()
	deadenUp = nil
	deadenChanged = 0
	normalHit, normalSince = {}, {}
	witness, witnesses = {}, 0
end

function module:ResetExplosions()
	tank = nil
	explosionTank = nil
	explosion, lastExplosion = {}, {}
	collecting = nil
end


function module:OnEngage()
	if self.db.profile.counterspell then
		self:IntervalBar(L["cs_bar"], timer.firstCS[1], timer.firstCS[2], icon.cs, true, "red")
		if self.db.profile.sounds then
			self:DelayedSound(timer.firstCS[1] - 2, "stopcasting")
		end
	end
	if self.db.profile.blink then
		self:IntervalBar(L["blink_bar"], timer.firstBlinkMin, timer.firstBlinkMax, icon.blink, true, "black")
	end
	if self.db.profile.curse then
		self:IntervalBar(L["curse_bar"], timer.firstCurse[1], timer.firstCurse[2], icon.curse, true, "blue")
	end
	if self.db.profile.deaden then
		self:Bar(L["deaden_bar"], timer.firstDeaden, icon.deaden, true, "white")
	end
end

function module:OnDisengage()
	self:ResetExplosions() -- Disengage just cancelled a pending BlinkCheck
	self:ResetDeaden()
end

-- First capture of the first pattern that matches, "You"/"you" as one name
local function FindName(msg, p1, p2, p3, p4)
	local _, _, name = BigWigs:Reads(msg, p1)
	if not name then _, _, name = BigWigs:Reads(msg, p2) end
	if not name then _, _, name = BigWigs:Reads(msg, p3) end
	if not name then _, _, name = BigWigs:Reads(msg, p4) end
	if name == "You" then name = L["you"] end
	return name
end

function module:Melee(msg)
	tank = FindName(msg, L["melee_hit"], L["melee_crit"], L["melee_miss"], L["melee_avoid"]) or tank
end

function module:Explosion(msg)
	local name = FindName(msg, L["explosion_hit"], L["explosion_crit"], L["explosion_resist"], L["explosion_absorb"])
	if not name and (BigWigs:Reads(msg, L["explosion_resist_you"]) or BigWigs:Reads(msg, L["explosion_absorb_you"])) then
		name = L["you"]
	end
	if not name then return end
	if not collecting then
		collecting = true
		explosionTank = tank
		self:ScheduleEvent("ShazzrahBlinkCheck", self.BlinkCheck, timer.explosionCheck, self)
	end
	explosion[name] = true
end

-- He blinked when his Arcane Explosion no longer hits the tank it hit last time and hits mostly new players.
function module:BlinkCheck()
	local new, kept = 0, 0
	for name in pairs(explosion) do
		if lastExplosion[name] then kept = kept + 1 else new = new + 1 end
	end
	local blinked = explosionTank and lastExplosion[explosionTank] and not explosion[explosionTank]
		and new >= blinkNewTargets and new > 2 * kept
	explosion, lastExplosion = {}, explosion
	collecting = nil
	if blinked then
		self:Sync(syncName.blink)
	end
end

function module:SetDeaden(up)
	deadenUp = up
	deadenChanged = GetTime()
	witness, witnesses = {}, 0
	if up then
		for key, since in pairs(normalSince) do
			if since > deadenChanged - deadenUnsure then
				normalHit[key] = nil
				normalSince[key] = nil
			end
		end
	end
end

-- 1.12 only: Deaden Magic went up when two players' spells hit for half, and is gone at a Purge or Dispel Magic
-- or when two spells hit for full again.
function module:SpellOnBoss(msg)
	if BigWigs:Reads(msg, L["deaden_purge"]) or BigWigs:Reads(msg, L["deaden_dispel"]) then
		self:SetDeaden(false)
		self:Sync(syncName.deadenOver)
		return
	end
	local _, _, key, amount, rest = string.find(msg, L["deaden_hit"])
	if not key or string.find(key, L["deaden_wand"], 1, true) then return end
	local _, _, resisted = string.find(rest, L["deaden_resisted"])
	local _, _, absorbed = string.find(rest, L["deaden_absorbed"])
	amount = tonumber(amount) + tonumber(resisted or 0) + tonumber(absorbed or 0)

	local normal = normalHit[key]
	if not normal then
		if not deadenUp then
			normalHit[key] = amount
			normalSince[key] = GetTime()
		end
		return
	end
	if amount > normal then normalHit[key] = amount end

	local changed, same
	if deadenUp then
		changed = amount >= normal * deadenNormal
		same = not changed
	else
		changed = amount <= normal * deadenHalved and GetTime() > deadenChanged + deadenGrace
		same = amount >= normal * deadenNormal
	end
	if same then
		witness, witnesses = {}, 0
	elseif changed and not witness[key] then
		witness[key] = true
		witnesses = witnesses + 1
		if witnesses >= deadenWitnesses then
			self:SetDeaden(not deadenUp)
			self:Sync(deadenUp and syncName.deaden or syncName.deadenOver)
		end
	end
end

function module:Event(msg)
	if BigWigs:Reads(msg, L["explosion_trigger"]) then
		self:Explosion(msg)
	elseif (BigWigs:Reads(msg, L["deaden_trigger"])) then
		self:Sync(syncName.deaden)
	elseif (BigWigs:Reads(msg, L["deaden_over_trigger"])) then
		self:Sync(syncName.deadenOver)
	elseif (BigWigs:Reads(msg, L["cs_trigger2"]) or BigWigs:Reads(msg, L["cs_trigger"])) then
		self:Sync(syncName.cs)
	elseif (BigWigs:Reads(msg, L["curse_cast_trigger"]) or BigWigs:Reads(msg, L["curse_trigger"]) or BigWigs:Reads(msg, L["curse_trigger2"])) then
		self:Sync(syncName.curse)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.blink then
		self:Blink()
	elseif sync == syncName.deaden  then
		self:SetDeaden(true)
		self:DeadenMagic()
	elseif sync == syncName.deadenOver then
		self:SetDeaden(false)
		self:DeadenMagicOver()
	elseif sync == syncName.curse then
		self:Curse()
	elseif sync == syncName.cs then
		self:Counterspell()
	end
end

function module:Counterspell()
	if self.db.profile.counterspell then
		self:IntervalBar(L["cs_bar"], timer.cs[1], timer.cs[2], icon.cs, true, "red")
		self:Message("Go!")
		if self.db.profile.sounds then
			self:Sound("gogogo")
			self:DelayedSound(timer.cs[1] - 2, "stopcasting")
		end
	end
end

function module:Curse()
	if self.db.profile.curse then
		self:Message(L["curse_warn"], "Attention", "Alarm")
		self:IntervalBar(L["curse_bar"], timer.curse[1], timer.curse[2], icon.curse, true, "blue")
	end
end

function module:Blink()
	if self.db.profile.blink then
		self:Message(L["blink_warn"], "Important")
		self:IntervalBar(L["blink_bar"], timer.blinkMin, timer.blinkMax, icon.blink, true, "black")
		self:DelayedMessage(timer.blinkMin - 3, L["blink_soon_warn"], "Attention", "Alarm", nil, nil, true)
	end
end

function module:DeadenMagic()
	if self.db.profile.deaden then
		self:RemoveBar(L["deaden_bar"])
		self:Message(L["deaden_warn"], "Important")
		self:Bar(L["deaden_bar"], timer.deaden, icon.deaden, true, "white")
		if playerClass == "SHAMAN" or playerClass == "PRIEST" then
			if self.db.profile.bigicon then
				self:WarningSign(icon.deaden, timer.deaden)
			end
		end
	end
end

function module:DeadenMagicOver()
	if self.db.profile.deaden then
		if playerClass == "SHAMAN" or playerClass == "PRIEST" then
			self:RemoveWarningSign(icon.deaden)
		end
	end
end
