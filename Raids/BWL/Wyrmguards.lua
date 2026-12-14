
-- Wyrmguard and Overseer share the same random school vulnerability; one body, set up once per mob.
local function Setup(mobName, cmdName)
local module, L = BigWigs:ModuleDeclaration(mobName, "Blackwing Lair")

module.revision = 20041
module.enabletrigger = module.translatedName
module.toggleoptions = {"vulnerability", "warstomp"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = cmdName,
	
	warstomp_cmd = "warstomp",
	warstomp_name = "War Stomp Alert",
	warstomp_desc = "Warn for War Stomp",
	
	vulnerability_cmd = "vulnerability",
	vulnerability_name = "Vulnerability",
	vulnerability_desc = "Warn for Vulnerability changes.",
	
	hit = "hits",
	crit = "crits",
	vuln_bar = "%s Vulnerability",
	
	warstomp_trigger = mobName.."'s War Stomp",
	warstomp_bar = "War Stomp CD",
	
	vulnerability_direct_test = "^[%w]+[%s's]* ([%w%s:]+) ([%w]+) "..mobName.." for ([%d]+) ([%w]+) damage%.[%s%(]*([%d]*)",
	vulnerability_dots_test = "^"..mobName.." suffers ([%d]+) ([%w]+) damage from [%w]+[%s's]* ([%w%s:]+)%.[%s%(]*([%d]*)",
	vulnerability_message = "Vulnerability: %s!",
	
	fire = "Fire",
	frost = "Frost",
	shadow = "Shadow",
	nature = "Nature",
	arcane = "Arcane",
	
	curseofdoom = "Curse of Doom",
	ignite = "Ignite",
	starfire = "Starfire",
	thunderfury = "Thunderfury",
} end )

local timer = {
	warstomp = {8.5, 12.5},
	vulnerability = 599,
}

local icon = {
	warstomp = "Ability_WarStomp",
	vulnerability = "Spell_Shadow_BlackPlague",
	shadow = "spell_shadow_shadowbolt",
	fire = "Spell_Fire_Fire",
	frost = "Spell_Frost_ChillingBlast",
	nature = "spell_nature_healingtouch",
	arcane = "spell_nature_starfall",
}

local syncName = {
	warstomp = cmdName.."Warstomp"..module.revision
}

local vulnerability = nil
local stompNumber = 1
local deathCount = 0

function module:OnEnable()
	if BigWigsK5Compat and not BigWigsK5Compat.isVanilla and BigWigsK5Compat.hasCombatLog then
		self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", "CombatLog")
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PLAYER_DAMAGE", "Event")
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
	else
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE", "Event")
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_PLAYER_DAMAGE", "Event")
		self:RegisterEvent("CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE", "Event")
		self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE")
		self:RegisterEvent("CHAT_MSG_SPELL_SELF_DAMAGE", "PlayerDamageEvents")
		self:RegisterEvent("CHAT_MSG_SPELL_PET_DAMAGE", "PlayerDamageEvents")
		self:RegisterEvent("CHAT_MSG_SPELL_PARTY_DAMAGE", "PlayerDamageEvents")
		self:RegisterEvent("CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE", "PlayerDamageEvents")
	end
	self:ThrottleSync(0.5, syncName.warstomp)
end

function module:OnSetup()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
	stompNumber = 1
	deathCount = 0
end

function module:OnEngage()
	vulnerability = nil
end

function module:OnDisengage()
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	if msg == string.format(UNITDIESOTHER, module.translatedName) then
		deathCount = deathCount + 1
		if deathCount >= 3 or mobName ~= "Death Talon Wyrmguard" then
			BigWigs:CheckForBossDeath(msg, self)
		end
	end
end

-- Minimum damage (resisted/absorbed added back) that only a vulnerable school reaches.
-- Values are the Kronos thresholds. {hit, crit}; periodic ticks use hit only.
local directMin = {
	Arcane = {600, 1200}, Fire = {1300, 2600}, Frost = {800, 1600}, Nature = {900, 1800}, Shadow = {1700, 3400},
}
local periodicMin = { Arcane = 250, Fire = 400, Nature = 300, Shadow = 500 }

-- spell: spell name, total: damage incl. resisted/absorbed, crit: boolean, periodic: boolean
function module:CheckVulnerability(school, spell, total, crit, periodic)
	if not self.db.profile.vulnerability or not school or not total then return end
	local need
	if periodic then
		need = periodicMin[school]
		if school == L["fire"] and string.find(spell, L["ignite"]) then need = nil end
		if school == L["shadow"] and string.find(spell, L["curseofdoom"]) then need = 3000 end
	else
		local t = directMin[school]
		if t then
			need = t[1]
			if crit then need = t[2] end
			if school == L["arcane"] and string.find(spell, L["starfire"]) then
				need = 800
				if crit then need = 1200 end
			elseif school == L["nature"] and string.find(spell, L["thunderfury"]) then
				need = 800
				if crit then need = 1200 end
			end
		end
	end
	if need and total >= need then
		self:IdentifyVulnerability(school)
	end
end

function module:CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE(msg)
	if self.db.profile.vulnerability then
		local _, _, dmg, school, userspell, partial = string.find(msg, L["vulnerability_dots_test"])
		if dmg and school and userspell then
			local total = tonumber(dmg)
			if partial and partial ~= "" then total = total + tonumber(partial) end
			self:CheckVulnerability(school, userspell, total, false, true)
		end
	end
end

function module:PlayerDamageEvents(msg)
	if self.db.profile.vulnerability then
		local _, _, userspell, stype, dmg, school, partial = string.find(msg, L["vulnerability_direct_test"])
		if stype and dmg and school then
			local total = tonumber(dmg)
			if partial and partial ~= "" then total = total + tonumber(partial) end
			self:CheckVulnerability(school, userspell, total, stype == L["crit"], false)
		end
	end
end

-- 1.14.2: read the combat log directly so resisted/absorbed amounts count too.
local schoolByMask = { [4] = "Fire", [8] = "Nature", [16] = "Frost", [32] = "Shadow", [64] = "Arcane" }
function module:CombatLog()
	local _, sub, _, _, _, _, _, _, dstName, _, _, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10 = CombatLogGetCurrentEventInfo()
	if dstName ~= module.translatedName then return end
	if sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" then
		local school = schoolByMask[p6]
		if school then
			local total = (p4 or 0) + (p7 or 0) + (p9 or 0)
			self:CheckVulnerability(school, p2 or "", total, p10 and true or false, sub == "SPELL_PERIODIC_DAMAGE")
		end
	end
end

function module:Event(msg)
	if string.find(msg, L["warstomp_trigger"]) then
		self:Sync(syncName.warstomp)
	end
end

function module:BigWigs_RecvSync( sync, rest, nick )
	if sync == syncName.warstomp and self.db.profile.warstomp then
		self:WarStomp(stompNumber)
		stompNumber = stompNumber + 1
		if stompNumber >= 4 then
			stompNumber = 1
		end
	end
end
			
function module:WarStomp(number)
	self:IntervalBar(L["warstomp_bar"]..number, timer.warstomp[1], timer.warstomp[2], icon.warstomp)
end

function module:IdentifyVulnerability(school)
	if not self.db.profile.vulnerability or type(school) ~= "string" then return end
	if vulnerability == school then return end
	if vulnerability then
		self:RemoveBar(format(L["vuln_bar"], vulnerability))
	end
	vulnerability = school
	self:Message(format(L["vulnerability_message"], school), "Important", true, "Alarm")
	local key = string.lower(school)
	local color = { Nature = "green", Frost = "blue", Fire = "red", Arcane = "pink", Shadow = "black" }
	self:Bar(format(L["vuln_bar"], school), timer.vulnerability, icon[key], true, color[school])
end
end

Setup("Death Talon Wyrmguard", "Wyrmguard")
Setup("Death Talon Overseer", "Overseer")
