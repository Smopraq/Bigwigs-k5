local module, L = BigWigs:ModuleDeclaration("Majordomo Executus", "Molten Core")

module.revision = 20052
module.enabletrigger = module.translatedName
module.toggleoptions = {"bigicon", "sounds", "magic", "dmg", "teleport", "adds", "bosskill"}

module.defaultDB = {
	adds = false,
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Majordomo",

	adds_cmd = "adds",
	adds_name = "Dead adds counter",
	adds_desc = "Announces dead Healers and Elites",

	magic_cmd = "magic",
	magic_name = "Magic Reflection",
	magic_desc = "Warn for Magic Reflection",

	dmg_cmd = "dmg",
	dmg_name = "Damage Shield",
	dmg_desc = "Warn for Damage Shield",
	
	bigicon_cmd = "bigicon",
	bigicon_name = "Magic Shield big icon alert",
	bigicon_desc = "Shows a big icon when magic shield is up",
	
	sounds_cmd = "sounds",
	sounds_name = "Magic and Damage Shield sound alert",
	sounds_desc = "Sound effect when magic and damage shields are up",

	disabletrigger = "stay your attack",
	engage_trigger = "reckless mortals * sons * living flame",

	elitename = "Flamewaker Elite",
	healername = "Flamewaker Healer",
	healdead = "Flamewaker Healer dies",
	healdead2 = "You have slain Flamewaker Healer!",
	elitedead = "Flamewaker Elite dies",
	elitedead2 = "You have slain Flamewake Elite!",
	hdeadmsg = "%d/4 Flamewaker Healers dead!",
	edeadmsg = "%d/4 Flamewaker Elites dead!",

	magic_trigger = "gains Magic Reflection",
	magic_over_trigger = "Magic Reflection fades",
	dmg_trigger = "gains Damage Shield",
	damage_over_trigger = "Damage Shield fades",
	magic_warn = "Magic Reflection for 10 seconds!",
	dmg_warn = "Damage Shield for 10 seconds!",
	magic_over_warn = "Magic Reflection down!",
	dmg_over_warn = "Damage Shield down!",
	shield_warn_soon = "3 seconds until new auras!",
	magic_bar = "Magic Reflection",
	dmg_bar = "Damage Shield",
	shield_bar = "New shields",

	teleport_cmd = "teleport",
	teleport_name = "Teleport",
	teleport_desc = "Warn when Majordomo teleports a player and show a bar for the next Teleport",
	teleport_trigger = "Majordomo Executus casts Teleport",
	teleport_target_trigger = "Majordomo Executus casts Teleport on (.+)",
	-- 1.12.1 GlobalStrings.lua 5407/5408 (VSENVIRONMENTALDAMAGE_FIRE_OTHER/_SELF): the burning coals he teleports to
	teleport_coal_trigger = "^(.+) suffers (%d+) points of fire damage",
	teleport_coal_you = "^You suffer (%d+) points of fire damage",
	you = "you",
	teleport_warn = "Teleport!",
	teleport_warn_target = "Teleport: %s!",
	teleport_bar = "Next Teleport",
} end)

local timer = {
	shieldDuration = 10,
	shieldInterval = 30,
	firstShield = 10,
	-- Kronos V combat logs, 21 pulls: Teleports come in pairs. His current target goes first (16.3-20.2 s after the
	-- pull), a random player follows 5.0-9.9 s later, and the next pair starts 15.2-24.7 s after that.
	firstTeleportMin = 16,
	firstTeleportMax = 21,
	secondTeleportMin = 5,
	secondTeleportMax = 10,
	nextPairMin = 15,
	nextPairMax = 25,
	pairGap = 12, -- a Teleport this soon after the last one is the second of its pair
	-- No Teleport before this, so one Teleport seen twice (cast line and coal damage, or two players on the coals)
	-- or a player walking over the coals does not restart the bar. Kronos minimums: 16.3, 5.0 and 15.2 s.
	firstTeleportGate = 14,
	secondTeleportGate = 3.5,
	nextPairGate = 13,
	coalGap = 3, -- the coals hit every 1.45 s; a player hit after a longer gap has just landed on them
}

local icon = {
	shield = "Spell_Shadow_DetectLesserInvisibility",
	magic = "Spell_Frost_FrostShock",
	dmg = "Spell_Shadow_AntiShadow",
	teleport = "Spell_Arcane_Blink",
}

local syncName = {
	dmg = "DomoAuraDamage"..module.revision,
	magic = "DomoAuraMagic"..module.revision,
	healerDead = "DomoHealerDead",
	eliteDead = "DomoEliteDead",
	teleport = "DomoTeleport"..module.revision,
}

local _, playerClass = UnitClass("player")
local lastTeleport -- time of the first Teleport of a pair, nil after the second
local teleportGate = 0 -- GetTime() before which a Teleport is the one already shown
local coalHit = {} -- player name -> GetTime() of the last coal damage

module.wipemobs = { L["elitename"], L["healername"] }
module.markmobs = { L["elitename"], L["healername"] }
module:RegisterYellEngage(L["engage_trigger"])

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event")
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "Event")
	-- "Majordomo Executus casts Teleport on X." (1.12 splits it by target: you, party, others)
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "SelfEvent")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_BUFF", "Event")
	-- The 1.12.1 client prints no line for his Teleport; 1.14.2 shows the cast (CombatTranslator). On 1.12.1 the
	-- teleported player's first hit from the coals stands in: "X suffers N points of fire damage." (self, party, raid).
	self:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS", "CoalDamage")
	self:RegisterEvent("CHAT_MSG_COMBAT_PARTY_HITS", "CoalDamage")
	self:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLYPLAYER_HITS", "CoalDamage")

	self:ThrottleSync(2, syncName.dmg)
	self:ThrottleSync(2, syncName.magic)
	-- Short, so a late copy of one Teleport (another client's coal hit) cannot hide the next one 5.0 s later;
	-- Teleport() drops such copies itself.
	self:ThrottleSync(1.5, syncName.teleport)
	-- 20 Kronos V fights: a shield every 30 s (the same one every 30 or 60 s), Teleports 5.0 s apart or more
	self:CastSync(29.5, syncName.magic)
	self:CastSync(29.5, syncName.dmg)
	self:CastSync(4.5, syncName.teleport)
	self.nextCastBars = {[L["shield_bar"]] = true, [L["teleport_bar"]] = true}
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Event")

	self.started = nil
	self.hdead = 0
	self.edead = 0
end

function module:OnEngage()
	if self.db.profile.magic or self.db.profile.dmg then
		self:Bar(L["shield_bar"], timer.firstShield, icon.shield)
		self:DelayedMessage(timer.firstShield - 5, L["shield_warn_soon"], "Urgent", nil, nil, true)
	end
	lastTeleport = nil
	teleportGate = GetTime() + timer.firstTeleportGate
	for k in pairs(coalHit) do coalHit[k] = nil end
	if self.db.profile.teleport then
		self:IntervalBar(L["teleport_bar"], timer.firstTeleportMin, timer.firstTeleportMax, icon.teleport)
	end
end

function module:OnDisengage()
end

-- Lines about the player: 1.14.2's CombatTranslator names no target when Teleport hits the player
function module:SelfEvent(msg)
	self:Event(msg, true)
end

function module:Event(msg, onSelf)
	if BigWigs:Reads(msg, L["disabletrigger"]) then
		self:SendBossDeathSync()
	end
	if BigWigs:Reads(msg, L["magic_trigger"]) then
		self:Sync(syncName.magic)
	elseif BigWigs:Reads(msg, L["dmg_trigger"]) then
		self:Sync(syncName.dmg)
	elseif BigWigs:Reads(msg, L["teleport_trigger"]) then
		local _, _, target = BigWigs:Reads(msg, L["teleport_target_trigger"])
		if target == L["you"] or (not target and onSelf) then
			target = UnitName("player")
		end
		if target then
			self:Sync(syncName.teleport .. " " .. target)
		else
			self:Sync(syncName.teleport)
		end
	end
	if BigWigs:Reads(msg, L["healdead"]) or BigWigs:Reads(msg, L["healdead2"]) then
		self:Sync(syncName.healerDead .. " " .. tostring(self.hdead + 1))
	elseif BigWigs:Reads(msg, L["elitedead"]) or BigWigs:Reads(msg, L["elitedead2"]) then
		self:Sync(syncName.eliteDead .. " " .. tostring(self.edead + 1))
	end
end

function module:CoalDamage(msg)
	if not self.engaged then return end
	local _, target
	if BigWigs:Reads(msg, L["teleport_coal_you"]) then
		target = UnitName("player")
	else
		_, _, target = BigWigs:Reads(msg, L["teleport_coal_trigger"])
	end
	if not target then return end
	local now = GetTime()
	local last = coalHit[target]
	coalHit[target] = now
	if not last or now - last > timer.coalGap then
		self:Sync(syncName.teleport .. " " .. target)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == "DomoHealerDead" and rest and rest ~= "" then
		rest = tonumber(rest)
		if rest <= 4 and self.hdead < rest then
			self.hdead = rest
			if self.db.profile.adds then
				self:TriggerEvent("BigWigs_Message", string.format(L["hdeadmsg"], self.hdead), "Positive")
			end
		end
	elseif sync == "DomoEliteDead" and rest and rest ~= "" then
		rest = tonumber(rest)
		if rest <= 4 and self.edead < rest then
			self.edead = rest
			if self.db.profile.adds then
				self:TriggerEvent("BigWigs_Message", string.format(L["edeadmsg"], self.edead), "Positive")
			end
		end
	elseif sync == syncName.magic then
		self:MagicShield()
	elseif sync == syncName.dmg then
		self:DamageShield()
	elseif sync == syncName.teleport then
		self:Teleport(rest)
	end
end

function module:Teleport(target)
	local now = GetTime()
	if now < teleportGate then return end
	local second = lastTeleport and now - lastTeleport < timer.pairGap
	lastTeleport = not second and now or nil
	teleportGate = now + (second and timer.nextPairGate or timer.secondTeleportGate)
	if not self.db.profile.teleport then return end
	if target and target ~= "" then
		self:Message(string.format(L["teleport_warn_target"], target), "Important")
	else
		self:Message(L["teleport_warn"], "Important")
	end
	if second then
		self:IntervalBar(L["teleport_bar"], timer.nextPairMin, timer.nextPairMax, icon.teleport)
	else
		self:IntervalBar(L["teleport_bar"], timer.secondTeleportMin, timer.secondTeleportMax, icon.teleport)
	end
end

function module:MagicShield()
	if self.db.profile.magic then
		self:RemoveBar(L["shield_bar"])
		self:Message(L["magic_warn"])
		if playerClass == "MAGE" or playerClass == "WARLOCK" then
			if self.db.profile.bigicon then
				self:WarningSign(icon.magic, timer.shieldDuration)
			end
			if self.db.profile.sounds then
				self:Sound("stopcasting")
				self:DelayedSound(timer.shieldDuration - 1, "gogogo")
			end
		end 
		self:Bar(L["magic_bar"], timer.shieldDuration, icon.magic)
	end
	if self.db.profile.magic or self.db.profile.dmg then
		self:DelayedBar(timer.shieldDuration, L["shield_bar"], timer.shieldInterval - timer.shieldDuration, icon.shield)
		self:DelayedMessage(timer.shieldInterval - 5, L["shield_warn_soon"], "Urgent", nil, nil, true)
	end
end

function module:DamageShield()
	if self.db.profile.dmg then
		self:RemoveBar(L["shield_bar"])
		self:Message(L["dmg_warn"], "Attention")
		if playerClass == "WARRIOR" or playerClass == "ROGUE" then
			if self.db.profile.bigicon then
				self:WarningSign(icon.dmg, timer.shieldDuration)
			end
			if self.db.profile.sounds then
				self:Sound("meleeout")
				self:DelayedSound(timer.shieldDuration - 1, "gogogo")
			end
		end
		self:Bar(L["dmg_bar"], timer.shieldDuration, icon.dmg)
	end
	if self.db.profile.magic or self.db.profile.dmg then
		self:DelayedBar(timer.shieldDuration, L["shield_bar"], timer.shieldInterval - timer.shieldDuration, icon.shield)
		self:DelayedMessage(timer.shieldInterval - 5, L["shield_warn_soon"], "Urgent", nil, nil, true)
	end
end
