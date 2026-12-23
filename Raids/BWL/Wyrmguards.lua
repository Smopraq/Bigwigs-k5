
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
	vulnerability_desc = "Announce the mob's vulnerability once; it never changes.",
	
	hit = "hits",
	crit = "crits",
	vuln_bar = "%s Vulnerability: %s",
	
	warstomp_trigger = mobName.."'s War Stomp",
	warstomp_bar = "War Stomp CD",
	
	vulnerability_direct_test = "^[%w]+[%s's]* ([%w%s:]+) ([%w]+) "..mobName.." for ([%d]+) ([%w]+) damage%.[%s%(]*([%d]*)",
	vulnerability_dots_test = "^"..mobName.." suffers ([%d]+) ([%w]+) damage from [%w]+[%s's]* ([%w%s:]+)%.[%s%(]*([%d]*)",
	vulnerability_message = "%s Vulnerability: %s!",
	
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
	vulnOthers = 0.5, -- 1.14.2 clients that did not make the vulnerable hit wait this long before their icon sync,
	vulnSync = 1, -- plus a share of this many seconds by their clock (as Golemagg PyroblastEvent)
	vulnWait = 2, -- 1.12.1 waits this long for that sync while a marked mob of this name is in sight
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
	warstomp = cmdName.."Warstomp"..module.revision,
	vuln = cmdName.."Vuln"..module.revision, -- + school + icon, so one mob's sync never throttles another's
}

-- vulnerabilities already called out in this fight: by mob GUID on 1.14.2, by school on 1.12.1
-- (the 1.12.1 combat text names the mob only, so mobs with the same name cannot be told apart there)
-- 1.12.1: seen[school] = 1 after a callout without icon, 2 after one with icon; seen[school..icon] = true
local seen = {}
local waiting = {}
local stompNumber = 1
local deathCount = 0
local logClient = false -- 1.14.2: the combat log gives each mob's GUID and raid icon

-- Raid icon of a mob, 1 to 8 or nil. 1.14.2 combat log raid flags: COMBATLOG_OBJECT_RAIDTARGET1-8 = 1, 2, 4 ... 128
-- (interface_vanilla framexml constants.lua:360-367); if they show none, a unit with that GUID that the raid can see.
local function IconOf(guid, raidFlags)
	if type(raidFlags) == "number" and raidFlags > 0 then
		local low = raidFlags - math.floor(raidFlags / 256) * 256
		local i, p = 1, 1
		while i <= 8 do
			if low == p then return i end
			i, p = i + 1, p * 2
		end
	end
	if not guid or not UnitGUID then return nil end
	local function check(u)
		if UnitGUID(u) == guid then return GetRaidTargetIndex(u) end
	end
	local r = check("target") or check("mouseover")
	if r then return r end
	local n, i = BigWigsK5Compat:GetRaidCount(), 1
	while i <= n do
		r = check("raid" .. i .. "target")
		if r then return r end
		i = i + 1
	end
	i = 1
	while i <= 4 do
		r = check("party" .. i .. "target")
		if r then return r end
		i = i + 1
	end
end

-- Icon in front of the mob name: the icon itself on 1.14.2 (ICON_LIST, interface framexml chatframe.lua:649-658),
-- its name on 1.12.1 (RAID_TARGET_1-8, FrameXML GlobalStrings.lua:3278-3285, "{Skull} ").
local function IconText(i)
	if not i then return "" end
	if logClient and ICON_LIST and ICON_LIST[i] then return ICON_LIST[i] .. "0|t " end
	local n = ({RAID_TARGET_1, RAID_TARGET_2, RAID_TARGET_3, RAID_TARGET_4, RAID_TARGET_5, RAID_TARGET_6, RAID_TARGET_7, RAID_TARGET_8})[i]
	if n then return "{" .. n .. "} " end
	return ""
end

-- 1.12.1: is a mob of this name with a raid icon in sight (own target, mouseover, a raid or party member's target)?
local function MarkedInSight()
	local function check(u)
		return UnitName(u) == module.translatedName and GetRaidTargetIndex(u) ~= nil
	end
	if check("target") or check("mouseover") then return true end
	local n, i = BigWigsK5Compat:GetRaidCount(), 1
	while i <= n do
		if check("raid" .. i .. "target") then return true end
		i = i + 1
	end
	i = 1
	while i <= 4 do
		if check("party" .. i .. "target") then return true end
		i = i + 1
	end
	return false
end

function module:OnEnable()
	logClient = BigWigsK5Compat and not BigWigsK5Compat.isVanilla and BigWigsK5Compat.hasCombatLog and true or false
	if logClient then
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
	self:ResetVulnerability()
end

function module:OnEngage()
	self:ResetVulnerability()
end

function module:ResetVulnerability()
	local school
	for school in pairs(waiting) do self:CancelScheduledEvent(syncName.vuln .. "Wait" .. school) end
	seen = {}
	waiting = {}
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
-- Nature 300/600: the nature damage of most raids is Instant Poison (250-450 on a nature vulnerable mob, 30-90 on the
-- others: Spell.dbc 22277-22281 Elemental Shield gives -75% to all magic and +1100% to one school). At 900 the 13 and
-- 20 December logs missed every nature vulnerability that only poisons hit; the highest nature hit on a mob without it
-- was 148 (Wrath). Thunderfury needs no own value any more.
local directMin = {
	Arcane = {600, 1200}, Fire = {1300, 2600}, Frost = {800, 1600}, Nature = {300, 600}, Shadow = {1700, 3400},
}
local periodicMin = { Arcane = 250, Fire = 400, Nature = 300, Shadow = 500 }

-- spell: spell name, total: damage incl. resisted/absorbed, crit: boolean, periodic: boolean, mob: GUID (1.14.2) or nil,
-- raidFlags: the mob's combat log raid flags (1.14.2) or nil, own: the hit came from the player or the player's pet
function module:CheckVulnerability(school, spell, total, crit, periodic, mob, raidFlags, own)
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
			end
		end
	end
	if need and total >= need then
		self:IdentifyVulnerability(school, mob, raidFlags, own)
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
	local _, sub, _, srcGUID, _, _, _, dstGUID, dstName, _, dstRaidFlags, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10 = CombatLogGetCurrentEventInfo()
	if dstName ~= module.translatedName then return end
	if sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" then
		local school = schoolByMask[p6]
		if school then
			local total = (p4 or 0) + (p7 or 0) + (p9 or 0)
			local own = srcGUID ~= nil and (srcGUID == UnitGUID("player") or srcGUID == UnitGUID("pet"))
			self:CheckVulnerability(school, p2 or "", total, p10 and true or false, sub == "SPELL_PERIODIC_DAMAGE", dstGUID, dstRaidFlags, own)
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
	elseif not logClient and self.engaged and self.db.profile.vulnerability and string.find(sync, "^" .. syncName.vuln) then
		local _, _, school, i = string.find(rest or "", "^(%a+) (%d)$")
		i = tonumber(i)
		if school and directMin[school] and i and i >= 1 and i <= 8 then
			self:IconVulnerability(school, i)
		end
	end
end
			
function module:WarStomp(number)
	self:IntervalBar(L["warstomp_bar"]..number, timer.warstomp[1], timer.warstomp[2], icon.warstomp)
end

-- once per mob: a mob's vulnerability never changes while it is fought
function module:IdentifyVulnerability(school, mob, raidFlags, own)
	if not self.db.profile.vulnerability or type(school) ~= "string" then return end
	if mob then
		-- 1.14.2: once per GUID, with the mob's raid icon; 1.12.1 players get that icon by sync.
		-- The player whose own hit showed it sends at once; every other client waits timer.vulnOthers plus its
		-- clock remainder of timer.vulnSync, and the first sync it receives (throttle) keeps it from sending.
		if seen[mob] then return end
		seen[mob] = true
		local i = IconOf(mob, raidFlags)
		if i then
			local s = syncName.vuln .. school .. i
			self:ThrottleSync(10, s)
			if own then
				self:Sync(s .. " " .. school .. " " .. i)
			else
				local delay = GetTime() / timer.vulnSync
				delay = timer.vulnOthers + (delay - math.floor(delay)) * timer.vulnSync
				self:DelayedSync(delay, s .. " " .. school .. " " .. i)
			end
		end
		self:AnnounceVulnerability(school, i)
		return
	end
	-- 1.12.1: once per school; wait a moment for a 1.14.2 player's icon sync while a marked mob is in sight
	if seen[school] or waiting[school] then return end
	if MarkedInSight() then
		waiting[school] = true
		self:ScheduleEvent(syncName.vuln .. "Wait" .. school, self.PlainVulnerability, timer.vulnWait, self, school)
		return
	end
	self:PlainVulnerability(school)
end

-- 1.12.1: no icon sync came in time
function module:PlainVulnerability(school)
	waiting[school] = nil
	if seen[school] then return end
	seen[school] = 1
	self:AnnounceVulnerability(school)
end

-- 1.12.1: a 1.14.2 player saw this school on the mob with raid icon i
function module:IconVulnerability(school, i)
	if seen[school .. i] or seen[school] == 1 then return end
	if waiting[school] then
		waiting[school] = nil
		self:CancelScheduledEvent(syncName.vuln .. "Wait" .. school)
	end
	seen[school] = 2
	seen[school .. i] = true
	self:AnnounceVulnerability(school, i)
end

function module:AnnounceVulnerability(school, i)
	local mark = IconText(i)
	self:Message(format(L["vulnerability_message"], mark .. module.translatedName, school), "Important", true, "Alarm")
	local key = string.lower(school)
	local color = { Nature = "green", Frost = "blue", Fire = "red", Arcane = "pink", Shadow = "black" }
	self:Bar(mark .. format(L["vuln_bar"], school, module.translatedName), timer.vulnerability, icon[key], true, color[school])
end
end

Setup("Death Talon Wyrmguard", "Wyrmguard")
Setup("Death Talon Overseer", "Overseer")
