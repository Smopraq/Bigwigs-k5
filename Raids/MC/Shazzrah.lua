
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
	explosion_hit = "Explosion hits (.-) for ",
	explosion_crit = "Explosion crits (.-) for ",
	explosion_resist = "Explosion was resisted by (.+)%.",
	explosion_resist_you = "Explosion was resisted%.",
	explosion_absorb = "Explosion is absorbed by (.+)%.",
	explosion_absorb_you = "^You absorb Shazzrah",
	melee_hit = "^Shazzrah hits (.-) for ",
	melee_crit = "^Shazzrah crits (.-) for ",
	melee_miss = "^Shazzrah misses (.+)%.",
	melee_avoid = "^Shazzrah attacks%. (.-) ",
	you = "you",
	blink_warn = "Blink - next one in 44 to 50 seconds!",
	blink_soon_warn = "Blink possible in 3 seconds!",	
	blink_bar = "Possible Blink",
	
	deaden_trigger = "Shazzrah gains Deaden Magic",
	deaden_over_trigger = "Deaden Magic fades from Shazzrah",
	deaden_warn = "Deaden Magic is up! Dispel it!",	
	deaden_bar = "Deaden Magic",
	
	curse_trigger = "afflicted by Shazzrah",
	curse_trigger2 = "Shazzrah(.+) Curse was resisted",
	curse_warn = "Shazzrah's Curse! Decurse NOW!",
	curse_bar = "Shazzrah's Curse",
	
	cs_trigger = "Shazzrah interrupts",
	cs_trigger2 = "Shazzrah interrupts",
	cs_soon_warn = "~16 seconds until next Counterspell!",
	cs_bar = "Counterspell CD",
} end)

local timer = {
	cs = 15,
	firstCS = 15,
	curse =  20,
	firstCurse = 27,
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

	self:ThrottleSync(10, syncName.blink)
	self:ThrottleSync(10, syncName.curse)
	self:ThrottleSync(5, syncName.deaden)
	self:ThrottleSync(5, syncName.deadenOver)
	self:ThrottleSync(0.5, syncName.cs)
end


function module:OnSetup()
	self:ResetExplosions()
end

function module:ResetExplosions()
	tank = nil
	explosionTank = nil
	explosion, lastExplosion = {}, {}
	collecting = nil
end


function module:OnEngage()
	if self.db.profile.counterspell then
		self:Bar(L["cs_bar"], timer.firstCS, icon.cs, true, "red")
		if self.db.profile.sound then
			self:DelayedSound(timer.firstCS - 2, "stopcasting")
		end
	end
	if self.db.profile.blink then
		self:IntervalBar(L["blink_bar"], timer.firstBlinkMin, timer.firstBlinkMax, icon.blink, true, "black")
	end
	if self.db.profile.curse then
		self:Bar(L["curse_bar"], timer.firstCurse, icon.curse, true, "blue")
	end
	if self.db.profile.deaden then
		self:Bar(L["deaden_bar"], timer.firstDeaden, icon.deaden, true, "white")
	end
end

function module:OnDisengage()
	self:ResetExplosions() -- Disengage just cancelled a pending BlinkCheck
end

-- First capture of the first pattern that matches, "You"/"you" as one name
local function FindName(msg, p1, p2, p3, p4)
	local _, _, name = string.find(msg, p1)
	if not name then _, _, name = string.find(msg, p2) end
	if not name then _, _, name = string.find(msg, p3) end
	if not name then _, _, name = string.find(msg, p4) end
	if name == "You" then name = L["you"] end
	return name
end

function module:Melee(msg)
	tank = FindName(msg, L["melee_hit"], L["melee_crit"], L["melee_miss"], L["melee_avoid"]) or tank
end

function module:Explosion(msg)
	local name = FindName(msg, L["explosion_hit"], L["explosion_crit"], L["explosion_resist"], L["explosion_absorb"])
	if not name and (string.find(msg, L["explosion_resist_you"]) or string.find(msg, L["explosion_absorb_you"])) then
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

function module:Event(msg)
	if string.find(msg, L["explosion_trigger"], 1, true) then
		self:Explosion(msg)
	elseif (string.find(msg, L["deaden_trigger"])) then
		self:Sync(syncName.deaden)
	elseif (string.find(msg, L["deaden_over_trigger"])) then
		self:Sync(syncName.deadenOver)
	elseif (string.find(msg, L["cs_trigger2"]) or string.find(msg, L["cs_trigger"])) then
		self:Sync(syncName.cs)
	elseif (string.find(msg, L["curse_trigger"]) or string.find(msg, L["curse_trigger2"])) then
		self:Sync(syncName.curse)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.blink then
		self:Blink()
	elseif sync == syncName.deaden  then
		self:DeadenMagic()
	elseif sync == syncName.deadenOver then
		self:DeadenMagicOver()
	elseif sync == syncName.curse then
		self:Curse()
	elseif sync == syncName.cs then
		self:Counterspell()
	end
end

function module:Counterspell()
	if self.db.profile.counterspell then
		self:Bar(L["cs_bar"], timer.cs, icon.cs, true, "red")
		self:Message("Go!")
		if self.db.profile.sound then
			self:Sound("gogogo")
			self:DelayedSound(timer.cs - 2, "stopcasting")
		end
	end
end

function module:Curse()
	if self.db.profile.curse then
		self:Message(L["curse_warn"], "Attention", "Alarm")
		self:Bar(L["curse_bar"], timer.curse, icon.curse, true, "blue")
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
