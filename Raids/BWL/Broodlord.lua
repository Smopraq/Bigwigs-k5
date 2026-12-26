
local module, L = BigWigs:ModuleDeclaration("Broodlord Lashlayer", "Blackwing Lair")

module.revision = 20041
module.enabletrigger = module.translatedName
module.toggleoptions = {"sounds", "ms", "bw", "knock", "knockwarn", "whelp", "cleave", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Broodlord",

	ms_cmd = "ms",
	ms_name = "Mortal Strike",
	ms_desc = "Warn when someone gets Mortal Strike and starts a clickable bar for easy selection.",

	knock_cmd = "knock",
	knock_name = "Knock Away",
	knock_desc = "Shows a bar with the possible Knock Away cooldown.",

	knockwarn_cmd = "knockwarn",
	knockwarn_name = "Knock Away threat warning",
	knockwarn_desc = "Short warning at each Knock Away: it drops the main tank's threat by 25%, so DPS should hold back for a moment.",
	knockwarn_msg = "Knock Away! Tank threat -25%, watch your DPS",

	whelp_cmd = "whelp",
	whelp_name = "Whelp warning",
	whelp_desc = "Announces when Corrupted Whelps are in combat during the fight, so they get killed.",
	whelp_msg = "Kill welps",
	whelp_find = "^Corrupted .+ Whelp$",

	cleave_cmd = "cleave",
	cleave_name = "Cleave",
	cleave_desc = "Shows a bar with the Cleave cooldown (from real log data, about 7 s).",
	cleave_trigger = "Lashlayer's Cleave",
	cleave_bar = "Cleave CD",

	bw_cmd = "bw",
	bw_name = "Blast Wave",
	bw_desc = "Shows a bar with the earliest and the latest moment of the next Blast Wave (13 to 27 seconds after the last one).",
	
	sounds_cmd = "sounds",
	sounds_name = "Blastwave over sound alert",
	sounds_desc = "Sound effect when blastwave happenned",
	
	engage_trigger = "none of your kind * here",
	
	ms_trigger = "^(.+) (.+) afflicted by Mortal Strike",
	ms_trigger2 = "Lashlayer's Mortal Strike",
	ms_warn_you = "Mortal Strike on you!",
	ms_warn_other = "Mortal Strike on %s!",
	ms_bar = "Mortal Strike: %s",
	msnext_bar = "Mortal Strike CD",
	
	bw_trigger = "^(.+) (.+) afflicted by Blast Wave",
	bw_cast_trigger = "^Broodlord Lashlayer casts Blast Wave",
	bw_warn = "Blast Wave soon!",
	bw_bar = "Blast Wave CD",

	knock_bar = "Knock Away (tank)",
	knock_cast_trigger = "^Broodlord Lashlayer casts Knock Away",
	knock_trigger = "Lashlayer's Knock Away",

	are = "are",
} end )

local timer = {
	-- {earliest, latest}: 4 Kronos V fights of December 2026
	firstBlastWave = {17, 27},
	blastWave = {13, 27},
	mortalStrike = 5,
	firstMortal = 8,
	earliestMortalStrike = 7,
	latestMortalStrike = 18,
	firstKnockAway = {14, 22},
	knockAway = {10, 30},
	firstCleave = 8,
	knockWarnTime = 4,
	whelpThrottle = 10,
	whelpScan = 1,
	cleave = 7,
}

local icon = {
	blastWave = "Spell_Holy_Excorcism_02",
	mortalStrike = "Ability_Warrior_SavageBlow",
	knockAway = "INV_Gauntlets_05",
	cleave = "Ability_Warrior_Cleave"
}

local syncName = {}
local _, playerClass = UnitClass("player")
local lastBlastWave = 0
local lastMS = 0
local MS = ""
local lastKnock = 0
local lastCleave = 0
local lastWhelp = 0

module:RegisterYellEngage(L["engage_trigger"])

function module:OnEnable()
	self:RegisterEvent("UNIT_HEALTH")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
	self:RegisterEvent("PLAYER_TARGET_CHANGED")
	self.nextCastBars = {[L["bw_bar"]] = true, [L["knock_bar"]] = true, [L["msnext_bar"]] = true, [L["cleave_bar"]] = true}
end

function module:OnSetup()
	self.started = nil
	lastBlastWave = 0
	lastMS = 0
	lastKnock = 0
	lastCleave = 0
	lastWhelp = 0
	MS = ""
end

function module:OnEngage()
	if self.db.profile.whelp then
		self:ScheduleRepeatingEvent("brood_whelpscan", self.WhelpScan, timer.whelpScan, self)
	end
	if self.db.profile.bw then
		self:IntervalBar(L["bw_bar"], timer.firstBlastWave[1], timer.firstBlastWave[2], icon.blastWave, true, "Red")
	end
	if self.db.profile.ms then
		self:Bar("First Mortal Strike", timer.firstMortal, icon.mortalStrike, true, "Black")
	end
	if self.db.profile.knock then
		self:IntervalBar(L["knock_bar"], timer.firstKnockAway[1], timer.firstKnockAway[2], icon.knockAway)
	end
	if self.db.profile.cleave then
		self:Bar(L["cleave_bar"], timer.firstCleave, icon.cleave, true, "Orange")
	end
end

function module:OnDisengage()
	self:CancelScheduledEvent("brood_whelpscan")
end

local function whelpInCombat(self, unit)
	if not UnitExists(unit) or UnitIsDead(unit) or not UnitAffectingCombat(unit) then return end
	local name = UnitName(unit)
	return name and string.find(name, L["whelp_find"])
end

function module:WhelpScan()
	if not self.db.profile.whelp or GetTime() - lastWhelp < timer.whelpThrottle then return end
	local found = whelpInCombat(self, "target")
	if not found then
		for i = 1, BigWigsK5Compat:GetRaidCount() do
			if whelpInCombat(self, "raid" .. i .. "target") then found = true break end
		end
	end
	if found then
		lastWhelp = GetTime()
		self:Message(L["whelp_msg"], "Urgent", true, "Alarm")
	end
end

function module:UNIT_HEALTH(msg)
	if UnitName(msg) == self.translatedName then
		if UnitHealthMax(msg) == 100 then
			if  UnitHealth(msg) < 5 then
				self:UnregisterEvent("UNIT_HEALTH")
				self:Message("Don't loot, get away from the door.")
				self:Sound("dontlootgetaway")
			end
		end
	end
end

function module:Event(msg)
	local _, _, name, detect = BigWigs:Reads(msg, L["ms_trigger"])
	if name and detect and self.db.profile.ms then
		MS = name
		lastMS = GetTime()
		self:IntervalBar(L["msnext_bar"], timer.earliestMortalStrike, timer.latestMortalStrike, icon.mortalStrike)
		if detect == L["are"] then
			self:Message(L["ms_warn_you"], "Core", true, "Beware")
			self:Bar(string.format(L["ms_bar"], UnitName("player")), timer.mortalStrike, icon.mortalStrike, true, "Black")
			self:WarningSign(icon.mortalStrike, timer.mortalStrike)
		else
			self:Message(string.format(L["ms_warn_other"], name), "Core", true, "Alarm")
			self:Bar(string.format(L["ms_bar"], name), timer.mortalStrike, icon.mortalStrike, true, "Black")
		end
	elseif (BigWigs:Reads(msg, L["bw_cast_trigger"]) or BigWigs:Reads(msg, L["bw_trigger"])) and self.db.profile.bw then
		if GetTime() - lastBlastWave > 5 then
			self:IntervalBar(L["bw_bar"], timer.blastWave[1], timer.blastWave[2], icon.blastWave, true, "Red")
			if playerClass == "WARRIOR" or playerClass == "ROGUE" then
				if self.db.profile.sounds then
					self:Sound("gogogo")
				end
			end
		end
		lastBlastWave = GetTime()
	end
	if BigWigs:Reads(msg, L["cleave_trigger"]) and self.db.profile.cleave then
		if GetTime() - lastCleave > 3 then
			self:Bar(L["cleave_bar"], timer.cleave, icon.cleave, true, "Orange")
		end
		lastCleave = GetTime()
	end
	if (BigWigs:Reads(msg, L["knock_cast_trigger"]) or BigWigs:Reads(msg, L["knock_trigger"])) and self.db.profile.knock then
		if GetTime() - lastKnock > 5 then
			self:IntervalBar(L["knock_bar"], timer.knockAway[1], timer.knockAway[2], icon.knockAway, true, "White")
			if self.db.profile.knockwarn then
				self:Message(L["knockwarn_msg"], "Attention", true, "Alarm")
				self:Bar(L["knockwarn_msg"], timer.knockWarnTime, icon.knockAway, true, "Red")
			end
		end
		lastKnock = GetTime()
	elseif BigWigs:Reads(msg, L["ms_trigger2"]) and self.db.profile.ms then
		self:IntervalBar(L["msnext_bar"], timer.earliestMortalStrike, timer.latestMortalStrike, icon.mortalStrike)
	end
end

function module:PLAYER_TARGET_CHANGED()
	if (lastMS + 5) > GetTime() and UnitName("target") == MS then
		if self.db.profile.ms then
			self:WarningSign(icon.mortalStrike, (lastMS + 5) - GetTime())
		end
	else
		self:RemoveWarningSign(icon.mortalStrike)
	end
end
