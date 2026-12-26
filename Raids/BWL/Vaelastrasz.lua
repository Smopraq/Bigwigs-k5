
local module, L = BigWigs:ModuleDeclaration("Vaelastrasz the Corrupt", "Blackwing Lair")

module.revision = 20041
module.enabletrigger = module.translatedName
module.toggleoptions = {"tankwarnings", "start", "flamebreath", "adrenaline", "whisper", "saychat", "tankburn", "cleave", "tailsweep", "firenova", "icon", "bosskill"}

L:RegisterTranslations("enUS", function() return {
	cmd = "Vaelastrasz",

	start_cmd = "start",
	start_name = "Start",
	start_desc = "Starts a bar for estimating the beginning of the fight.",

	flamebreath_cmd = "flamebreath",
	flamebreath_name = "Flame Breath",
	flamebreath_desc = "Warns when boss is casting Flame Breath.",

	adrenaline_cmd = "adrenaline",
	adrenaline_name = "Burning Adrenaline",
	adrenaline_desc = "Announces who received Burning Adrenaline and starts a clickable bar for easier selection.",

	whisper_cmd = "whisper",
	whisper_name = "Whisper the bomb",
	whisper_desc = "Whispers the players that got Burning Adrenaline, telling them to move away.",

	saychat_cmd = "saychat",
	saychat_name = "Say when you are the bomb",
	saychat_desc = "When you get Burning Adrenaline, announces it yourself in /say so people nearby move away.",
	adrenaline_say = "I'm the bomb (Burning Adrenaline)! Move away from me!",

	tankburn_cmd = "tankburn",
	tankburn_name = "Tank Burn",
	tankburn_desc = "Shows a bar for the Burning Adrenaline that will be applied on boss' target.",

	cleave_cmd = "cleave",
	cleave_name = "Cleave",
	cleave_desc = "Shows a bar with the Cleave cooldown (log data).",
	tailsweep_cmd = "tailsweep",
	tailsweep_name = "Tail Sweep",
	tailsweep_desc = "Shows a bar with the Tail Sweep cooldown (log data).",
	firenova_cmd = "firenova",
	firenova_name = "Fire Nova",
	firenova_desc = "Shows a bar with the Fire Nova cooldown (log data, about 4 s).",
	cleave_trigger = "Vaelastrasz the Corrupt's Cleave",
	cleave_cast_trigger = "^Vaelastrasz the Corrupt casts Cleave",
	tailsweep_cast_trigger = "^Vaelastrasz the Corrupt casts Tail Sweep",
	tailsweep_trigger = "Vaelastrasz the Corrupt's Tail Sweep",
	firenova_trigger = "Vaelastrasz the Corrupt's Fire Nova",
	cleave_bar = "Cleave CD",
	tailsweep_bar = "Tail Sweep CD",
	firenova_bar = "Fire Nova CD",

	icon_cmd = "icon",
	icon_name = "Raid icon on Burning Adrenaline",
	icon_desc = "Marks the player with Burning Adrenaline for easier spotting.\n\n(Requires assistant or higher)",
	
	tankwarnings_cmd = "tankwarnings",
	tankwarnings_name = "Tank big icon alert",
	tankwarnings_desc = "Warns the tank getting Burning Adrenaline to pop Last Stand and Shield Wall.",
	
	adrenaline_trigger = "^(.+) (.+) afflicted by Burning Adrenaline\.",
	adrenaline_message = "%s has Burning Adrenaline!",
	adrenaline_message_you = "You have Burning Adrenaline! Go away!",
	adrenaline_bar = "Burning Adrenaline: %s",
	
	yell1 = "too late * friends",
	yell2 = "beg you * mortals",
	yell3 = "flame * death * destruction",
	start_trigger = "afflicted by Essence of the Red",
	start_bar = "Start",
	flamebreath_trigger = "Vaelastrasz the Corrupt begins to cast Flame Breath\.",

	tankburnsoon = "Burning Adrenaline on tank in 5 seconds!",
	tankburn_bar = "Tank Burn",

	breath_message = "Casting Flame Breath!",
	breath_bar = "Flame Breath",

	deathyou_trigger = "You die\.",
	deathother_trigger = "(.+) dies\.",

	are = "are",
} end)

local timer = {
	adrenaline = 20,
	flamebreath = 2,
	tankburn = 45,
	start1 = 36,
	start2 = 27,
	start3 = 15,
	-- {earliest, latest}: 7 Kronos V fights of December 2026 (one gap of 24.3 s left out)
	firstCleave = {7, 13.5},
	cleave = {7, 18},
	firstTailSweep = 20,
	tailSweep = 21,
	firstFireNova = 5,
	fireNova = 4,
}

local icon = {
	adrenaline = "INV_Gauntlets_03",
	flamebreath = "Spell_Fire_Fire",
	tankburn = "INV_Gauntlets_03",
	start = "Spell_Holy_PrayerOfHealing",
	laststand = "spell_holy_ashestoashes",
	shieldwall = "ability_warrior_shieldwall",
	cleave = "Ability_Warrior_Cleave",
	tailsweep = "Ability_Rogue_Sprint",
	firenova = "Spell_Fire_SelfDestruct",
}

local syncName = {
	adrenaline = "VaelAdrenaline",
	flamebreath = "VaelBreath",
	tankburn = "VaelTankBurn",
	whisper = "VaelWhisper",
}

local _, playerClass = UnitClass("player")
local lastCleave, lastTail, lastNova = 0, 0, 0
local whispered = {} -- player name -> time a raid member took the whisper for that bomb
local bombSeen = {} -- player name -> time of the bomb line in this client's own combat log
local ownAlert -- time of the last warning for the player's own bomb

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Abilities")
	self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE", "Abilities")

	self:ThrottleSync(2, syncName.adrenaline)
	self:ThrottleSync(3, syncName.flamebreath)
	self:ThrottleSync(5, syncName.tankburn)
	self:ThrottleSync(0, syncName.whisper)
	self:CastSync(4.5, syncName.flamebreath) -- 5.0 s and 45.0 s are the shortest gaps
	self:CastSync(44, syncName.tankburn)
	self.nextCastBars = {[L["cleave_bar"]] = true, [L["tailsweep_bar"]] = true, [L["firenova_bar"]] = true, [L["tankburn_bar"]] = true}
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_FRIENDLY_DEATH")
	self.barstarted = false
	self.started = false
end

function module:OnEngage()
	lastCleave, lastTail, lastNova = 0, 0, 0
	self:Tankburn()
	if self.db.profile.cleave then self:IntervalBar(L["cleave_bar"], timer.firstCleave[1], timer.firstCleave[2], icon.cleave, true, "Orange") end
	if self.db.profile.tailsweep then self:Bar(L["tailsweep_bar"], timer.firstTailSweep, icon.tailsweep, true, "Yellow") end
	if self.db.profile.firenova then self:Bar(L["firenova_bar"], timer.firstFireNova, icon.firenova, true, "Red") end
end

function module:OnDisengage()
end

function module:CheckForEngage()
	local function IsHostile()
		if UnitExists("target") and UnitName("target") == self:ToString() and UnitIsEnemy("player", "target") then
			return true
		end
		local num = BigWigsK5Compat:GetRaidCount()
		for i = 1, num do
			local raidUnit = string.format("raid%starget", i)
			if UnitExists(raidUnit) and UnitName(raidUnit) == self:ToString() and UnitIsEnemy("raid" .. i, raidUnit) then
				return true
			end
		end
		return false
	end
	if IsHostile() then
		BigWigs:CheckForEngage(self)
	end
end

function module:CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE(msg)
	if BigWigs:Reads(msg, L["flamebreath_trigger"]) then
		self:Sync(syncName.flamebreath)
	end
	self:Abilities(msg)
end

function module:Abilities(msg)
	local now = GetTime()
	if self.db.profile.cleave and (BigWigs:Reads(msg, L["cleave_cast_trigger"]) or BigWigs:Reads(msg, L["cleave_trigger"])) then
		if now - lastCleave > 3 then self:IntervalBar(L["cleave_bar"], timer.cleave[1], timer.cleave[2], icon.cleave, true, "Orange") end
		lastCleave = now
	elseif self.db.profile.tailsweep and (BigWigs:Reads(msg, L["tailsweep_cast_trigger"]) or BigWigs:Reads(msg, L["tailsweep_trigger"])) then
		if now - lastTail > 3 then self:Bar(L["tailsweep_bar"], timer.tailSweep, icon.tailsweep, true, "Yellow") end
		lastTail = now
	elseif self.db.profile.firenova and BigWigs:Reads(msg, L["firenova_trigger"]) then
		if now - lastNova > 2 then self:Bar(L["firenova_bar"], timer.fireNova, icon.firenova, true, "Red") end
		lastNova = now
	end
end

function module:CHAT_MSG_COMBAT_FRIENDLY_DEATH(msg)
	if self.engaged then
		BigWigs:CheckForWipe(self)
	end
	local _, _, deathother = BigWigs:Reads(msg, L["deathother_trigger"])
	if BigWigs:Reads(msg, L["deathyou_trigger"]) then
		ownAlert = nil
		if self.db.profile.adrenaline then
			self:RemoveBar(string.format(L["adrenaline_bar"], UnitName("player")))
		end
	elseif deathother then
		if self.db.profile.adrenaline then
			self:RemoveBar(string.format(L["adrenaline_bar"], deathother))
		end
	end
end

function module:CHAT_MSG_MONSTER_YELL(msg)
	if BigWigs:Reads(msg, L["yell1"]) and self.db.profile.start then
		self:Bar(L["start_bar"], timer.start1, icon.start, true, "Cyan")
		self.barstarted = true
	elseif BigWigs:Reads(msg, L["yell2"]) and self.db.profile.start and not self.barstarted then
		self:Bar(L["start_bar"], timer.start2, icon.start, true, "Cyan")
		self.barstarted = true
	elseif BigWigs:Reads(msg, L["yell3"]) and self.db.profile.start and not self.barstarted then
		self:Bar(L["start_bar"], timer.start3, icon.start, true, "Cyan")
	end
end

function module:Event(msg)
	local _, _, name, detect = BigWigs:Reads(msg, L["adrenaline_trigger"])
	if name and detect then
		if detect == L["are"] then
			name = UnitName("player")
		end
		bombSeen[name] = GetTime()
		self:Sync(syncName.adrenaline .. " "..name)
		if detect == L["are"] then
			self:OwnBomb(1)
		elseif self.db.profile.whisper and name ~= UnitName("player") then
			self:ClaimWhisper(name)
		end
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.flamebreath then
		self:Flamebreath()
	elseif sync == syncName.adrenaline and rest and rest ~= "" then
		self:Adrenaline(rest)
	elseif sync == syncName.tankburn then
		self:Tankburn()
	elseif sync == syncName.whisper and rest and rest ~= "" then
		self:WhisperClaimed(rest, nick)
	end
end

-- One whisper per bomb for the whole raid. Every client sees the bomb in its combat log at the same moment, so
-- the client whispering cannot be picked from who saw it first. Each client with the option on claims the whisper
-- with an addon message. The server hands all addon messages to everybody in one order, the sender included, so
-- the first claim that arrives is the same one on every client, and only its sender whispers.
-- The clock differs on every computer: its fraction spreads the claims over 1 s, and a client that already got
-- somebody's claim sends none.
-- A name from a sync is never enough. A client claims and whispers only for a bomb that it saw in its own combat
-- log and that it can still read on that raid member at that moment (HasBomb).
function module:HasBomb(name)
	if not bombSeen[name] or GetTime() - bombSeen[name] >= timer.adrenaline then return false end
	for i = 1, BigWigsK5Compat:GetRaidCount() do
		local unit = "raid" .. i
		if UnitName(unit) == name then
			return not UnitIsDeadOrGhost(unit) and self:HasBombDebuff(unit)
		end
	end
	return false
end

-- 1.12 UnitDebuff returns only the icon file, 1.14.2 returns the spell id (10th). The bomb is spell 23620 or 18173.
function module:HasBombDebuff(unit)
	for i = 1, 40 do
		if BigWigsK5Compat.isVanilla then
			local texture = UnitDebuff(unit, i)
			if not texture then return false end
			if string.find(string.lower(texture), string.lower(icon.adrenaline), 1, true) then return true end
		else
			local debuff, _, _, _, _, _, _, _, _, spellId = UnitDebuff(unit, i)
			if not debuff then return false end
			if spellId == 23620 or spellId == 18173 then return true end
		end
	end
	return false
end

function module:WhisperTaken(name)
	return whispered[name] and GetTime() - whispered[name] < timer.adrenaline
end

function module:ClaimWhisper(name)
	if self:WhisperTaken(name) then return end
	local now = GetTime()
	self:ScheduleEvent("BigWigsVaelWhisper" .. name, self.SendWhisperClaim, now - math.floor(now), self, name)
end

function module:SendWhisperClaim(name)
	if self:WhisperTaken(name) or not self:HasBomb(name) then return end
	-- not self:Sync: that hands the message to this client at once, before the server's order is known
	BigWigsK5Compat:SendAddonMessage("BigWigs", syncName.whisper .. " " .. name, "RAID")
end

function module:WhisperClaimed(name, nick)
	if not nick then return end
	local dash = string.find(nick, "-", 1, true)
	if dash then nick = string.sub(nick, 1, dash - 1) end
	if nick == name or self:WhisperTaken(name) then return end -- the bombed player cannot whisper themselves
	whispered[name] = GetTime()
	if nick == UnitName("player") and self.db.profile.whisper and self:HasBomb(name) then
		self:TriggerEvent("BigWigs_SendTell", name, L["adrenaline_message_you"], true)
	end
end

function module:Tankburn()
	if self.db.profile.tankburn then
		self:Bar(L["tankburn_bar"], timer.tankburn, icon.tankburn, true, "Black")
		self:DelayedMessage(timer.tankburn - 5, L["tankburnsoon"], "Urgent", nil, nil, true)
	end
end

function module:Flamebreath()
	if self.db.profile.flamebreath then
		self:Bar(L["breath_bar"], timer.flamebreath, icon.flamebreath, true, "Red")
		self:Message(L["breath_message"], "Urgent")
	end
end

-- The player's own bomb: only from the "You are afflicted" line in the own combat log, and only while the debuff is
-- on the player. A sync that names the player does nothing here. The debuff is read again for up to 1 s in case the
-- line comes before it.
function module:OwnBomb(try)
	if UnitIsDeadOrGhost("player") or (ownAlert and GetTime() - ownAlert < timer.adrenaline) then return end
	if not self:HasBombDebuff("player") then
		if try < 10 then self:ScheduleEvent("BigWigsVaelOwnBomb", self.OwnBomb, 0.1, self, try + 1) end
		return
	end
	ownAlert = GetTime()
	if self.db.profile.saychat then
		SendChatMessage(L["adrenaline_say"], "SAY")
	end
	if self.db.profile.adrenaline then
		if playerClass == "WARRIOR" and self.db.profile.tankwarnings then
			self:WarningSign(icon.laststand, 3)
			self:Sound("laststand")
			self:DelayedWarningSign(timer.adrenaline - 11, icon.shieldwall, 3)
			self:DelayedSound(timer.adrenaline - 11, "shieldwall")
		else
			self:Message(L["adrenaline_message_you"], "Attention", true, "RunAway")
			self:WarningSign(icon.adrenaline, timer.adrenaline)
		end
	end
	self:ShowBomb(UnitName("player"))
end

function module:Adrenaline(name)
	if name and name ~= UnitName("player") then
		if self.db.profile.adrenaline then
			self:Message(string.format(L["adrenaline_message"], name), "Urgent")
		end
		self:ShowBomb(name)
	end
end

function module:ShowBomb(name)
	if self.db.profile.adrenaline then
		self:Bar(string.format(L["adrenaline_bar"], name), timer.adrenaline, icon.adrenaline, true, "White")
		self:SetCandyBarOnClick("BigWigsBar "..string.format(L["adrenaline_bar"], name), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, name)
	end
	if self.db.profile.icon then
		self:TriggerEvent("BigWigs_SetRaidIcon", name)
	end
	for i = 1, BigWigsK5Compat:GetRaidCount() do
		if UnitExists("raid" .. i .. "target") and UnitName("raid" .. i .. "target") == self.translatedName and UnitExists("raid" .. i .. "targettarget") and UnitName("raid" .. i .. "targettarget") == name then
			self:Sync(syncName.tankburn)
			break
		end
	end
end
