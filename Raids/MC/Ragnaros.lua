
local module, L = BigWigs:ModuleDeclaration("Ragnaros", "Molten Core")

module.revision = 20057
module.enabletrigger = module.translatedName
module.toggleoptions = {"bigicon", "sounds", "lava", "start", "aoeknock", "submerge", "emerge", "adds", "bosskill"}

module.defaultDB = {
	adds = false,
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Ragnaros",

	start_cmd = "start",
	start_name = "Start",
	start_desc = "Starts a bar for estimating the beginning of the fight.",

	emerge_cmd = "emerge",
	emerge_name = "Emerge alert",
	emerge_desc = "Warn for Ragnaros Emerge",

	adds_cmd = "adds",
	adds_name = "Son of Flame",
	adds_desc = "Warn when a son dies",

	submerge_cmd = "submerge",
	submerge_name = "Submerge alert",
	submerge_desc = "Warn for Ragnaros Submerge",

	aoeknock_cmd = "aoeknock",
	aoeknock_name = "Knockback alert",
	aoeknock_desc = "Warn for Wrath of Ragnaros knockback",

	bigicon_cmd = "bigicon",
	bigicon_name = "Alerts with Big Icons",
	bigicon_desc = "Shows a big icon when you are standing in the fire or knockback soon or knockback happened",
	
	sounds_cmd = "sounds",
	sounds_name = "Knockback soon and happened sound alert",
	sounds_desc = "Sound effect for knockback",
	
	lava_cmd = "Lava",
	lava_name = "Stand in lava alert",
	lava_desc = "Shows a big icon when you are standing in the fire",	
	
	engage_trigger = "^now for you",
	engage_soon_trigger1 = "impudent whelps",
	engage_soon_trigger2 = "awakened me too soon",
	engage_soon_trigger3 = "allowed these insects",
	nomana_message = "No mana allowed near tanks or Melee",
	FR_message = "Tanks, do you have 315FR?",
	
	hammer_trigger = "by fire be purged",

	fight_trigger = "^Ragnaros hits/crits/misses/attacks",
	knockback_trigger = "^taste",	
	knockback_message = "Knockback!",
	knockback_soon_message = "Melee OUT!",
	knockback_bar = "AoE knockback",
	
	emerge_soon_message = "15 sec until Ragnaros emerges!",
	emerge_message = "Ragnaros emerged, 3 minutes until submerge!",
	emerge_bar = "Ragnaros emerge",

	submerge_trigger = "^come forth",
	submerge_trigger2 = "cannot defeat * living flame",	
	submerge_60sec_message = "60 sec to submerge!",
	submerge_30sec_message = "30 sec to submerge!",
	submerge_10sec_message = "10 sec to submerge!",
	submerge_5sec_message = "5 sec to submerge!",
	submerge_message = "Ragnaros submerged. Incoming Sons of Flame!",
	submerge_bar = "Ragnaros submerge",

	sonDies = "Son of Flame dies.",
	sonsdeadwarn = "%d/8 Sons of Flame dead!",

	lava_trigger = "health for swimming in lava",

	["Combat"] = true,
} end)

local timer = {
	emerge_soon1 = 81,
	emerge_soon2 = 51,
	emerge_soon3 = 29,
	hammer_of_ragnaros = 11,
	emerge = 90,
	submerge = 180,
	knockback = 25,
	-- After he comes back his knockback timer goes on where it stopped when he submerged: 3 to 8 s after the emerge
	-- for what was left of the 25 s (two logged ones: 7.1 and 7.5 s with nothing left).
	afterEmergeMin = 3,
	afterEmergeMax = 8,
	lava = 1,
}

local icon = {
	emerge_soon = "Inv_Hammer_Unique_Sulfuras",
	hammer_of_ragnaros = "Spell_Fire_Incinerate",
	emerge = "Spell_Fire_Volcano",
	submerge = "Spell_Fire_SelfDestruct",
	knockback = "Spell_Fire_SoulBurn",
	knockbackWarn = "Ability_Rogue_Sprint",
	lava = "Spell_Fire_Incinerate",
}

local syncName = {
	knockback = "RagnarosKnockback"..module.revision,
	sonDiesSync = "RagnarosSonDies"..module.revision,
	submerge = "RagnarosSubmerge"..module.revision,
	emerge = "RagnarosEmerge"..module.revision,
}

local lastKnockback = nil -- time of the last real knockback
local knockbackLeft = nil -- what was left of its 25 s when he submerged
local sonsdead = 0
local phase = nil
module.wipemobs = { L["adds_name"] }
module.markmobs = { L["adds_name"] }
-- The proximity frame is open for the whole fight (OnEngage; Core.lua Disengage closes it on a kill or wipe), at
-- 20 yards or more: his targeted knockback (Intense Heat 21155) hits everybody within 20 yards of its target
-- (1.12.1 SpellRadius.dbc). Silent like Sapphiron and Kel'Thuzad: the melee stand together.
module.proximityRange = 20 -- the lowest distance for this fight (Plugins/Proximity.lua)
module.proximitySilent = true

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "Event")
	self:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS", "Event")
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Event")

	self:ThrottleSync(5, syncName.knockback)
	self:ThrottleSync(5, syncName.emerge)
	-- 19 Kronos V kills: 22.1 s is the shortest gap; he submerges and emerges every 270 s
	self:CastSync(21.5, syncName.knockback)
	self:CastSync(265, syncName.submerge)
	self:CastSync(265, syncName.emerge)
	self.nextCastBars = {[L["knockback_bar"]] = true}

	-- his first melee line starts the first knockback bar, whoever has him targeted
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_SELF_MISSES", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_PARTY_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_PARTY_MISSES", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_HITS", "Melee")
	self:RegisterEvent("CHAT_MSG_COMBAT_CREATURE_VS_CREATURE_MISSES", "Melee")
end

function module:OnSetup()
	self.started = nil
	lastKnockback = nil
	knockbackLeft = nil
	phase = nil
	self.barstarted = false
	sonsdead = 0
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Event")
end

function module:OnEngage()
	-- joined late: the bars start shortened by the time already fought
	if not phase and (self.engageOffset or 0) > 10 then self:Emerge() end
	sonsdead = 0
	self:Proximity()
	if UnitName("target") == "Ragnaros" and BigWigsK5Compat:IsRaidLeaderOrOfficer() then
		BigWigs:KTM_SetTarget("Ragnaros")
	end
end

function module:OnDisengage()

end

function module:Event(msg)
	if BigWigs:Reads(msg, L["lava_trigger"]) and self.db.profile.lava and self.db.profile.bigicon then
		self:WarningSign(icon.lava, timer.lava)
	end
	BigWigs:CheckForBossDeath(msg, self)
	if BigWigs:Reads(msg, L["sonDies"]) then
		self:Sync(syncName.sonDiesSync .. " " .. tostring(sonsdead + 1))
	end
	if BigWigs:Reads(msg, L["knockback_trigger"]) and self.db.profile.aoeknock then
		self:Sync(syncName.knockback)
	elseif BigWigs:Reads(msg, L["submerge_trigger"]) or BigWigs:Reads(msg, L["submerge_trigger2"]) then
		self:Sync(syncName.submerge)
	elseif BigWigs:Reads(msg, L["engage_trigger"]) then
		self:SendEngageSync()
	elseif BigWigs:Reads(msg, L["engage_soon_trigger1"]) and self.db.profile.start then
		self:Bar(L["Combat"], timer.emerge_soon1, icon.emerge_soon)
		self.barstarted = true
	elseif BigWigs:Reads(msg, L["engage_soon_trigger2"]) and self.db.profile.start and not self.barstarted then
		self:Bar(L["Combat"], timer.emerge_soon2, icon.emerge_soon)
		self.barstarted = true
		self:Message(L["nomana_message"], "Attention")
		self:Message(L["FR_message"], "Attention")
	elseif BigWigs:Reads(msg, L["engage_soon_trigger3"]) and self.db.profile.start and not self.barstarted then
		self:Bar(L["Combat"], timer.emerge_soon3, icon.emerge_soon)
	elseif BigWigs:Reads(msg, L["hammer_trigger"]) then
	end
end

function module:Melee(msg)
	if not phase and BigWigs:Reads(msg, L["fight_trigger"]) then
		self:Sync(syncName.emerge)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.sonDiesSync and rest and rest ~= "" then
		rest = tonumber(rest)
		if rest <= 8 and sonsdead < rest then
			sonsdead = rest
			if self.db.profile.adds then
				self:Message(string.format(L["sonsdeadwarn"], sonsdead), "Positive")
			end
			if sonsdead == 8 then
			end
		end
	elseif sync == syncName.knockback then
		self:Knockback()
	elseif sync == syncName.submerge then
		self:Submerge()
	elseif sync == syncName.emerge and phase ~= "emerged" then
		self:Emerge()
	end
end

function module:Submerge()
	phase = "submerged"
	self:CancelScheduledEvent("bwragnarosaekbwarn")
	knockbackLeft = lastKnockback and timer.knockback - (GetTime() - lastKnockback)
	self:RemoveBar(L["knockback_bar"])
	self:CancelDelayedMessage(L["knockback_soon_message"])
	self:CancelDelayedWarningSign(icon.knockbackWarn)
	self:CancelDelayedSound("meleeout")
	self:RemoveWarningSign(icon.knockbackWarn, true)
	self:DelayedSync(timer.emerge, syncName.emerge)
	if self.db.profile.submerge then
		self:Message(L["submerge_message"], "Important")
	end
	if self.db.profile.emerge then
		self:Bar(L["emerge_bar"], timer.emerge, icon.emerge, true, "white")
		self:DelayedMessage(timer.emerge - 15, L["emerge_soon_message"], "Urgent", nil, nil, true)
	end
end

function module:Emerge()
	local again = phase == "submerged"
	phase = "emerged"
	self:CancelDelayedSync(syncName.emerge)
	self:CancelDelayedMessage(L["emerge_soon_message"])
	self:RemoveBar(L["emerge_bar"])
	self:BarCast(L["knockback_bar"], false)
	if not again then
		self:NextKnockback(timer.knockback, timer.knockback)
	elseif knockbackLeft then
		self:NextKnockback(math.max(knockbackLeft + timer.afterEmergeMin, 1), knockbackLeft + timer.afterEmergeMax)
	end
	if self.db.profile.emerge then
		self:Message(L["emerge_message"], "Attention")
	end
	if self.db.profile.submerge then
		self:Bar(L["submerge_bar"], timer.submerge, icon.submerge, true, "white")
		self:DelayedMessage(timer.submerge - 60, L["submerge_60sec_message"], "Attention", nil, nil, true)
		self:DelayedMessage(timer.submerge - 30, L["submerge_30sec_message"], "Attention", nil, nil, true)
		self:DelayedMessage(timer.submerge - 10, L["submerge_10sec_message"], "Attention", nil, nil, true)
		self:DelayedMessage(timer.submerge - 5, L["submerge_5sec_message"], "Attention", nil, nil, true)
	end
end

function module:Knockback()
	if phase == "submerged" then
		self:Emerge()
	end
	phase = "emerged"
	lastKnockback = GetTime()
	if self.db.profile.aoeknock then
		self:Message(L["knockback_message"], "Important")
		self:RemoveWarningSign(icon.knockbackWarn, true)
	end
	self:NextKnockback(timer.knockback, timer.knockback)
end

function module:NextKnockback(earliest, latest)
	if not self.db.profile.aoeknock then return end
	if latest > earliest then
		self:IntervalBar(L["knockback_bar"], earliest, latest, icon.knockback, true, "blue")
	else
		self:Bar(L["knockback_bar"], earliest, icon.knockback, true, "blue")
	end
	local warn = math.max(earliest - 6, 0.1)
	self:DelayedMessage(warn, L["knockback_soon_message"], "Urgent")
	if self.db.profile.sounds then
		self:Sound("Info")
		self:DelayedSound(warn, "meleeout")
	end
	if self.db.profile.bigicon then
		self:DelayedWarningSign(warn, icon.knockbackWarn, 20)
	end
end
