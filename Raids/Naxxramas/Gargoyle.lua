-- Stoneskin Gargoyle: emote when it casts Stoneskin; bar for the 6s cast.
local module, L = BigWigs:ModuleDeclaration("Stoneskin Gargoyle", "Naxxramas")

module.revision = 20052
module.enabletrigger = module.translatedName
module.toggleoptions = {"stoneskin"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = "Gargoyle",

	stoneskin_cmd = "stoneskin",
	stoneskin_name = "Stoneskin Alert",
	stoneskin_desc = "Warn for Stoneskin",

	stoneskin_trigger = "emits a strange noise",
	stoneskin_msg = "Casting Stoneskin!",
	stoneskin_bar = "Stoneskin",
} end )

local timer = {
	stoneskin = 6,
}

local icon = {
	stoneskin = "Spell_Nature_EnchantArmor",
}

local syncName = {
	stoneskin = "GargoyleStoneskin"..module.revision,
}

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE", "Event")

	self:ThrottleSync(3, syncName.stoneskin)
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
end

function module:OnEngage()
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	BigWigs:CheckForBossDeath(msg, self)
end

function module:Event(msg)
	if string.find(msg, L["stoneskin_trigger"]) then
		self:Sync(syncName.stoneskin)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.stoneskin and self.db.profile.stoneskin then
		self:Message(L["stoneskin_msg"], "Important", nil, "Beware")
		self:Bar(L["stoneskin_bar"], timer.stoneskin, icon.stoneskin)
	end
end
