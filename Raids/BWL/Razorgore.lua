
local module, L = BigWigs:ModuleDeclaration("Razorgore the Untamed", "Blackwing Lair")
local controller = AceLibrary("Babble-Boss-2.2")["Grethok the Controller"]

module.revision = 20041
module.enabletrigger = {module.translatedName, controller}
-- the two groups at the start, and the waves of phase 1 (names as in the combat log)
module.markmobs = {controller, "Blackwing Guardsman", "Blackwing Mage", "Blackwing Legionnaire", "Death Talon Dragonspawn"}
module.toggleoptions = {"phase", "mobs", "eggs", "polymorph", "mc", "icon", "orb", "fireballvolley", "conflagration", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Razorgore",

	mc_cmd = "mindcontrol",
	mc_name = "Mind Control",
	mc_desc = "Announces who gets mind controlled and starts a clickable bar for easy selection.",

	eggs_cmd = "eggs",
	eggs_name = "Eggs",
	eggs_desc = "Does a counter for Black Dragon Eggs destroyed.",

	phase_cmd = "phase",
	phase_name = "Phase",
	phase_desc = "Warn for Phase Change.",

	mobs_cmd = "mobs",
	mobs_name = "First wave",
	mobs_desc = "Shows you when the first wave spawns.",

	orb_cmd = "orb",
	orb_name = "Orb Control",
	orb_desc = "Shows you who is controlling the boss and starts a clickable bar for easy selection.",

	fireballvolley_cmd = "fireballvolley",
	fireballvolley_name = "Fireball Volley",
	fireballvolley_desc = "Announces when the boss is casting Fireball Volley.",

	conflagration_cmd = "conflagration",
	conflagration_name = "Conflagration",
	conflagration_desc = "Starts a bar with the duration of the Conflagration.",

	polymorph_cmd = "polymorph",
	polymorph_name = "Greater Polymorph",
	polymorph_desc = "Tells you who got polymorphed by Grethok the Controller and starts a clickable bar for easy selection.",

	icon_cmd = "icon",
	icon_name = "Raid Icon on Mind Control",
	icon_desc = "Place a raid icon on the mind controlled player for the duration of the debuff.\n\n(Requires assistant or higher)",
	
	start_trigger = "intruders * breached",
	start_message = "Phase 1",
	
	mobs_soon = "First Wave in 5sec!",
	mobs_bar = "First Wave",
	
	orbcontrolyou_trigger = "You are afflicted by Mind Exhaustion\.",
	orbcontrolother_trigger = "(.+) is afflicted by Mind Exhaustion\.",
	orb_bar = "Orb control: %s",
	
	mindcontrolyou_trigger = "You are afflicted by Dominate Mind\.",
	mindcontrolyouend_trigger = "Dominate Mind fades from you\.",
	mindcontrolother_trigger = "(.+) is afflicted by Dominate Mind\.",
	mindcontrolotherend_trigger = "Dominate Mind fades from (.+)\.",
	mindcontrol_message_you = "You are mindcontrolled!",
	mindcontrol_message = "%s is mindcontrolled!",
	mindcontrol_bar = "MC: %s",

	polymorphyou_trigger = "You are afflicted by Greater Polymorph\.",
	polymorphyouend_trigger = "Greater Polymorph fades from you\.",
	polymorphother_trigger = "(.+) is afflicted by Greater Polymorph\.",
	polymorphotherend_trigger = "Greater Polymorph fades from (.+)\.",
	polymorph_message_you = "You are polymorphed!",
	polymorph_message = "%s is polymorphed! Dispel!",
	polymorph_bar = "Polymorph: %s",
	
	deathyou_trigger = "You die\.",
	deathother_trigger = "(.+) dies\.",
	
	egg_trigger = "Razorgore the Untamed begins to cast Destroy Egg\.",
	
	egg_message = "%d/30 eggs destroyed!",
	egg_bar = "Destroy Egg",
	
	phase2_trigger = "free * device * torment",
	phase2_message = "Phase 2",
	
	volley_trigger = "Razorgore the Untamed begins to cast Fireball Volley\.",
	volley_message = "Hide!",
	volley_bar = "Fireball Volley",
	volley_Nextbar = "Next Fireball Volley",

	conflagration_trigger = "afflicted by Conflagration",
	conflagration_bar = "Conflagration",
	conflagration_Nextbar = "Next Conflagration",
	conflagration_cast_trigger = "^Razorgore the Untamed casts Conflagration",
	
	warstomp_bar = "War Stomp",
	warstomp_cast_trigger = "^Razorgore the Untamed casts War Stomp",
	warstomp_trigger = "Razorgore the Untamed's War Stomp",
	
	destroyegg_yell1 = "pay for forcing me",
	destroyegg_yell2 = "fools * eggs * precious",
	destroyegg_yell3 = "not another * heads * atrocity",
} end)

local timer = {
	mobspawn = 46,
	mc = 15,
	polymorph = 20,
	conflagrate = 10,
	firstConflagrate = 10,
	firstVolley = 20,
	firstWarStomp = 30,
	volley = 2,
	-- {earliest, latest} from cast to cast in phase 2: 3 Kronos V fights of December 2026
	nextVolley = {20, 29},
	nextConflagrate = {16, 27},
	nextWarStomp = {23, 38},
	sameCast = 5, -- a cast and its hits
	egg = 3,
	orb = 90,
}

local icon = {
	mobspawn = "Spell_Holy_PrayerOfHealing",
	egg = "INV_Misc_MonsterClaw_02",
	orb = "INV_Misc_Gem_Pearl_03",
	volley = "Spell_Fire_FlameBolt",
}

local syncName = {
	egg = "RazorgoreEgg"..module.revision,
	-- one sync name per total, so a lower total (a late joiner's own count) never throttles the right one away
	eggTotal = "RazorgoreEggTotal"..module.revision.."_",
	eggStart = "RazorgoreEggStart"..module.revision,
	orb = "RazorgoreOrbStart_"..module.revision,
	orbOver = "RazorgoreOrbStop_"..module.revision,
	volley = "RazorgoreVolleyCast"..module.revision,
	phase2 = "RazorgorePhaseTwo"..module.revision,
}

local doCheckForWipe = false
-- Egg count survives a module reboot (a false wipe detection when the raid briefly drops combat
-- during phase 1 used to reset the counter to 0 and restart the bar). A real pull (start yell) clears it.
local eggState = { count = 0, t = 0 }
local EGG_KEEP = 300
-- Eggs are counted from what each client sees itself; a sync carries the total and every client keeps the
-- higher number (a late joiner catches up at the next egg). 1.14.2: every egg is a Destroy Egg cast success
-- in the combat log (30 of 30 in both recorded kills), and the 30th egg (phase 2) also casts Warming Flames.
-- 1.12.1 prints neither (Spell.dbc effects 86 and 3 and a creature self-heal have no combat log line), so a
-- 1.12 client counts the eggs Razorgore yells about (the server yells on half of them) plus the syncs.
-- Matched by spell name: the 1.14.2 client hands addons spell id 0 for every combat log event (the log file
-- keeps 19873 and 23040; these names carry no other id in L's logs of 12 to 23 December).
local SPELL_DESTROY_EGG = "Destroy Egg"
local SPELL_WARMING_FLAMES = "Warming Flames"
local SYNC_SPREAD = 2
local useCombatLog = false
module:RegisterYellEngage(L["start_trigger"])

function module:OnEnable()
	useCombatLog = BigWigsK5Compat and not BigWigsK5Compat.isVanilla and BigWigsK5Compat.hasCombatLog and true or false
	if useCombatLog then
		self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", "CombatLog")
	end
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_DAMAGE", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_BUFF", "Events")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE")
	self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE")
	
	self:ThrottleSync(5, syncName.egg)
	for n = 1, 30 do
		self:ThrottleSync(5, syncName.eggTotal .. n)
	end
	self:ThrottleSync(5, syncName.orb .. "(.+)")
	self:ThrottleSync(5, syncName.orbOver .. "(.+)")
	self:ThrottleSync(3, syncName.volley)
	self:ThrottleSync(10, syncName.phase2)
	self:CastSync(19.5, syncName.volley)
	self.nextCastBars = {[L["volley_Nextbar"]] = true, [L["conflagration_Nextbar"]] = true, [L["warstomp_bar"]] = true}
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
	self.started        = nil
	self.phase          = 0
	self.previousorb    = nil
	self.eggs           = 0
	self.calm           = nil
	self.lastStomp      = nil
	self.lastConflag    = nil
	doCheckForWipe = false
end

function module:OnEngage()
	if self.db.profile.phase then
		self:Message(L["start_message"], "Attention")
	end
	if self.db.profile.mobs then
		self:Bar(L["mobs_bar"], timer.mobspawn, icon.mobspawn)
		self:DelayedMessage(timer.mobspawn - 5, L["mobs_soon"], "Important")
	end
	if eggState.count > 0 and GetTime() - eggState.t < EGG_KEEP then
		self.eggs = eggState.count
	end
	self:TriggerEvent("BigWigs_StartCounterBar", self, "Eggs destroyed", 30, "Interface\\Icons\\inv_egg_01")
	self:TriggerEvent("BigWigs_SetCounterBar", self, "Eggs destroyed", (30 - math.max(self.eggs, 0.1)))
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	BigWigs:CheckForBossDeath(msg, self)
	if (BigWigs:ReadsDeath(msg, controller)) then
		doCheckForWipe = false
		self:ScheduleEvent("startRazorgoreWipeCheck", function()
			doCheckForWipe = true
		end, 60)
	end
end

function module:CheckForWipe(event)
	if doCheckForWipe then
		-- phase 1: the raid can drop combat briefly (orb hand-offs, between waves); that is not a wipe.
		-- Only reboot after 60 s of calm, or at once if we are dead.
		if self.phase < 2 and self.engaged then
			if UnitAffectingCombat("player") then
				self.calm = nil
			elseif not self.calm then
				self.calm = GetTime()
			end
			if self.calm and GetTime() - self.calm < 60 and not UnitIsDeadOrGhost("player") then
				return
			end
		end
		BigWigs:CheckForWipe(self)
	end
end

function module:CHAT_MSG_MONSTER_YELL(msg)
	if BigWigs:Reads(msg, L["start_trigger"]) then
		-- fresh pull: forget any carried-over count
		eggState.count = 0
		if self.eggs ~= 0 then
			self.eggs = 0
			self:TriggerEvent("BigWigs_SetCounterBar", self, "Eggs destroyed", (30 - 0.1))
		end
	end
	-- 1.14.2 counts every egg from the combat log, so the yells (half of the eggs) would count twice there.
	if not useCombatLog and (BigWigs:Reads(msg, L["destroyegg_yell1"]) or BigWigs:Reads(msg, L["destroyegg_yell2"]) or BigWigs:Reads(msg, L["destroyegg_yell3"])) then
		self:EggDestroyed(self.eggs + 1, true)
	end
end

function module:CombatLog()
	local _, sub, _, _, srcName, _, _, _, _, _, _, _, spellName = CombatLogGetCurrentEventInfo()
	if sub ~= "SPELL_CAST_SUCCESS" or srcName ~= self.translatedName then return end
	if spellName == SPELL_DESTROY_EGG then
		self:EggDestroyed(self.eggs + 1, true)
	elseif spellName == SPELL_WARMING_FLAMES then
		self:PhaseTwo(true)
	end
end

-- Every client sees the egg at the same moment: the clock fraction spreads the senders over SYNC_SPREAD
-- seconds, and the first sync to arrive stops the others' (Comm throttle), as Golemagg's Pyroblast sync does.
local function SpreadDelay()
	local d = GetTime() / SYNC_SPREAD
	return (d - math.floor(d)) * SYNC_SPREAD
end

-- n = total eggs destroyed; own = seen by this client (then the total is sent to the raid).
function module:EggDestroyed(n, own)
	n = tonumber(n)
	if not n or n <= self.eggs or n > 30 or self.phase == 2 then return end
	self.eggs = n
	eggState.count = n
	eggState.t = GetTime()
	if self.db.profile.eggs then
		self:Message(string.format(L["egg_message"], n), "Positive")
	end
	self:TriggerEvent("BigWigs_SetCounterBar", self, "Eggs destroyed", (30 - n))
	if own then
		self:DelayedSync(SpreadDelay(), syncName.eggTotal .. n)
	end
	if n == 30 then
		self:PhaseTwo(own)
	end
end

function module:PhaseTwo(own)
	if self.phase == 2 then return end
	self:BigWigs_RecvSync(syncName.phase2)
	if own then
		self:DelayedSync(SpreadDelay(), syncName.phase2)
	end
end

--function module:CHAT_MSG_SAY(msg)
--	if msg == "I destroyed an egg" then
--		self:Sync(syncName.egg .. " " .. tostring(self.eggs + 1))
--		self:Message(tostring(self.eggs + 1))
--	end
--end
		
function module:Events(msg)
	local _, _, mcother = BigWigs:Reads(msg, L["mindcontrolother_trigger"])
	local _, _, mcotherend = BigWigs:Reads(msg, L["mindcontrolotherend_trigger"])
	local _, _, polyother = BigWigs:Reads(msg, L["polymorphother_trigger"])
	local _, _, polyotherend = BigWigs:Reads(msg, L["polymorphotherend_trigger"])
	local _, _, orbother = BigWigs:Reads(msg, L["orbcontrolother_trigger"])
	if self.db.profile.icon then
		if mcother then
			self:Icon(mcother)
		elseif BigWigs:Reads(msg, L["mindcontrolyou_trigger"]) then
			self:Icon(UnitName("player"))
		elseif mcotherend or BigWigs:Reads(msg, L["mindcontrolyouend_trigger"]) or deathother or BigWigs:Reads(msg, L["deathyou_trigger"]) then
			self:RemoveIcon()
		end
	end
	if self.db.profile.mc then
		if BigWigs:Reads(msg, L["mindcontrolyou_trigger"]) then
			self:Message(L["mindcontrol_message_you"], "Important")
			self:Bar(string.format(L["mindcontrol_bar"], UnitName("player")), timer.mc, "Spell_Shadow_ShadowWordDominate", true, "black")
			self:SetCandyBarOnClick("BigWigsBar "..string.format(L["mindcontrol_bar"], UnitName("player")), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, UnitName("player"))
		elseif mcother then
			self:Message(string.format(L["mindcontrol_message"], mcother), "Important")
			self:Bar(string.format(L["mindcontrol_bar"], mcother), timer.mc, "Spell_Shadow_ShadowWordDominate", true, "black")
			self:SetCandyBarOnClick("BigWigsBar "..string.format(L["mindcontrol_bar"], mcother), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, mcother)
		elseif BigWigs:Reads(msg, L["mindcontrolyouend_trigger"]) then
			self:RemoveBar(string.format(L["mindcontrol_bar"], UnitName("player")))
		elseif mcotherend then
			self:RemoveBar(string.format(L["mindcontrol_bar"], mcotherend))
		end
	end
	if self.db.profile.polymorph then
		if BigWigs:Reads(msg, L["polymorphyou_trigger"]) then
			self:Message(L["polymorph_message_you"], "Important")
			self:Bar(string.format(L["polymorph_bar"], UnitName("player")), timer.polymorph, "Spell_Nature_Brilliance", true, "cyan")
			self:SetCandyBarOnClick("BigWigsBar "..string.format(L["polymorph_bar"], UnitName("player")), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, UnitName("player"))
		elseif polyother then
			self:Message(string.format(L["polymorph_message"], polyother), "Important")
			self:Bar(string.format(L["polymorph_bar"], polyother), timer.polymorph, "Spell_Nature_Brilliance", true, "cyan")
			self:SetCandyBarOnClick("BigWigsBar "..string.format(L["polymorph_bar"], polyother), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, polyother)
		elseif BigWigs:Reads(msg, L["polymorphyouend_trigger"]) then
			self:RemoveBar(string.format(L["polymorph_bar"], UnitName("player")))
		elseif polyotherend then
			self:RemoveBar(string.format(L["polymorph_bar"], polyotherend))
		end
	end
	if self.db.profile.orb then
		if orbother then
			self:Sync(syncName.orb .. orbother)
		elseif BigWigs:Reads(msg, L["orbcontrolyou_trigger"]) then
			self:Sync(syncName.orb .. UnitName("player"))
		end
	end
	if self.db.profile.conflagration and BigWigs:Reads(msg, L["conflagration_trigger"]) then
		self:Bar(L["conflagration_bar"], timer.conflagrate, "Spell_Fire_Incinerate", true, "red")
		self:ConflagrationCast()
	end
	if BigWigs:Reads(msg, L["egg_trigger"]) then
		self:Sync(syncName.eggStart)
	end
end

function module:CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE(msg)
	if self.db.profile.fireballvolley and BigWigs:Reads(msg, L["volley_trigger"]) then
		self:Bar(L["volley_bar"], timer.volley, icon.volley, true, "blue")
	end
end

function module:CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE(msg)
	if BigWigs:Reads(msg, L["volley_trigger"]) then
		self:Sync(syncName.volley)
	elseif BigWigs:Reads(msg, L["conflagration_cast_trigger"]) then
		self:ConflagrationCast()
	elseif BigWigs:Reads(msg, L["warstomp_cast_trigger"]) or BigWigs:Reads(msg, L["warstomp_trigger"]) then
		self:WarStompCast()
	end
end

-- Phase 2: each real cast starts the bar for the next one. 1.14.2 sees the cast, 1.12.1 its hits.
function module:ConflagrationCast()
	if self.phase ~= 2 or not self.db.profile.conflagration then return end
	local now = GetTime()
	if self.lastConflag and now - self.lastConflag < timer.sameCast then return end
	self.lastConflag = now
	self:IntervalBar(L["conflagration_Nextbar"], timer.nextConflagrate[1], timer.nextConflagrate[2], "Spell_Fire_Incinerate", true, "red")
end

function module:WarStompCast()
	if self.phase ~= 2 then return end
	local now = GetTime()
	if self.lastStomp and now - self.lastStomp < timer.sameCast then return end
	self.lastStomp = now
	self:IntervalBar(L["warstomp_bar"], timer.nextWarStomp[1], timer.nextWarStomp[2], "Ability_BullRush")
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.egg then
		-- older versions: their yell count, kept only when it is higher
		self:EggDestroyed(rest, false)
	elseif string.find(sync, "^" .. syncName.eggTotal .. "%d+$") then
		self:EggDestroyed(string.sub(sync, string.len(syncName.eggTotal) + 1), false)
	elseif sync == syncName.eggStart then
		if self.db.profile.eggs then
			self:Bar(L["egg_bar"], timer.egg, icon.egg, true, "purple")
		end
	elseif string.find(sync, syncName.orb) then
		rest = string.sub(sync, 24)
		self:CancelScheduledEvent("destroyegg_check")
		self:CancelScheduledEvent("orbcontrol_check")
		if self.db.profile.orb then
			if self.previousorb ~= nil then
				self:RemoveBar(string.format(L["orb_bar"], self.previousorb))
			end
			self:Bar(string.format(L["orb_bar"], rest), timer.orb, icon.orb, true, "white")
			self:SetCandyBarOnClick("BigWigsBar "..string.format(L["orb_bar"], rest), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, rest)
		end
		self.orbMiss = 0
		self:ScheduleEvent("orbcontrol_check", self.OrbControlCheck, 1, self)
		self.previousorb = rest
	elseif string.find(sync, syncName.orbOver) then
		self:CancelScheduledEvent("destroyegg_check")
		self:CancelScheduledEvent("orbcontrol_check")
		if self.db.profile.fireballvolley then
			self:RemoveBar(L["volley_bar"])
		end
		if self.db.profile.eggs then
			self:RemoveBar(L["egg_bar"])
		end
	elseif sync == syncName.volley and self.db.profile.fireballvolley then
		self:Bar(L["volley_bar"], timer.volley, icon.volley, true, "red")
		self:Message(L["volley_message"], "Urgent")
		self:WarningSign(icon.volley, 2)
		if self.phase == 2 then
			self:RemoveBar(L["volley_Nextbar"])
			self:DelayedIntervalBar(timer.volley, L["volley_Nextbar"], timer.nextVolley[1] - timer.volley, timer.nextVolley[2] - timer.volley, icon.volley, true, "blue")
		end
	elseif sync == syncName.phase2 and self.phase < 2 then
		self.phase = 2
		eggState.count = 0
		self:CancelScheduledEvent("destroyegg_check")
		self:CancelScheduledEvent("orbcontrol_check")
		if self.previousorb ~= nil and self.db.profile.orb then
			self:RemoveBar(string.format(L["orb_bar"], self.previousorb))
		end
		if self.db.profile.eggs then
			self:RemoveBar(L["egg_bar"])
		end
		if self.db.profile.phase then
			self:Message(L["phase2_message"], "Attention")
		end
		self:TriggerEvent("BigWigs_StopCounterBar", self, "Eggs destroyed")
		self:Bar(L["conflagration_Nextbar"], timer.firstConflagrate, "Spell_Fire_Incinerate", true, "red")
		self:Bar(L["volley_Nextbar"], timer.firstVolley, icon.volley, true, "blue")
		self:Bar(L["warstomp_bar"], timer.firstWarStomp, "Ability_BullRush")
		self:KTM_Reset()
	end
end

function module:OrbControlCheck()
	local bosscontrol = false
	for i = 1, BigWigsK5Compat:GetRaidCount() do
		if UnitName("raidpet"..i) == self.translatedName then
			bosscontrol = true
			break
		end
	end
	if bosscontrol then
		self.orbMiss = 0
		self:ScheduleEvent("orbcontrol_check", self.OrbControlCheck, 1, self)
	else
		-- Grace period: the next player needs a few seconds to re-take the orb.
		-- Ending control at once removed the egg bar and restarted the orb bar.
		self.orbMiss = (self.orbMiss or 0) + 1
		if self.orbMiss < 6 then
			self:ScheduleEvent("orbcontrol_check", self.OrbControlCheck, 1, self)
		elseif GetRealZoneText() == "Blackwing Lair" then
			self:Sync(syncName.orbOver .. self.previousorb)
		end
	end
end

function module:DestroyEggCheck()
	local bosscontrol = false
	for i = 1, BigWigsK5Compat:GetRaidCount() do
		if UnitName("raidpet" .. i) == self.translatedName then
			bosscontrol = true
			break
		end
	end
	if bosscontrol then
	end
end

