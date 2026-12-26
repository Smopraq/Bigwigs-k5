
local module, L = BigWigs:ModuleDeclaration("Baron Geddon", "Molten Core")

module.revision = 20054
module.enabletrigger = module.translatedName
module.wipemobs = nil
module.toggleoptions = {"sounds", "bigicon", "inferno", "service", "bomb", "mana", "announce", "icon", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Baron",

	service_cmd = "service",
	service_name = "Last Service warning",
	service_desc = "Timer bar for Geddon's last service.",

	inferno_cmd = "inferno",
	inferno_name = "Inferno alert",
	inferno_desc = "Timer bar for Geddon's Inferno.",

	bombtimer_cmd = "bombtimer",
	bombtimer_name = "Living Bomb timers",
	bombtimer_desc = "Shows a 8 second bar for when the bomb goes off at the target.",

	bomb_cmd = "bomb",
	bomb_name = "Living Bomb alert",
	bomb_desc = "Warn when players are the bomb",

	mana_cmd = "manaignite",
	mana_name = "Ignite Mana alert",
	mana_desc = "Shows timers for Ignite Mana and announce to dispel it",

	icon_cmd = "icon",
	icon_name = "Raid Icon on bomb",
	icon_desc = "Put a Raid Icon on the person who's the bomb. (Requires assistant or higher)",

	announce_cmd = "whispers",
	announce_name = "Whisper to Bomb targets",
	announce_desc = "Sends a whisper to players targetted by Living Bomb. (Requires assistant or higher)",
	
	bigicon_cmd = "Bigicon",
	bigicon_name = "Bomb on you big icon alert",
	bigicon_desc = "Shows a big icon when you are the bomb",
	
	sounds_cmd = "sounds",
	sounds_name = "Bomb RunAway sound alert",
	sounds_desc = "Sound effect when you are the bomb",	
		
	inferno_trigger = "Baron Geddon is afflicted by Inferno",
	inferno_trigger2 = "Baron Geddon gains Inferno",
	inferno_bar = "Inferno CD",
	inferno_channel = "Inferno",
	nextinferno_message = "Inferno soon!",
	inferno_message = "Inferno for 8 seconds!",

	bomb_cast_trigger = "^Baron Geddon casts Living Bomb",
	ignite_cast_trigger = "^Baron Geddon casts Ignite Mana",

	service_trigger = "one last service",
	service_message = "Last Service! Baron Geddon exploding in 8 seconds!",
	service_bar = "Last Service",
	
	bombyou_trigger = "You are afflicted by Living Bomb.",
	bombother_trigger = "(.*) is afflicted by Living Bomb.",
	bombyouend_trigger = "Living Bomb fades from you.",
	bombotherend_trigger = "Living Bomb fades from (.*).",
	
	ignitemana_trigger = "afflicted by Ignite Mana",	
	ignitemana_trigger1 = "afflicted by Ignite Mana",
	ignitemana_trigger2 = "Ignite Mana was resisted",
	ignite_message = "Dispel NOW!",
	ignite_bar = "Ignite Mana CD",
	
	bomb_message_you = "You are the bomb!",
	bomb_message_youscreen = "You are the bomb!",
	bomb_message_other = "%s is the bomb!",
	bomb_onme = "Living Bomb on ",
	bomb_bar = "Living Bomb: %s",
	bomb_bar1 = "Living Bomb: %s",
	nextbomb_bar = "Living Bomb CD",
	deathyou_trigger = "You die.",
} end)

local timer = {
	bomb = 8,
	inferno = 8,
	-- {earliest, latest}: 21 Kronos V fights, July to December 2026. The first ones count from the pull,
	-- the next ones from the cast before.
	firstBomb = {10.5, 24},
	nextBomb = {10.5, 25},
	firstInferno = {20.5, 33},
	nextInferno = {20.5, 35},
	firstIgnite = {24, 34},
	nextIgnite = {25.5, 33},
	service = 8,
}
local icon = {
	bomb = "Inv_Enchant_EssenceAstralSmall",
	inferno = "Spell_Fire_Incinerate",
	ignite = "Spell_Fire_Incinerate",
	service = "Spell_Fire_SelfDestruct",
}
local syncName = {
	bomb = "GeddonBomb"..module.revision,
	bombStop = "GeddonBombStop"..module.revision,
	inferno = "GeddonInferno"..module.revision,
	ignite = "GeddonManaIgnite"..module.revision,
	service = "GeddonService"..module.revision,
}

local firstinferno = true
local firstignite = true
local firstbomb = true

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Event")
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")

	self:ThrottleSync(5, syncName.bomb)
	self:ThrottleSync(3, syncName.bombStop)
	self:ThrottleSync(4, syncName.service)
	self:ThrottleSync(4, syncName.ignite)
	self:ThrottleSync(15, syncName.inferno)
	self:CastSync(10, syncName.bomb)
	self:CastSync(25, syncName.ignite)
	self:CastSync(20, syncName.inferno)
	self.nextCastBars = {[L["inferno_bar"]] = true, [L["ignite_bar"]] = true, [L["nextbomb_bar"]] = true}
end

function module:OnSetup()
	self.started = nil
	firstinferno = true
	firstignite = true
	firstbomb = true
	bombt = 0
end

function module:OnEngage()
	self:Inferno()
	self:ManaIgnite()
	self:NextBomb()
end

function module:OnDisengage()
end

function module:Event(msg)
	local _,_, bombother, mcverb = BigWigs:Reads(msg, L["bombother_trigger"])
	local _,_, bombotherend, mcverb = BigWigs:Reads(msg, L["bombotherend_trigger"])
	if BigWigs:Reads(msg, L["bombyou_trigger"]) then
		self:Sync(syncName.bomb)
		if self.db.profile.bomb then
			self:Bar(string.format(L["bomb_bar1"], UnitName("player")), timer.bomb, icon.bomb, true, "red")
			self:Message(L["bomb_message_youscreen"], "Attention")
			if self.db.profile.sounds then
				self:Sound("RunAway")
			end
			if self.db.profile.bigicon then
				self:WarningSign("Spell_Shadow_MindBomb", timer.bomb)
			end
			self:SendSay(L["bomb_onme"] .. UnitName("player") .. "!")
		end
		if self.db.profile.icon then
			self:Icon(UnitName("player"))
		end
	elseif BigWigs:Reads(msg, L["bombyouend_trigger"]) then
		self:RemoveBar(string.format(L["bomb_bar1"], UnitName("player")))
		self:Sync(syncName.bombStop)
	elseif BigWigs:Reads(msg, L["deathyou_trigger"]) then
		self:RemoveBar(string.format(L["bomb_bar1"], UnitName("player")))
	elseif bombother then
		bombt = bombother
		self:Sync(syncName.bomb)
		if self.db.profile.bomb then
			self:Bar(string.format(L["bomb_bar"], bombother), timer.bomb, icon.bomb, true, "red")
			self:Message(string.format(L["bomb_message_other"], bombother), "Attention")
		end
		if self.db.profile.icon then
			self:TriggerEvent("BigWigs_SetRaidIcon", bombother)
		end
		if self.db.profile.announce then
			self:TriggerEvent("BigWigs_SendTell", bombother, L["bomb_message_you"])
		end
	elseif bombotherend then
		self:RemoveBar(string.format(L["bomb_bar"], bombotherend))
		self:TriggerEvent("BigWigs_RemoveRaidIcon")
	elseif BigWigs:Reads(msg, L["bomb_cast_trigger"]) then
		self:Sync(syncName.bomb)
	elseif (BigWigs:Reads(msg, L["ignite_cast_trigger"]) or BigWigs:Reads(msg, L["ignitemana_trigger1"]) or BigWigs:Reads(msg, L["ignitemana_trigger2"])) then
		self:Sync(syncName.ignite)
	end
	if BigWigs:Reads(msg, L["service_trigger"]) and self.db.profile.service then
		self:Sync(syncName.service)
	end
	if BigWigs:Reads(msg, L["inferno_trigger"]) or BigWigs:Reads(msg, L["inferno_trigger2"]) then
		BigWigs:DebugMessage("inferno trigger")
		self:Sync(syncName.inferno)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.bomb then
		self:NextBomb()
	elseif sync == syncName.inferno then
		self:Inferno()
	elseif sync == syncName.ignite then
		self:ManaIgnite()
	elseif sync == syncName.bombStop and self.db.profile.bomb then
		self:RemoveBar(string.format(L["bomb_bar"], bombt))
	elseif sync == syncName.service and self.db.profile.service then
		self:Service()
	end
end

function module:Inferno()
	if self.db.profile.inferno then
	self:RemoveBar(string.format(L["inferno_bar"]))
		if firstinferno == true then
			self:IntervalBar(L["inferno_bar"], timer.firstInferno[1], timer.firstInferno[2], icon.inferno, true, "blue")
			self:DelayedMessage(timer.firstInferno[1] - 3, L["nextinferno_message"], "Urgent", nil, nil, true)
			self:DelayedSound(timer.firstInferno[1] - 2, "meleeout")
			firstinferno = false
		else
			self:Bar(L["inferno_channel"], timer.inferno, icon.inferno, true, "blue")
			self:DelayedSound(timer.inferno - 1, "gogogo")
			self:Message(L["inferno_message"], "Important")
			self:DelayedIntervalBar(timer.inferno, L["inferno_bar"], timer.nextInferno[1] - timer.inferno, timer.nextInferno[2] - timer.inferno, icon.inferno, true, "blue")
			self:DelayedMessage(timer.nextInferno[1] - 3, L["nextinferno_message"], "Urgent", nil, nil, true)
			self:DelayedSound(timer.nextInferno[1] - 2, "meleeout")
		end
	end
end

function module:ManaIgnite()
	if self.db.profile.mana then
		if not firstignite then
			self:Message(L["ignite_message"], "Important")
			self:IntervalBar(L["ignite_bar"], timer.nextIgnite[1], timer.nextIgnite[2], icon.ignite, true, "white")
		else
			self:IntervalBar(L["ignite_bar"], timer.firstIgnite[1], timer.firstIgnite[2], icon.ignite, true, "white")
		end
		firstignite = false
	end
end

function module:NextBomb()
	if self.db.profile.bomb then
		self:RemoveBar(L["nextbomb_bar"])
		if firstbomb then
			self:IntervalBar(L["nextbomb_bar"], timer.firstBomb[1], timer.firstBomb[2], icon.bomb, true, "yellow")
			firstbomb = false
		else
			self:DelayedIntervalBar(timer.bomb, L["nextbomb_bar"], timer.nextBomb[1] - timer.bomb, timer.nextBomb[2] - timer.bomb, icon.bomb, true, "yellow")
		end
	end
end

function module:Service()
	if self.db.profile.service then
		self:Bar(L["service_bar"], timer.service, icon.service, true, "black")
		self:Message(L["service_message"], "Important")
	end
end