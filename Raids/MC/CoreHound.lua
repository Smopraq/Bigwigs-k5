-- Ancient Core Hound: one random debuff per hound (vmangos: first 12-15s after pull, then every 14-24s).
local module, L = BigWigs:ModuleDeclaration("Ancient Core Hound", "Molten Core")

module.revision = 20052
module.enabletrigger = module.translatedName
module.toggleoptions = {"debuff"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = "CoreHound",

	debuff_cmd = "debuff",
	debuff_name = "Debuff timer",
	debuff_desc = "Show a timer for the hound's random debuff",

	debuff_bar = "Debuff",
	trigger_afflicted = "afflicted by %s",
	trigger_immune = "%s fail* * immune",
	trigger_resisted = "%s was resisted",
} end )

local timer = {
	firstDebuff = {12, 15},
	debuff = {14, 24},
}

local icon = {
	debuff = "Spell_Shadow_UnholyFrenzy",
}

local syncName = {
	debuff = "CoreHoundDebuff"..module.revision,
}

-- Each hound has exactly one of these.
local debuffs = {
	"Ancient Dread",
	"Ancient Despair",
	"Ground Stomp",
	"Cauterizing Flames",
	"Withering Heat",
	"Ancient Hysteria",
}

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")

	self:ThrottleSync(2, syncName.debuff)
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
end

function module:OnEngage()
	if self.db.profile.debuff then
		self:IntervalBar(L["debuff_bar"], timer.firstDebuff[1], timer.firstDebuff[2], icon.debuff)
	end
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	BigWigs:CheckForBossDeath(msg, self)
end

function module:Event(msg)
	for _, spell in ipairs(debuffs) do
		if BigWigs:Reads(msg, string.format(L["trigger_afflicted"], spell))
			or BigWigs:Reads(msg, string.format(L["trigger_immune"], spell))
			or BigWigs:Reads(msg, string.format(L["trigger_resisted"], spell)) then
			self:Sync(syncName.debuff)
			return
		end
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.debuff and self.db.profile.debuff then
		-- re-sync to the real cast
		self:IntervalBar(L["debuff_bar"], timer.debuff[1], timer.debuff[2], icon.debuff)
	end
end
