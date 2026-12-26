
assert(BigWigs, "BigWigs not found!")

local L = AceLibrary("AceLocale-2.2"):new("BigWigsTranq")

L:RegisterTranslations("enUS", function() return {
	-- your own shot
	selfcast_trigger = "^You cast Tranquilizing Shot on",
	selfmiss_trigger = "^Your Tranquilizing Shot * missed/resisted/fail*",
	selffail_trigger = "^You fail to dispel * Frenzy",
	-- the shot of another hunter (seen in the combat log, so that hunter needs no Big Wigs)
	cast_trigger = "^(.+) casts Tranquilizing Shot on",
	miss_trigger = "^(.+)'s Tranquilizing Shot * missed/resisted/fail*",
	fail_trigger = "^(.+) fails to dispel * Frenzy",

	["Tranq - %s"] = true,
	["%s's Tranq failed!"] = true,
	["Tranq"] = true,
	["Options for the tranq module."] = true,
	["Show bars for Tranquilizing Shot."] = true,
	["Bars"] = true,
} end)

BigWigsTranq = BigWigs:NewModule(L["Tranq"])
BigWigsTranq.revision = 20046
BigWigsTranq.zoneBars = true
BigWigsTranq.defaultDB = {
	bars = true,
}
BigWigsTranq.external = true
BigWigsTranq.consoleCmd = L["Tranq"]
BigWigsTranq.consoleOptions = {
	type = "group",
	name = L["Tranq"],
	desc = L["Options for the tranq module."],
	args = {
		[L["Bars"]] = {
			type = "toggle",
			name = L["Bars"],
			desc = L["Show bars for Tranquilizing Shot."],
			get = function() return BigWigsTranq.db.profile.bars end,
			set = function(v)
				BigWigsTranq.db.profile.bars = v
			end,
		},
	}
}

function BigWigsTranq:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_SELF_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PARTY_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_BUFF", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE", "Event")

	self:RegisterEvent("BigWigs_RecvSync")
	-- once per hunter: the same shot comes from the combat log and from that hunter's sync
	self:RegisterEvent("BigWigs_TranqFired", 5)
	self:RegisterEvent("BigWigs_TranqFail", 5)
end

function BigWigsTranq:Event(msg)
	if BigWigs:Reads(msg, L["selfcast_trigger"]) then
		self:TriggerEvent("BigWigs_SendSync", "TranqShotFired "..UnitName("player"))
		return
	elseif BigWigs:Reads(msg, L["selfmiss_trigger"]) then
		-- a missed shot is on cooldown too, and 1.12.1 prints no cast line for it
		self:TriggerEvent("BigWigs_SendSync", "TranqShotFired "..UnitName("player"))
		self:TriggerEvent("BigWigs_SendSync", "TranqShotFail "..UnitName("player"))
		return
	elseif BigWigs:Reads(msg, L["selffail_trigger"]) then
		self:TriggerEvent("BigWigs_SendSync", "TranqShotFail "..UnitName("player"))
		return
	end

	local _, _, hunter = BigWigs:Reads(msg, L["cast_trigger"])
	if hunter then
		self:TriggerEvent("BigWigs_TranqFired", hunter)
		return
	end
	_, _, hunter = BigWigs:Reads(msg, L["miss_trigger"])
	if hunter then
		self:TriggerEvent("BigWigs_TranqFired", hunter)
		self:TriggerEvent("BigWigs_TranqFail", hunter)
		return
	end
	_, _, hunter = BigWigs:Reads(msg, L["fail_trigger"])
	if hunter then
		self:TriggerEvent("BigWigs_TranqFail", hunter)
	end
end

function BigWigsTranq:BigWigs_RecvSync(sync, details, sender)
	if sync ~= "TranqShotFired" and sync ~= "TranqShotFail" then return end
	if not BigWigs:InMyZone(sender) then return end
	if sync == "TranqShotFired" then self:TriggerEvent("BigWigs_TranqFired", details)
	elseif sync == "TranqShotFail" then self:TriggerEvent("BigWigs_TranqFail", details) end
end

function BigWigsTranq:BigWigs_TranqFired(unitname)
	if self.db.profile.bars then
		self:TriggerEvent("BigWigs_StartBar", self, string.format(L["Tranq - %s"], unitname), 20, "Interface\\Icons\\Spell_Nature_Drowsy", true, "orange")
	end
end

function BigWigsTranq:BigWigs_TranqFail(unitname)
	if self.db.profile.bars then
		self:SetCandyBarColor(string.format(L["Tranq - %s"], unitname), "orange")
		self:TriggerEvent("BigWigs_Message", format(L["%s's Tranq failed!"], unitname), "Important", nil, "Alarm")
	end
end
