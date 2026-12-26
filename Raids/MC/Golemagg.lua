
local module, L = BigWigs:ModuleDeclaration("Golemagg the Incinerator", "Molten Core")

module.revision = 20060
module.enabletrigger = module.translatedName
module.toggleoptions = {"bigicon", "sounds", "magma", "earthquake", "enraged", "pyroblast", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Golemagg",

	enraged_cmd = "enraged",
	enraged_name = "Announce boss Enrage",
	enraged_desc = "Lets you know when boss hits harder",

	earthquake_cmd = "earthquake",
	earthquake_name = "Earthquake announce",
	earthquake_desc = "Announces when it's time for melees to back off",

	magma_cmd = "magma",
	magma_name = "Announce over 10 stacks",
	magma_desc = "Lets you know when you have too many stacks",
	
	bigicon_cmd = "bigicon",
	bigicon_name = "Too many stacks big icon alert",
	bigicon_desc = "Shows a big icon when you have too many stacks",
	
	sounds_cmd = "sounds",
	sounds_name = "Too many stacks sound alert",
	sounds_desc = "Sound effect when you have too many stacks",
		
	magma_trigger = "You are afflicted by Magma Splash %(10%)",
	magmaend_trigger = "Magma Splash fades from you",

	corerager_name = "Core Rager",
	earthquakesoonwarn = "Melee OUT!",
	golemaggenrage = "Golemagg the Incinerator gains Enrage",
	enragewarn = "Boss is enraged!",

	pyroblast_cmd = "pyroblast",
	pyroblast_name = "Pyroblast bar",
	pyroblast_desc = "Shows a bar for Golemagg's next Pyroblast on a random player (every 5.5 to 7 s)",
	pyroblast_trigger = "^Golemagg the Incinerator's Pyroblast",
	pyroblast_bar = "Next Pyroblast",
} end)

local timer = {
	magma = 600,
	-- Kronos V combat logs, 29 pulls: first Pyroblast about 6 s after the pull, then a cast every 5.5-7 s.
	-- The bar restarts on the hit (up to 1.2 s flight), which puts 9 of 10 next hits 5-7 s later.
	pyroblastMin = 5,
	pyroblastMax = 7,
	pyroblastSync = 1.5, -- players send the sync spread over this time; the first two stop the rest (Plugins/Comm.lua)
	pyroblastGap = 3,
}

local icon = {
	magma = "spell_fire_immolation",
	pyroblast = "Spell_Fire_Fireball02",
}

local syncName = {
	earthquake = "GolemaggEarthquake",
	enrage = "GolemaggEnrage",
	pyroblast = "GolemaggPyroblast",
}

local earthquakeon = nil
local pyroblastSeen = nil -- GetTime() of the last Pyroblast in this player's own combat log
module.wipemobs = { L["corerager_name"] }
module.markmobs = { L["corerager_name"] }

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_BUFFS", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Event")
	self:RegisterEvent("UNIT_HEALTH")
	-- Pyroblast hit/resist lines ("Golemagg the Incinerator's Pyroblast hits X ..."), split by target on 1.12.
	-- Its DoT ticks ("... suffer ... from Golemagg the Incinerator's Pyroblast") come as periodic events and don't match.
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "PyroblastEvent")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "PyroblastEvent")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "PyroblastEvent")

	self:ThrottleSync(10, syncName.earthquake)
	self:ThrottleSync(10, syncName.enrage)
	self:ThrottleSync(timer.pyroblastGap, syncName.pyroblast)
	self:CastSync(4, syncName.pyroblast, true) -- 22 Kronos V fights: the hits are 4.3 s apart or more
	self.nextCastBars = {[L["pyroblast_bar"]] = true}
end

function module:OnSetup()
	self.started = nil
	earthquakeon = nil
	pyroblastSeen = nil
end

function module:OnEngage()
	if UnitName("target") == "Golemagg" and BigWigsK5Compat:IsRaidLeaderOrOfficer() then
		BigWigs:KTM_SetTarget("Golemagg")
	end
	eat = 0
	self:PyroblastBar(0)
end

function module:OnDisengage()
end


function module:UNIT_HEALTH(arg1)
	if UnitName(arg1) == module.translatedName then
		local health = UnitHealth(arg1)
		local maxHealth = UnitHealthMax(arg1)
		if math.ceil(100*health/maxHealth) > 13 and math.ceil(100*health/maxHealth) <= 18 and not earthquakeon then
			self:Sync(syncName.earthquake)
			earthquakeon = true
		elseif math.ceil(100*health/maxHealth) > 23 and earthquakeon then
			earthquakeon = nil
		end
		if math.ceil(100*health/maxHealth) <= 2 then
			if eat == 0 then
				self:Sound("eat")
				self:Message("Eat Eat Eat Eat")
				eat = 1
			end
		end
	end
end

function module:Event(msg)
	if BigWigs:Reads(msg, L["magma_trigger"]) and self.db.profile.magma then
		self:Magma()
	end
	if BigWigs:Reads(msg, L["magmaend_trigger"]) then
		self:RemoveWarningSign(icon.magma)
	end
	if BigWigs:Reads(msg, L["golemaggenrage"]) then
		self:Sync(syncName.enrage)
	end
end

function module:PyroblastEvent(msg)
	if not BigWigs:Reads(msg, L["pyroblast_trigger"]) then return end
	local now = GetTime()
	if pyroblastSeen and now - pyroblastSeen < timer.pyroblastGap then return end
	pyroblastSeen = now
	self:PyroblastBar(0)
	-- The sync is only for raid members too far away to see the line. The clock differs on every computer, so its
	-- remainder spreads the senders; the sync carries the delay, so the receiver's bar still starts at the hit.
	local delay = now / timer.pyroblastSync
	delay = (delay - math.floor(delay)) * timer.pyroblastSync
	self:DelayedSync(delay, syncName.pyroblast .. " " .. string.format("%.1f", delay))
end

function module:PyroblastBar(late)
	if self.db.profile.pyroblast then
		self:BarCast(L["pyroblast_bar"], GetTime() - late)
		self:IntervalBar(L["pyroblast_bar"], timer.pyroblastMin - late, timer.pyroblastMax - late, icon.pyroblast)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.earthquake and self.db.profile.earthquake then
		self:Earthquake()
	elseif sync == syncName.enrage and self.db.profile.enraged then
		self:Enraged()
	elseif sync == syncName.pyroblast then
		if not pyroblastSeen or GetTime() - pyroblastSeen >= timer.pyroblastGap then
			self:PyroblastBar(tonumber(rest) or 0)
		end
	end
end

function module:Earthquake()
	self:Message(L["earthquakesoonwarn"], "Attention")
	if self.db.profile.sounds then
		self:Sound("meleeout")
	end
end

function module:Magma()
	if self.db.profile.sounds then
		self:Sound("stacks")
	end
	if self.db.profile.bigicon then
		self:WarningSign(icon.magma, timer.magma)
	end
end

function module:Enraged()
	self:Message(L["enragewarn"], "Attention", false, "Beware")
end
