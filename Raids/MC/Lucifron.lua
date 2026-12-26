
local module, L = BigWigs:ModuleDeclaration("Lucifron", "Molten Core")

module.revision = 20057
module.enabletrigger = module.translatedName

module.toggleoptions = {"bigicon", "sounds", "adds", "curse", "doom", "icon", "shock", "mc", "bosskill"}

module.defaultDB = {
	adds = false,
}

L:RegisterTranslations("enUS", function() return {
	cmd = "Lucifron",

	adds_cmd = "adds",
	adds_name = "Dead adds counter",
	adds_desc = "Announces dead Flamewaker Protectors",

	mc_cmd = "mc",
	mc_name = "Dominate Mind",
	mc_desc = "Alert when someone is mind controlled.",

	curse_cmd = "curse",
	curse_name = "Lucifron's Curse alert",
	curse_desc = "Warn for Lucifron's Curse",

	doom_cmd = "doom",
	doom_name = "Impending Doom alert",
	doom_desc = "Warn for Impending Doom",

	shock_cmd = "shock",
	shock_name = "Shadow Shock alert",
	shock_desc  = "Warn for Shadow Shock",

	icon_cmd = "icon",
	icon_name = "Raid icon on Mind Control",
	icon_desc = "Place raid icon on the MC'd person (requires promoted or higher)",
	
	bigicon_cmd = "bigicon",
	bigicon_name = "Sheep big icon alert",
	bigicon_desc = "Shows a big icon when you should sheep",
	
	sounds_cmd = "sounds",
	sounds_name = "Sheep sound alert",
	sounds_desc = "Sound effect when you should sheep",
	
	curse_trigger = "afflicted by Lucifron",
	curse_cast_trigger = "^Lucifron casts Lucifron's Curse",
	curse_trigger2 = "Lucifron's Curse was resisted",
	
	doom_trigger = "afflicted by Impending Doom",
	doom_cast_trigger = "^Lucifron casts Impending Doom",
	doom_trigger2 = "Impending Doom was resisted",
	doom_warn_soon = "5 seconds until Impending Doom!",
	doom_warn_now = "Impending Doom - 15 seconds until next!",
	doom_bar = "Impending Doom",
	
	shock_trigger = "Shadow Shock hits/crits",
	shock_trigger2 = "Shadow Shock was resisted",
	shock_bar = "Shadow Shock",
		
	curse_warn_soon = "5 seconds until Lucifron's Curse!",
	curse_warn_now = "Lucifron's Curse - 20 seconds until next!",
	curse_bar = "Lucifron's Curse",
	
	mindcontrolyou_trigger = "You are afflicted by Dominate Mind.",
	mindcontrolother_trigger = "(.*) is afflicted by Dominate Mind.",
	mindcontrolyouend_trigger = "Dominate Mind fades from you.",
	mindcontrolotherend_trigger = "Dominate Mind fades from (.*).",
	deathyou_trigger = "You die.",
	deathother_trigger = "(.*) dies.",
	mindcontrol_message = "%s is mindcontrolled!",
	mindcontrol_message_you = "You are mindcontrolled!",
	mindcontrol_bar = "MC: %s",
	
	deadaddtrigger = "Flamewaker Protector dies",
	add_name = "Flamewaker Protector",
	addmsg = "%d/2 Flamewaker Protectors dead!",
} end)

local timer = {
	-- {earliest, latest}: 18 Kronos V kills, July to December 2026. The first ones count from the pull.
	curse = {20.5, 24},
	firstCurse = {8, 15},
	doom = 20,
	firstDoom = {2, 10},
	mc = 15,
	sheep = 0.7,
}

local icon = {
	curse = "Spell_Shadow_BlackPlague",
	doom = "Spell_Shadow_NightOfTheDead",
	mc = "Spell_Shadow_ShadowWordDominate",
	sheep = "Spell_Nature_Polymorph",
}

local syncName = {
	curse = "LucifronCurseRep"..module.revision,
	doom = "LucifronDoomRep"..module.revision,
	shock = "LucifronShock"..module.revision,
	mc = "LucifronMC"..module.revision.."_",
	mcEnd = "LucifronMCEnd"..module.revision.."_",
	add = "LucifronAddDead",
}

local _, playerClass = UnitClass("player")
module.wipemobs = { L["add_name"] }
module.markmobs = { L["add_name"] }

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLY_DEATH", "Event")
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH", "Event")

	self:ThrottleSync(0.5, syncName.mc .. "(.*)")
	self:ThrottleSync(0.5, syncName.mcEnd .. "(.*)")
	self:ThrottleSync(5, syncName.curse)
	self:ThrottleSync(5, syncName.shock)
	self:ThrottleSync(5, syncName.doom)
	self:CastSync(20, syncName.curse)
	self:CastSync(19.5, syncName.doom)
	self.nextCastBars = {[L["curse_bar"]] = true, [L["doom_bar"]] = true}
end

function module:OnSetup()
	self.started = nil
	self.protector = 0
end

function module:OnEngage()
	if self.db.profile.curse then
		self:DelayedMessage(timer.firstCurse[1] - 5, L["curse_warn_soon"], "Attention", nil, nil, true)
		self:IntervalBar(L["curse_bar"], timer.firstCurse[1], timer.firstCurse[2], icon.curse)
	end
	if self.db.profile.doom then
		self:IntervalBar(L["doom_bar"], timer.firstDoom[1], timer.firstDoom[2], icon.doom)
	end
	self:Sync("LucifronShock")
	if UnitName("target") == "Lucifron" and BigWigsK5Compat:IsRaidLeaderOrOfficer() then
		BigWigs:KTM_SetTarget("Lucifron")
	end
end

function module:OnDisengage()
end

function module:Event(msg)
	local _,_,mindcontrolother,_ = BigWigs:Reads(msg, L["mindcontrolother_trigger"])
	local _,_,mindcontrolotherend,_ = BigWigs:Reads(msg, L["mindcontrolotherend_trigger"])
	local _,_,mindcontrolotherdeath,_ = BigWigs:Reads(msg, L["deathother_trigger"])
	if (BigWigs:Reads(msg, L["curse_cast_trigger"]) or (BigWigs:Reads(msg, L["curse_trigger"])) or (BigWigs:Reads(msg, L["curse_trigger2"]))) then
		self:Sync(syncName.curse)
	elseif (BigWigs:Reads(msg, L["doom_cast_trigger"]) or (BigWigs:Reads(msg, L["doom_trigger"])) or (BigWigs:Reads(msg, L["doom_trigger2"]))) then
		self:Sync(syncName.doom)
	elseif ((BigWigs:Reads(msg, L["shock_trigger"])) or (BigWigs:Reads(msg, L["shock_trigger2"]))) then
		self:Sync(syncName.shock)
	elseif BigWigs:Reads(msg, L["mindcontrolyou_trigger"]) then
		self:Sync(syncName.mc .. UnitName("player"))
	elseif BigWigs:Reads(msg, L["mindcontrolyouend_trigger"]) then
		self:Sync(syncName.mcEnd .. UnitName("player"))
	elseif BigWigs:Reads(msg, L["deathyou_trigger"]) then
		self:Sync(syncName.mcEnd .. UnitName("player"))
	elseif mindcontrolother then
		self:Sync(syncName.mc .. mindcontrolother)
		if self.db.profile.icon then
			self:TriggerEvent("BigWigs_SetRaidIcon", mindcontrolother)
		end
		if playerClass == "MAGE" then
			if self.db.profile.bigicon then
				self:WarningSign(icon.sheep, timer.sheep)
			end
			if self.db.profile.sounds then
				self:Sound("Info")
			end
		end
	elseif mindcontrolotherend then
		self:Sync(syncName.mcEnd .. mindcontrolotherend)
		self:TriggerEvent("BigWigs_RemoveRaidIcon")
	elseif mindcontrolotherdeath then
		self:Sync(syncName.mcEnd .. mindcontrolotherdeath)
	end
	if BigWigs:Reads(msg, L["deadaddtrigger"]) then
		self:Sync(syncName.add .. " " .. tostring(self.protector + 1))
	else
		local _,_,mindcontrolotherdeath,_ = BigWigs:Reads(msg, L["deathother_trigger"])
		if mindcontrolotherdeath then
			self:Sync(syncName.mcEnd .. mindcontrolotherdeath)
		end
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.curse and self.db.profile.curse then
		self:DelayedMessage(timer.curse[1] - 5, L["curse_warn_soon"], "Attention", nil, nil, true)
		self:IntervalBar(L["curse_bar"], timer.curse[1], timer.curse[2], icon.curse)
	elseif sync == syncName.doom and self.db.profile.doom then
		self:DelayedMessage(timer.doom - 5, L["doom_warn_soon"], "Attention", nil, nil, true)
		self:Bar(L["doom_bar"], timer.doom, icon.doom)
	elseif sync == syncName.shock and self.db.profile.shock then
	elseif string.find(sync, syncName.mc) then
		if self.db.profile.mc then
			chosenone = string.sub(sync,17)
			if chosenone == UnitName("player") then
				self:Message(L["mindcontrol_message_you"], "Attention")
				self:Bar(string.format(L["mindcontrol_bar"], UnitName("player")), timer.mc, icon.mc)
			else
				self:Bar(string.format(L["mindcontrol_bar"], chosenone .. " >Click Me!<"), timer.mc, icon.mc)
				self:SetCandyBarOnClick("BigWigsBar "..string.format(L["mindcontrol_bar"], chosenone .. " >Click Me!<"), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, chosenone)
				self:Message(string.format(L["mindcontrol_message"], chosenone), "Urgent")
			end
		end
	elseif string.find(sync, syncName.mcEnd) then
		if self.db.profile.mc then
			luckyone = string.sub(sync,20)
			self:RemoveBar(string.format(L["mindcontrol_bar"], luckyone .. " >Click Me!<"))
			self:TriggerEvent("BigWigs_RemoveRaidIcon")
		end
	elseif sync == syncName.add and rest and rest ~= "" then
		rest = tonumber(rest)
		if rest <= 4 and self.protector < rest then
			self.protector = rest
			if self.db.profile.adds then
				self:Message(string.format(L["addmsg"], self.protector), "Positive")
			end
		end
	end
end
