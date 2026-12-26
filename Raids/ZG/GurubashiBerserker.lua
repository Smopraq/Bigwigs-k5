-- Gurubashi Berserker: Thunderclap 5s after pull, Intimidating Roar first 15s then every 25s.
local module, L = BigWigs:ModuleDeclaration("Gurubashi Berserker", "Zul'Gurub")

module.revision = 20052
module.enabletrigger = module.translatedName
module.toggleoptions = {"fear", "thunderclap"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = "Berserker",

	fear_cmd = "fear",
	fear_name = "Intimidating Roar timer",
	fear_desc = "Show a timer for Intimidating Roar",

	thunderclap_cmd = "thunderclap",
	thunderclap_name = "Thunderclap timer",
	thunderclap_desc = "Show a timer for the first Thunderclap",

	fear_bar = "Intimidating Roar",
	thunderclap_bar = "Thunderclap",

	trigger_afflicted = "afflicted by Intimidating Roar",
	trigger_immune = "Intimidating Roar fail* * immune",
	trigger_resisted = "Intimidating Roar was resisted",
} end )

local timer = {
	firstFear = 15,
	fear = 25,
	thunderclap = 5,
}

local icon = {
	fear = "Ability_GolemThunderClap",
	thunderclap = "Ability_ThunderClap",
}

local syncName = {
	fear = "BerserkerFear"..module.revision,
}

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")

	self:ThrottleSync(2, syncName.fear)
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
end

function module:OnEngage()
	if self.db.profile.thunderclap then
		self:Bar(L["thunderclap_bar"], timer.thunderclap, icon.thunderclap)
	end
	if self.db.profile.fear then
		self:Bar(L["fear_bar"], timer.firstFear, icon.fear)
	end
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	BigWigs:CheckForBossDeath(msg, self)
end

function module:Event(msg)
	if BigWigs:Reads(msg, L["trigger_afflicted"]) or BigWigs:Reads(msg, L["trigger_immune"]) or BigWigs:Reads(msg, L["trigger_resisted"]) then
		self:Sync(syncName.fear)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.fear and self.db.profile.fear then
		-- re-sync to the real cast
		self:Bar(L["fear_bar"], timer.fear, icon.fear)
	end
end
