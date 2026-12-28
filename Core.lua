
------------------------------
--      Are you local?      --
------------------------------

local BZ = AceLibrary("Babble-Zone-2.2")
local BB = AceLibrary("Babble-Boss-2.2")
local L = AceLibrary("AceLocale-2.2"):new("BigWigs")

local surface = AceLibrary("Surface-1.0")

surface:Register("Armory", "Interface\\AddOns\\Bigwigs-k5\\Textures\\Armory")
surface:Register("Otravi", "Interface\\AddOns\\Bigwigs-k5\\Textures\\otravi")
surface:Register("Smooth", "Interface\\AddOns\\Bigwigs-k5\\Textures\\smooth")
surface:Register("Glaze", "Interface\\AddOns\\Bigwigs-k5\\Textures\\glaze")
surface:Register("Charcoal", "Interface\\AddOns\\Bigwigs-k5\\Textures\\Charcoal")
surface:Register("BantoBar", "Interface\\AddOns\\Bigwigs-k5\\Textures\\default")
surface:Register("K5 Flat", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5flat")
surface:Register("K5 Sheen", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5sheen")
-- Bar textures taken from the Details addon (Details\images), saved as uncompressed 32bpp TGA.
surface:Register("Details Banto", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_banto")
surface:Register("Details Glass", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_glass")
surface:Register("Details Hyanda", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_hyanda")
surface:Register("Details Skyline", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_skyline")
surface:Register("Details Serenity", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_serenity")
surface:Register("Details 2020", "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5d_2020")

----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function() return {
	["%s mod enabled"] = true,
	["Target monitoring enabled"] = true,
	["Target monitoring disabled"] = true,
	["%s engaged!"] = true,
	["%s has been defeated"] = true,     -- "<boss> has been defeated"
	["%s have been defeated"] = true,    -- "<bosses> have been defeated"

	-- AceConsole strings
	["boss"] = true,
	["Bosses"] = true,
	["Options for boss modules."] = true,
	["Options for bosses in %s."] = true, -- "Options for bosses in <zone>"
	["Options for %s (r%s)."] = true,     -- "Options for <boss> (<revision>)"
	["plugin"] = true,
	["Plugins"] = true,
	["Options for plugins."] = true,
	["extra"] = true,
	["Extras"] = true,
	["Options for extras."] = true,
	["toggle"] = true,
	["Active"] = true,
	["Activate or deactivate this module."] = true,
	["reboot"] = true,
	["rebootall"] = true,
	["Reboot"] = true,
	["Reboot All"] = true,
	["Reboot this module."] = true,
	["debug"] = true,
	["Debugging"] = true,
	["Show debug messages."] = true,
	["Forces the module to reset for everyone in the raid.\n\n(Requires assistant or higher)"] = true,
	["%s has requested forced reboot for the %s module."] = true,
	bosskill_cmd = "kill",
	bosskill_name = "Boss death",
	bosskill_desc = "Announce when boss is defeated",

	["Other"] = true,
	["Load"] = true,
	["Load All"] = true,
	["Load all %s modules."] = true,

	-- AceConsole zone commands
	["Zul'Gurub"] = "ZG",
	["Molten Core"] = "MC",
	["Blackwing Lair"] = "BWL",
	["Ahn'Qiraj"] = "AQ40",
	["Ruins of Ahn'Qiraj"] = "AQ20",
	["Onyxia's Lair"] = "Onyxia",
	["Naxxramas"] = "Naxxramas",
	["Silithus"] = true,
	["Outdoor Raid Bosses"] = "Outdoor",
	["Outdoor Raid Bosses Zone"] = "Outdoor Raid Bosses", -- DO NOT EVER TRANSLATE untill I find a more elegant option

	--Name for exception bosses (neutrals that enable modules)
	["Vaelastrasz the Corrupt"] = true,
	["Lord Victor Nefarius"] = true,

	["You have slain %s!"] = true,
} end)




L:RegisterTranslations("deDE", function() return {
	["%s mod enabled"] = "%s Modul aktiviert",
	["Target monitoring enabled"] = "Zielüberwachung aktiviert",
	["Target monitoring disabled"] = "Zielüberwachung deaktiviert",
	["%s engaged!"] = "%s angegriffen!",
	["%s has been defeated"] = "%s wurde besiegt",     -- "<boss> has been defeated"
	["%s have been defeated"] = "%s wurden besiegt",    -- "<bosses> have been defeated"

	-- AceConsole strings
	-- ["boss"] = true,
	["Bosses"] = "Bosse",
	["Options for boss modules."] = "Optionen für Boss Module.",
	["Options for bosses in %s."] = "Optionen für Bosse in %s.", -- "Options for bosses in <zone>"
	["Options for %s (r%s)."] = "Optionen für %s (r%s).",     -- "Options for <boss> (<revision>)"
	-- ["plugin"] = true,
	["Plugins"] = "Plugins",
	["Options for plugins."] = "Optionen für Plugins.",
	-- ["extra"] = true,
	["Extras"] = "Extras",
	["Options for extras."] = "Optionen für Extras.",
	-- ["toggle"] = true,
	["Active"] = "Aktivieren",
	["Activate or deactivate this module."] = "Aktiviert oder deaktiviert dieses Modul.",
	-- ["reboot"] = true,
	["Reboot"] = "Neustarten",
	["Reboot All"] = "Alles Neustarten",
	["Reboot this module."] = "Startet dieses Modul neu.",
	-- ["debug"] = true,
	["Debugging"] = "Debugging",
	["Show debug messages."] = "Zeige Debug Nachrichten.",
	["Forces the module to reset for everyone in the raid.\n\n(Requires assistant or higher)"] = "Erzwingt dass das Modul für jeden im Raid zurückgesetzt wird.\n\n(Benötigt Schlachtzugleiter oder Assistent)",
	["%s has requested forced reboot for the %s module."] = "%s hat einen Zwangsneustart für das %s-Modul beantragt.",
	-- bosskill_cmd = "kill",
	bosskill_name = "Boss besiegt",
	bosskill_desc = "Melde, wenn ein Boss besiegt wurde.",

	-- AceConsole zone commands
	["Zul'Gurub"] = "ZG",
	["Molten Core"] = "MC",
	["Blackwing Lair"] = "BWL",
	["Ahn'Qiraj"] = "AQ40",
	["Ruins of Ahn'Qiraj"] = "AQ20",
	["Onyxia's Lair"] = "Onyxia",
	["Naxxramas"] = "Naxxramas",
	-- ["Silithus"] = true,
	["Outdoor Raid Bosses"] = "Outdoor",
	-- ["Outdoor Raid Bosses Zone"] = "Outdoor Raid Bosses", -- DO NOT EVER TRANSLATE untill I find a more elegant option

	["You have slain %s!"] = "Ihr habt %s getötet!",
} end)


---------------------------------
--      Addon Declaration      --
---------------------------------

BigWigs = AceLibrary("AceAddon-2.0"):new("AceEvent-2.0", "AceDebug-2.0", "AceModuleCore-2.0", "AceConsole-2.0", "AceDB-2.0", "AceHook-2.1")
BigWigs:SetModuleMixins("AceDebug-2.0", "AceEvent-2.0", "CandyBar-2.1")
BigWigs:RegisterDB("BigWigsK5DB", "BigWigsK5DBPerChar")
BigWigs.cmdtable = {type = "group", handler = BigWigs, args = {
	[L["boss"]] = {
		type = "group",
		name = L["Bosses"],
		desc = L["Options for boss modules."],
		args = {},
		disabled = function() return not BigWigs:IsActive() end,
	},
	[L["plugin"]] = {
		type = "group",
		name = L["Plugins"],
		desc = L["Options for plugins."],
		args = {},
		disabled = function() return not BigWigs:IsActive() end,
	},
	[L["extra"]] = {
		type = "group",
		name = L["Extras"],
		desc = L["Options for extras."],
		args = {},
		disabled = function() return not BigWigs:IsActive() end,
	},
}}
BigWigs:RegisterChatCommand({"/bw", "/BigWigs"}, BigWigs.cmdtable, "BIGWIGSKFIVE") -- fixed name: Gui\ConfigWindow.lua opens the window on /bw without arguments
BigWigs.debugFrame = ChatFrame1
BigWigs.revision = 30001

function BigWigs:DebugMessage(msg, module)
	if not msg then msg = "" end
	local prefix = "|cfB34DFFf[BigWigs Debug]|r - ";
	local core = BigWigs
	local debugFrame = DEFAULT_CHAT_FRAME
	if module then
		if module.core then
			core = module.core
		end
		if module.debugFrame then
			debugFrame = self.debugFrame
		end
	end

	if core:IsDebugging() then
		(debugFrame or DEFAULT_CHAT_FRAME):AddMessage(prefix .. msg)
	end
end

------------------------------
--      KLHThreatMeter      --
------------------------------
BigWigs.forceReset = nil;

-- The raid commands of KLH Threat Meter. With KTM installed it sends them, without it (always on 1.14.2) the
-- threat module does (Plugins\Threat.lua), in the same format, so boss modules never depend on KTM.
function BigWigs:KTM_SetTarget(name)
	if type(klhtm) == "table" then klhtm.net.sendmessage("target " .. name)
	elseif BigWigsThreat then BigWigsThreat:SetMaster(name) end
end

function BigWigs:KTM_IsTarget(name)
	if type(klhtm) == "table" then return klhtm.target.targetismaster(name) == true end
	return BigWigsThreat == nil or BigWigsThreat:IsMaster(name)
end

function BigWigs:KTM_ClearRaid()
	if type(klhtm) == "table" then klhtm.net.clearraidthreat()
	elseif BigWigsThreat then BigWigsThreat:ClearRaid() end
end

function BigWigs:KTM_ClearTarget(forceReset)
	if BigWigsK5Compat:IsRaidLeaderOrOfficer() then
		if type(klhtm) == "table" then klhtm.net.clearmastertarget()
		elseif BigWigsThreat then BigWigsThreat:SetMaster(nil) end
		if forceReset then
			BigWigsKtm:KTM_Reset()
		end
	end
end

--------------------------------
--      Module Prototype      --
--------------------------------

-- do not override
BigWigs.modulePrototype.core = BigWigs
BigWigs.modulePrototype.debugFrame = ChatFrame1
BigWigs.modulePrototype.engaged = false
BigWigs.modulePrototype.bossSync = nil -- "Ouro"

-- override
BigWigs.modulePrototype.revision = 1 -- To be overridden by the module!
BigWigs.modulePrototype.started = false
BigWigs.modulePrototype.zonename = nil -- AceLibrary("Babble-Zone-2.2")["Ahn'Qiraj"]
BigWigs.modulePrototype.enabletrigger = nil -- boss
BigWigs.modulePrototype.wipemobs = nil -- adds that will be considered in CheckForEngage
BigWigs.modulePrototype.markmobs = nil -- {"Firesworn"}: adds that get a raid icon automatically (Plugins\AddMarks.lua)
BigWigs.modulePrototype.markswitch = nil -- "icon": the module's own switch for that, it also works while the automarker is off
BigWigs.modulePrototype.markgone = nil -- 5: an icon of these adds is free again after this many seconds without a sign of the mob
BigWigs.modulePrototype.toggleoptions = nil -- {"sweep", "sandblast", "scarab", -1, "emerge", "submerge", -1, "berserk", "bosskill"}
BigWigs.modulePrototype.proximityCheck = nil -- function(unit) return CheckInteractDistance(unit, 2) end
BigWigs.modulePrototype.proximitySilent = nil -- false
BigWigs.modulePrototype.trashMod = nil --change to true for trash/special boss mods
BigWigs.modulePrototype.persistBars = nil --true: bars survive Disengage (out of combat), e.g. respawn timers
BigWigs.modulePrototype.zoneBars = nil --true: a plugin whose bars stop when you leave the zone they were started in (boss modules always do)
BigWigs.modulePrototype.keepBars = nil --{[text] = true}: bars of a zoneBars plugin that keep running in every zone

-- do not override
function BigWigs.modulePrototype:IsBossModule()
	return self.zonename and self.enabletrigger and true
end
-- do not override
function BigWigs.modulePrototype:DebugMessage(msg)
	self.core:DebugMessage(msg, self)
end
-- do not override
function BigWigs.modulePrototype:OnInitialize()
	-- Unconditionally register, this shouldn't happen from any other place
	-- anyway.
	self.core:RegisterModule(self.name, self)

	-- Notify observers that we have loaded.
	self:TriggerEvent("BigWigs_ModuleLoaded", self.name, self)

	-- workaround to trigger OnSetup if enabled manually
	self:RegisterEvent("Ace2_AddonEnabled")
end
function BigWigs.modulePrototype:Ace2_AddonEnabled(module)
	if module and type(module) == "table" and module:ToString() == self:ToString() and self:IsBossModule() then
		BigWigs:SetupModule(module:ToString())
	end
end


-- override
function BigWigs.modulePrototype:OnSetup()
end
function BigWigs.modulePrototype:OnEngage()
end
function BigWigs.modulePrototype:OnDisengage()
end

-- do not override
function BigWigs.modulePrototype:Engage(elapsed)
	self:DebugMessage("Engage() " .. self:ToString())
	elapsed = tonumber(elapsed) or 0
	if elapsed < 0 then elapsed = 0 end

	-- a boss module only runs in its own zone: an engage sync also reaches raid members outside
	if not BigWigs:ZoneIsTrigger(self, GetRealZoneText()) then return end

	if not BigWigs:IsModuleActive(self) then
		BigWigs:EnableModule(self:ToString())
	end

	if self.bossSync and not self.engaged then
		if BigWigsComm then BigWigsComm:ResetCasts() end
		BigWigsPulltimer:BigWigs_StopPulltimer()
		self.engaged = true
		self.engageTime = GetTime() - elapsed
		self:Message(string.format(L["%s engaged!"], self.translatedName), "Positive")
		if BigWigs:HasModule("BossRecords") and not self.trashMod then
			BigWigsBossRecords:StartBossfight(self)
		end
		if BigWigsK5TimerLog and not self.trashMod then
			BigWigsK5TimerLog:Start(self)
		end
		if BigWigsK5ThreatLog and not self.trashMod then
			BigWigsK5ThreatLog:Start(self)
		end
		-- late join / reload: timers started by OnEngage are shortened by the time already fought
		self.engageOffset = elapsed
		self:OnEngage()
		self.engageOffset = nil
	end
end
-- leftZone: you left the zone; the raid may still be fighting
function BigWigs.modulePrototype:Disengage(leftZone)
	if BigWigs:IsModuleActive(self) then
		if BigWigsK5TimerLog then
			BigWigsK5TimerLog:Stop(self, "wipe")
		end
		if BigWigsK5ThreatLog then
			BigWigsK5ThreatLog:Stop(self, leftZone and "left" or "wipe")
		end
		self.engaged = false
		self.started = false

		self:CancelAllScheduledEvents()

		-- the master target is raid-wide, so leaving the zone must not clear it for those still fighting
		if not leftZone then self:KTM_ClearTarget() end

		self:RemoveIcon()
		self:RemoveWarningSign("", true)
		if not self.persistBars then
			BigWigsBars:Disable(self)
		end
		BigWigsBars:BigWigs_HideCounterBars()

		self:RemoveProximity()

		self:OnDisengage()
	end
end
function BigWigs.modulePrototype:Victory()
	if self.engaged then
		if self.db.profile.bosskill then
			self:Message(string.format(L["%s has been defeated"], self.translatedName), "Bosskill", nil, "Victory")
		end
		if BigWigs:HasModule("BossRecords") and not self.trashMod then
			BigWigsBossRecords:EndBossfight(self)
		end
		if BigWigsK5TimerLog then
			BigWigsK5TimerLog:Stop(self, "kill")
		end
		if BigWigsK5ThreatLog then
			BigWigsK5ThreatLog:Stop(self, "kill")
		end
		self:DebugMessage("Boss dead, disabling module ["..self:ToString().."].")
		self.core:DisableModule(self:ToString())
	end
end
function BigWigs.modulePrototype:Disable()
	self:Disengage()
	self.core:ToggleModuleActive(self, false)
end

-- synchronize functions
function BigWigs.modulePrototype:GetEngageSync()
	return "BossEngaged"
end
function BigWigs.modulePrototype:SendEngageSync()
	if self.bossSync then
		--self:TriggerEvent("BigWigs_SendSync", "BossEngaged "..self:ToString())
		self:Sync(self:GetEngageSync() .. " " .. self.bossSync)
	end
end

function BigWigs.modulePrototype:GetWipeSync()
	return "BossWipe"
end
--[[function BigWigs.modulePrototype:SendWipeSync()
if self.bossSync then
--self:TriggerEvent("BigWigs_SendSync", "BossEngaged "..self:ToString())
self:Sync(self:GetWipeSync() .. " " .. self.bossSync)
end
end]]

function BigWigs.modulePrototype:GetBossDeathSync()
	return "BossDeath"
end
function BigWigs.modulePrototype:SendBossDeathSync()
	if self.bossSync then
		--self:TriggerEvent("BigWigs_SendSync", "Bosskill "..self.bossSync)
		self:Sync(self:GetBossDeathSync() .. " " .. self.bossSync)
	end
end

--------------------------------
--      Reading game texts    --
--------------------------------
-- Every trigger that listens to a yell, emote, say, system or combat text goes through BigWigs:Reads.
-- It compares the words that carry the meaning, not the exact text: capitals, punctuation, extra spaces
-- and the small words in FILLER never matter.
-- How a trigger is written:
--   under attack       these words, right after each other
--   tower * attack     * = any words, or none, in between
--   hits/crits         one of these words
--   fail*              a word that begins with "fail"
--   (.+) (.-) (%a+)    returns the words found there: as many as possible, as few as possible, one word
--   (Horde/Alliance)   returns which of these words it was
--   ^ and $            the text starts, or ends, here
local WORD = "[%w\128-\255]+"
local FILLER = {the = true, a = true, an = true, of = true, to = true, s = true}

local heard                       -- the text that is split into the tables below
local count = 0                   -- its number of words
local words, from, till = {}, {}, {} -- lower case word, first and last character of each word
local has = {}                    -- [word] = true
local capFrom, capTill = {}, {}   -- [capture] = first and last word
local triggers = {}               -- [trigger text] = steps

local function Listen(msg)
	if msg == heard then return end
	for w in pairs(has) do has[w] = nil end
	count = 0
	local low = string.lower(msg)
	local s, e = string.find(low, WORD)
	while s do
		count = count + 1
		words[count], from[count], till[count] = string.sub(low, s, e), s, e
		has[words[count]] = true
		s, e = string.find(low, WORD, e + 1)
	end
	heard = msg
end

-- "hits/crits" or "fail*": a step that takes one word out of a few
local function Choice(text)
	local step = {word = {}}
	local pos, n, last = 1, 0, nil
	while true do
		local s, e, w = string.find(text, "([^/]+)", pos)
		if not s then break end
		if string.sub(w, -1) == "*" then
			step.begins = string.sub(w, 1, -2)
		else
			step.word[w] = true
			n, last = n + 1, w
		end
		pos = e + 1
	end
	if n == 1 and not step.begins then step.only = last end
	return step
end

local function Understand(trigger)
	local t = {captures = 0, first = string.sub(trigger, 1, 1) == "^", last = string.sub(trigger, -1) == "$"}
	local text = string.lower(trigger)
	local pos, len, n, filler = 1, string.len(text), 0, false
	while pos <= len do
		local c = string.sub(text, pos, pos)
		local step
		if c == "%" then -- an escaped sign
			pos = pos + 2
		elseif c == "(" then
			local close = string.find(text, ")", pos, true) or len + 1
			local inside = string.sub(text, pos + 1, close - 1)
			if string.find(inside, "/", 1, true) then
				step = Choice(inside)
			elseif inside == ".+" or inside == ".*" then
				step = {many = true}
			elseif inside == ".-" then
				step = {many = true, few = true}
			else
				step = {one = true, number = inside == "%d+"}
			end
			t.captures = t.captures + 1
			step.capture = t.captures
			step.skip = filler
			pos = close + 1
		elseif c == "*" then
			step = {gap = true}
			pos = pos + 1
		else
			local _, e = string.find(text, "^[%w\128-\255/]+%*?", pos)
			if e then
				local w = string.sub(text, pos, e)
				if FILLER[w] then
					filler = true
					if n > 0 then t[n].trim = true end
				else
					step = Choice(w)
				end
				pos = e + 1
			else
				pos = pos + 1
			end
		end
		if step then
			n = n + 1
			t[n] = step
			filler = false
		end
	end
	t.n = n
	return t
end

local function Fits(step, w)
	return step.word[w] or (step.begins and string.sub(w, 1, string.len(step.begins)) == step.begins)
end

-- do the steps of trigger t from step i on fit the text from word m on?
local function Follow(t, i, m)
	if i > t.n then
		if t.last then
			while m <= count and FILLER[words[m]] do m = m + 1 end
			return m > count
		end
		return true
	end
	local step = t[i]
	if step.gap then
		for k = m, count + 1 do
			if Follow(t, i + 1, k) then return true end
		end
		return false
	end
	if step.word then
		while m <= count and not Fits(step, words[m]) do
			if not FILLER[words[m]] then return false end
			m = m + 1
		end
		if m > count then return false end
		if step.capture then capFrom[step.capture], capTill[step.capture] = m, m end
		return Follow(t, i + 1, m + 1)
	end
	if step.skip then
		while m < count and FILLER[words[m]] do m = m + 1 end
	end
	if m > count then return false end
	if step.one then
		if step.number and not string.find(words[m], "^%d+$") then return false end
		capFrom[step.capture], capTill[step.capture] = m, m
		return Follow(t, i + 1, m + 1)
	end
	local k, stop, add = count, m, -1
	if step.few then k, stop, add = m, count, 1 end
	for e = k, stop, add do
		if Follow(t, i + 1, e + 1) then
			while step.trim and e > m and FILLER[words[e]] do e = e - 1 end
			capFrom[step.capture], capTill[step.capture] = m, e
			return true
		end
	end
	return false
end

local function Captured(t, i)
	if i > t.captures then return nil end
	return string.sub(heard, from[capFrom[i]], till[capTill[i]])
end

-- Does this text say what the trigger means? Returns like string.find: start, end, captures. nil when it does not.
function BigWigs:Reads(msg, trigger)
	if type(msg) ~= "string" or type(trigger) ~= "string" then return nil end
	local t = triggers[trigger]
	if not t then
		t = Understand(trigger)
		triggers[trigger] = t
	end
	if t.n == 0 then return nil end
	Listen(msg)
	for i = 1, t.n do
		if t[i].only and not has[t[i].only] then return nil end
	end
	local stop = count
	if t.first or t[1].many then stop = 1 end
	for m = 1, stop do
		if Follow(t, 1, m) then
			return 1, string.len(msg), Captured(t, 1), Captured(t, 2), Captured(t, 3), Captured(t, 4), Captured(t, 5)
		end
	end
	return nil
end

-- Does this death line say that exactly this mob died? ("Shade of Taerar dies." is not Taerar.)
function BigWigs:ReadsDeath(msg, name)
	return self:Reads(msg, "^" .. string.format(UNITDIESOTHER, name) .. "$")
end
function BigWigs:ReadsSlain(msg, name)
	return self:Reads(msg, "^" .. string.format(L["You have slain %s!"], name) .. "$")
end

-- event handler
local yellTriggers = {} -- [i] = {yell, bossmod}
function BigWigs.modulePrototype:RegisterYellEngage(yell)
	-- Bosses with Yells as Engagetrigger should go through even when the bossmod isn't active yet.
	tinsert(yellTriggers, {yell, self})
end
function BigWigs:CHAT_MSG_MONSTER_YELL(msg)
	for i=1, table.getn(yellTriggers) do
		local yell  = yellTriggers[i][1]
		local mod   = yellTriggers[i][2]
		if self:Reads(msg, yell) then
			-- enable and engage
			self:EnableModule(mod:ToString())
			--self:TriggerEvent("BigWigs_SendSync", "BossEngaged "..self:ToString())
			mod:DebugMessage(mod:ToString() .. " CHAT_MSG_MONSTER_YELL Engage")
			mod:SendEngageSync()
		end
	end
end
BigWigs:RegisterEvent("CHAT_MSG_MONSTER_YELL")

function BigWigs:CheckForEngage(module)
	if module and module:IsBossModule() and not module.engaged then
		local function IsBossInCombat()
			local t = module.enabletrigger
			local a = module.wipemobs
			if not t then return false end
			if type(t) == "string" then t = {t} end
			if a then
				if type(a) == "string" then a = {a} end
				for k,v in pairs(a) do table.insert(t, v) end
			end

			if UnitExists("target") and UnitAffectingCombat("target") then
				local target = UnitName("target")
				for _, mob in pairs(t) do
					if target == mob then
						return true
					end
				end
			end

			local num = BigWigsK5Compat:GetRaidCount()
			for i = 1, num do
				local raidUnit = string.format("raid%starget", i)
				if UnitExists(raidUnit) and UnitAffectingCombat(raidUnit) then
					local target = UnitName(raidUnit)
					for _, mob in pairs(t) do
						if target == mob then
							return true
						end
					end
				end
			end
			return false
		end

		local inCombat = IsBossInCombat()
		local running = module:IsEventScheduled(module:ToString().."_CheckStart")
		if inCombat then
			module:DebugMessage("Scan returned true, engaging ["..module:ToString().."].")
			module:CancelScheduledEvent(module:ToString().."_CheckStart")
			-- ask engaged raid members how long the fight has run; engage at once on their answer,
			-- otherwise (we are first) after a short wait
			module:Sync("EngageQuery " .. module.bossSync)
			module:ScheduleEvent(module:ToString().."_LateEngage", function()
				if not module.engaged then
					module:Engage()
					module:SendEngageSync()
				end
			end, 1.5)
		elseif not running then
			module:ScheduleRepeatingEvent(module:ToString().."_CheckStart", module.CheckForEngage, .5, module)
		end
	end
end
function BigWigs.modulePrototype:CheckForEngage()
	BigWigs:CheckForEngage(self)
end

function BigWigs:CheckForWipe(module)
	if module and module:IsBossModule() then
		-- prevent reset from someone outside the instance
		local isInZone = false
		if type(module.zonename) == "string" and module.zonename == GetRealZoneText() then
			isInZone = true
		elseif type(module.zonename) == "table" then
			for _, v in pairs(module.zonename) do
				if v == GetRealZoneText() then
					isInZone = true
					break
				end
			end
		end
		if not isInZone then
			return
		end

		--module:DebugMessage("BigWigs." .. module:ToString() .. ":CheckForWipe()")

		-- start wipe check in regular intervals
		local running = module:IsEventScheduled(module:ToString().."_CheckWipe")
		if not running then
			module:DebugMessage("CheckForWipe not running")
			module:ScheduleRepeatingEvent(module:ToString().."_CheckWipe", module.CheckForWipe, 5, module)
			return
		end

		local function RaidMemberInCombat()
			if UnitAffectingCombat("player") then
				return true
			end

			local num = BigWigsK5Compat:GetRaidCount()
			for i = 1, num do
				local raidUnit = string.format("raid%s", i)
				if UnitExists(raidUnit) and UnitAffectingCombat(raidUnit) then
					return true
				end
			end

			return false
		end

		local inCombat = RaidMemberInCombat()
		if not inCombat then
			module:DebugMessage("Wipe detected for module ["..module:ToString().."].")
			module:CancelScheduledEvent(module:ToString().."_CheckWipe")
			self:TriggerEvent("BigWigs_RebootModule", module:ToString())
			--module:SendWipeSync()
		end
	end
end
function BigWigs.modulePrototype:CheckForWipe()
	BigWigs:CheckForWipe(self)
end

function BigWigs:CheckForBossDeath(msg, module)
	if module and module:IsBossModule() then
		if self:ReadsDeath(msg, module:ToString()) or self:ReadsSlain(msg, module.translatedName) then
			module:SendBossDeathSync()
		end
	end
end
function BigWigs.modulePrototype:CheckForBossDeath(msg)
	BigWigs:CheckForBossDeath(msg, self)
end

-- override
function BigWigs.modulePrototype:BigWigs_RecvSync(sync, rest, nick)
end

-- test function
function BigWigs.modulePrototype:Test()
	BigWigs:Print("No tests defined for module " .. self:ToString())
end

------------------------------
--      Provided API      --
------------------------------

local delayPrefix = "ScheduledEventPrefix"

function BigWigs.modulePrototype:Sync(sync)
	self:TriggerEvent("BigWigs_SendSync", sync)
end
function BigWigs.modulePrototype:DelayedSync(delay, sync)
	self:ScheduleEvent(delayPrefix .. "Sync" .. self:ToString() .. sync, "BigWigs_SendSync", delay, sync)
end
function BigWigs.modulePrototype:CancelDelayedSync(sync)
	self:CancelScheduledEvent(delayPrefix .. "Sync" .. self:ToString() .. sync)
end
function BigWigs.modulePrototype:ThrottleSync(throttle, sync)
	self:TriggerEvent("BigWigs_ThrottleSync", sync, throttle)
end
-- This sync stands for a real boss cast that restarts a bar: the cast governs the bar, not a stray sync (Plugins/Comm.lua).
-- gap: the shortest real time between two casts, a little under the shortest one in the combat logs.
-- spread: the module restarts the bar from your own line itself and sends the sync a moment later.
function BigWigs.modulePrototype:CastSync(gap, sync, spread)
	self:TriggerEvent("BigWigs_CastSync", sync, gap, spread)
end

function BigWigs.modulePrototype:Message(text, priority, noRaidSay, sound, broadcastOnly)
	self:TriggerEvent("BigWigs_Message", text, priority, noRaidSay, sound, broadcastOnly)
end
function BigWigs.modulePrototype:DelayedMessage(delay, text, priority, noRaidSay, sound, broadcastOnly)
	local off = self.engageOffset
	if off and off > 0 and type(delay) == "number" then
		if delay <= off then return end
		delay = delay - off
	end
	return self:ScheduleEvent(delayPrefix .. "Message" .. self:ToString() .. text, "BigWigs_Message", delay, text, priority, noRaidSay, sound, broadcastOnly)
end
function BigWigs.modulePrototype:CancelDelayedMessage(text)
	self:CancelScheduledEvent(delayPrefix .. "Message" .. self:ToString() .. text)
end

function BigWigs.modulePrototype:Bar(text, time, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	local off = self.engageOffset
	if off and off > 0 and type(time) == "number" then
		time = time - off
		if time <= 0 then return end
	end
	self:TriggerEvent("BigWigs_StartBar", self, text, time, "Interface\\Icons\\" .. icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
end
function BigWigs.modulePrototype:RemoveBar(text)
	self:TriggerEvent("BigWigs_StopBar", self, text)
end

function BigWigs.modulePrototype:IntervalBar(text, intervalMin, intervalMax, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	local off = self.engageOffset
	if off and off > 0 and type(intervalMin) == "number" and type(intervalMax) == "number" then
		if intervalMax <= off then return end
		intervalMin = intervalMin - off
		if intervalMin < 1 then intervalMin = 1 end
		intervalMax = intervalMax - off
	end
	self:TriggerEvent("BigWigs_StartIntervalBar", self, text, intervalMin, intervalMax, "Interface\\Icons\\" .. icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
end
-- For the timer check (Plugins/TimerCheck.lua), when a bar does not start at the cast itself:
-- castTime = when that cast was; false = this start is no cast, so the bar before it is not judged.
function BigWigs.modulePrototype:BarCast(text, castTime)
	if not self.barCast then self.barCast = {} end
	self.barCast[text] = castTime
end
function BigWigs.modulePrototype:DelayedIntervalBar(delay, text, intervalMin, intervalMax, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	self:BarCast(text, GetTime())
	local off = self.engageOffset
	if off and off > 0 and type(delay) == "number" then
		if delay >= off then delay = delay - off
		else
			local used = off - delay
			delay = 0
			if type(intervalMax) == "number" and intervalMax <= used then return end
			if type(intervalMin) == "number" then intervalMin = intervalMin - used if intervalMin < 1 then intervalMin = 1 end end
			if type(intervalMax) == "number" then intervalMax = intervalMax - used end
		end
	end
	return self:ScheduleEvent(delayPrefix .. "Bar" .. self:ToString() .. text, "BigWigs_StartIntervalBar", delay, self, text, intervalMin, intervalMax, "Interface\\Icons\\" .. icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
end

function BigWigs.modulePrototype:DelayedBar(delay, text, time, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	self:BarCast(text, GetTime())
	local off = self.engageOffset
	if off and off > 0 and type(delay) == "number" and type(time) == "number" then
		if delay >= off then delay = delay - off
		else
			time = time - (off - delay)
			delay = 0
			if time <= 0 then return end
		end
	end
	return self:ScheduleEvent(delayPrefix .. "Bar" .. self:ToString() .. text, "BigWigs_StartBar", delay, self, text, time, "Interface\\Icons\\" .. icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
end
function BigWigs.modulePrototype:CancelDelayedBar(text)
	self:BarCast(text, nil)
	self:CancelScheduledEvent(delayPrefix .. "Bar" .. self:ToString() .. text)
end
function BigWigs.modulePrototype:BarStatus(text)
	local registered, time, elapsed, running = BigWigsBars:GetBarStatus(self, text)
	return registered, time, elapsed, running
end

function BigWigs.modulePrototype:Sound(sound)
	self:TriggerEvent("BigWigs_Sound", sound)
end
function BigWigs.modulePrototype:DelayedSound(delay, sound, id)
	if not id then id = "_" end
	return self:ScheduleEvent(delayPrefix .. "Sound" .. self:ToString() .. sound .. id, "BigWigs_Sound", delay, sound)
end
function BigWigs.modulePrototype:CancelDelayedSound(sound, id)
	if not id then id = "_" end
	self:CancelScheduledEvent(delayPrefix .. "Sound" .. self:ToString() .. sound .. id)
end

function BigWigs.modulePrototype:Icon(name, iconnumber)
	--self:TriggerEvent("BigWigs_SetRaidIcon", name, iconnumber)
end
function BigWigs.modulePrototype:RemoveIcon()
	--self:TriggerEvent("BigWigs_RemoveRaidIcon")
end

function BigWigs.modulePrototype:WarningSign(icon, duration, force)
	self:TriggerEvent("BigWigs_ShowWarningSign", "Interface\\Icons\\" .. icon, duration, force)
end
function BigWigs.modulePrototype:RemoveWarningSign(icon, forceHide)
	self:TriggerEvent("BigWigs_HideWarningSign", "Interface\\Icons\\" .. icon, forceHide)
end
function BigWigs.modulePrototype:DelayedWarningSign(delay, icon, duration, id)
	if not id then id = "_" end
	self:ScheduleEvent(delayPrefix .. "WarningSign" .. self:ToString() .. icon .. id, "BigWigs_ShowWarningSign", delay, "Interface\\Icons\\" .. icon, duration)
end
function BigWigs.modulePrototype:CancelDelayedWarningSign(icon, id)
	if not id then id = "_" end
	self:CancelScheduledEvent(delayPrefix .. "WarningSign" .. self:ToString() .. icon .. id)
end


function BigWigs.modulePrototype:Say(msg)
	SendChatMessage(msg, "SAY")
end

-- SendSay in RaidWarn plugin. Can be toggled on/off.
function BigWigs.modulePrototype:SendSay(msg)
	self:TriggerEvent("BigWigs_SendSay", msg)
end

-- proximity
function BigWigs:Proximity(moduleName)
	self:TriggerEvent("BigWigs_ShowProximity", moduleName)
end
function BigWigs.modulePrototype:Proximity()
	BigWigs:Proximity(self:ToString())
end

function BigWigs:RemoveProximity()
	self:TriggerEvent("BigWigs_HideProximity")
end
function BigWigs.modulePrototype:RemoveProximity()
	BigWigs:RemoveProximity()
end

-- doused runes

-- KLHThreatMeter
function BigWigs.modulePrototype:KTM_Reset()
	if BigWigsThreat and BigWigsThreat.Reset then BigWigsThreat:Reset() end -- every boss that wipes threat (Kel'Thuzad Chains, phase 2 ...) clears the threat panel for everyone
	if BigWigsK5Compat:IsRaidLeaderOrOfficer() then
		BigWigsKtm:KTM_Reset()
	end
end
function BigWigs.modulePrototype:KTM_ClearTarget(forceReset)
	BigWigs:KTM_ClearTarget(forceReset)
end

------------------------------
--      Initialization      --
------------------------------

function BigWigs:OnInitialize()
	if not self.version then self.version = GetAddOnMetadata("Bigwigs-k5", "Version") end
	local rev = self.revision
	for name, module in self:IterateModules() do
		--self:RegisterModule(name,module)
		rev = math.max(rev, module.revision)
	end
	self.version = (self.version or "2.0").. " |cffff8888r"..rev.."|r"
	--self:RegisterEvent("ADDON_LOADED")

	self.loading = true
	-- Activate ourselves, or at least try to. If we were disabled during a reloadUI, OnEnable isn't called,
	-- and self.loading will never be set to something else, resulting in a BigWigs that doesn't enable.
	self:ToggleActive(true)
end


function BigWigs:OnEnable()
	if AceLibrary("AceEvent-2.0"):IsFullyInitialized() then
		self:AceEvent_FullyInitialized()
	else
		self:RegisterEvent("AceEvent_FullyInitialized")
	end
	 
end

function BigWigs:AceEvent_FullyInitialized()
	-- Bigwigs-k5: always enable the non-boss modules/plugins (portals, BG, world buffs, PvP...) so they work outside raids; boss modules still enable by zone/mob.
	do
		-- Enable all disabled modules that are not boss modules.
		for name, module in self:IterateModules() do
			if type(module.IsBossModule) ~= "function" or not module:IsBossModule() then
				self:ToggleModuleActive(module, true)
			end
		end

		if BigWigsLoD then
			self:CreateLoDMenu()
		end

		self:TriggerEvent("BigWigs_CoreEnabled")

		self:RegisterEvent("BigWigs_TargetSeen")
		self:RegisterEvent("BigWigs_RebootModule")

		self:RegisterEvent("BigWigs_RecvSync")
		self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "ZoneCheck")
		self:RegisterEvent("PLAYER_ENTERING_WORLD", "ZoneCheck")
		self:TriggerEvent("BigWigs_ThrottleSync", "RebootModule", 0)
		--self:RegisterEvent("AceEvent_FullyInitialized", function() self:TriggerEvent("BigWigs_ThrottleSync", "BossEngaged", 5) end )

	end
	self.loading = nil
end


function BigWigs:OnDisable()
	-- Disable all modules
	for name, module in self:IterateModules() do
		self:ToggleModuleActive(module, false)
	end

	self:TriggerEvent("BigWigs_CoreDisabled")
end


-------------------------------
--      Module Handling      --
-------------------------------

function BigWigs:ADDON_LOADED(addon)
	local gname = GetAddOnMetadata(addon, "X-BigWigsModule")
	if not gname then return end

	local g = getglobal(gname)
	if not g or not g.name then return end

	g.external = true

	self:RegisterModule(g.name, g)
end

function BigWigs:ModuleDeclaration(bossName, zoneName)
	translatedName = AceLibrary("Babble-Boss-2.2")[bossName]
	local module = BigWigs:NewModule(translatedName)
	local L = AceLibrary("AceLocale-2.2"):new("BigWigs" .. translatedName)
	module.translatedName = translatedName

	local name = string.gsub(bossName, "%s", "") -- untranslated, unique string
	module.bossSync = bossName

	--local name = string.gsub(bossName, "%s", "") -- untranslated, unique string
	--local module = BigWigs:NewModule(name)
	--local L = AceLibrary("AceLocale-2.2"):new("BigWigs" .. name)
	--module.translatedName = AceLibrary("Babble-Boss-2.2")[bossName]

	-- zone
	local raidZones = {"Blackwing Lair", "Ruins of Ahn'Qiraj", "Ahn'Qiraj", "Molten Core", "Naxxramas", "Zul'Gurub", "Onyxia's Lair", "Upper Blackrock Spire", "Dire Maul"}
	local isOutdoorraid = true
	for i, value in ipairs(raidZones) do
		if value == zoneName then
			module.zonename = AceLibrary("Babble-Zone-2.2")[zoneName]
			isOutdoorraid = false
			break
		end
	end
	if isOutdoorraid then
		module.zonename = {
			AceLibrary("AceLocale-2.2"):new("BigWigs")["Outdoor Raid Bosses Zone"],
			AceLibrary("Babble-Zone-2.2")[zoneName]
		}
	end

	return module, L
end

function BigWigs:RegisterModule(name, module)
	--[[if module:IsRegistered() then
	error(string.format("%q is already registered.", name))
	return
	end]]

	if module:IsBossModule() then self:ToggleModuleActive(module, false) end

	-- Set up DB
	local opts
	if module:IsBossModule() and module.toggleoptions then
		opts = {}
		for _,v in pairs(module.toggleoptions) do if v ~= -1 then opts[v] = true end end
		if module.optionDefaults then for k,v in pairs(module.optionDefaults) do opts[k] = v end end -- options that start off
	end

	if module.db and module.RegisterDefaults and type(module.RegisterDefaults) == "function" then
		module:RegisterDefaults("profile", opts or module.defaultDB or {})
	else
		self:RegisterDefaults(name, "profile", opts or module.defaultDB or {})
	end

	if not module.db then module.db = self:AcquireDBNamespace(name) end

	-- Set up AceConsole
	if module:IsBossModule() then
		local cons
		local revision = type(module.revision) == "number" and module.revision or -1
		--self:Print(name .. " " .. module.bossSync .. " " .. module:ToString())
		local L2 = AceLibrary("AceLocale-2.2"):new("BigWigs"..name)
		if module.toggleoptions then
			local m = module
			cons = {
				type = "group",
				name = name,
				desc = string.format(L["Options for %s (r%s)."], name, revision),
				args = {
					[L["toggle"]] = {
						type = "toggle",
						name = L["Active"],
						guiHidden = true, -- options window: a boss module starts by itself, no switch needed
						order = 1,
						desc = "On while this boss module runs. It starts by itself when you meet the boss. Switch it here to start or stop it by hand.",
						get = function() return m.core:IsModuleActive(m) end,
						set = function() m.core:ToggleModuleActive(m) end,
					},
					[L["reboot"]] = {
						type = "execute",
						name = L["Reboot"],
						order = 2,
						desc = L["Reboot this module."],
						func = function() m.core:TriggerEvent("BigWigs_RebootModule", m:ToString()) end,
						hidden = function() return not m.core:IsModuleActive(m) end,
					},
					[L["rebootall"]] = {
						type = "execute",
						name = L["Reboot All"],
						desc = L["Forces the module to reset for everyone in the raid.\n\n(Requires assistant or higher)"],
						order = 3,
						func = function() if BigWigsK5Compat:IsRaidLeaderOrOfficer() then m.core:TriggerEvent("BigWigs_SendSync", "RebootModule "..tostring(module)) end end,
						hidden = function() return not m.core:IsModuleActive(m) end,
					},
					[L["debug"]] = {
						type = "toggle",
						name = L["Debugging"],
						desc = L["Show debug messages."],
						order = 4,
						get = function() return m:IsDebugging() end,
						set = function(v) m:SetDebugging(v) end,
						hidden = function() return not m:IsDebugging() and not BigWigs:IsDebugging() end,
					},
				},
			}
			local x = 10
			for _,v in pairs(module.toggleoptions) do
				local val = v
				x = x + 1
				if x == 11 and v ~= "bosskill" then
					cons.args["headerblankspotthingy"] = {
						type = "header",
						name = "Alerts",
						order = 5,
					}
				end
				if v == -1 then
					cons.args["blankspacer"..x] = {
						type = "header",
						order = x,
					}
				else
					local l = v == "bosskill" and L or L2
					if l:HasTranslation(v.."_validate") then
						cons.args[l[v.."_cmd"]] = {
							type = "text",
							order = v == "bosskill" and -1 or x,
							name = l[v.."_name"],
							desc = l[v.."_desc"],
							get = function() return m.db.profile[val] end,
							set = function(v) m.db.profile[val] = v end,
							validate = l[v.."_validate"],
						}
					else
						cons.args[l[v.."_cmd"]] = {
							type = "toggle",
							order = v == "bosskill" and -1 or x,
							name = l[v.."_name"],
							desc = l[v.."_desc"],
							get = function() return m.db.profile[val] end,
							set = function(v)
								m.db.profile[val] = v
								if val == m.markswitch and BigWigsAddMarks then BigWigsAddMarks:Toggled() end
							end,
						}
					end
				end
			end
		end

		if cons or module.consoleOptions then
			local zonename = type(module.zonename) == "table" and module.zonename[1] or module.zonename
			local zone = zonename
			if BZ:HasReverseTranslation(zonename) and L:HasTranslation(BZ:GetReverseTranslation(zonename)) then
				zone = L[BZ:GetReverseTranslation(zonename)]
			elseif L:HasTranslation(zonename) then
				zone = L[zonename]
			end
			zone = string.gsub(zone, "[%s]", "") -- AceConsole keys must not contain spaces
			if not self.cmdtable.args[L["boss"]].args[zone] then
				self.cmdtable.args[L["boss"]].args[zone] = {
					type = "group",
					name = zonename,
					desc = string.format(L["Options for bosses in %s."], zonename),
					args = {},
				}
			end
			if module.external then
				self.cmdtable.args[L["extra"]].args[L2["cmd"]] = cons or module.consoleOptions
			else
				self.cmdtable.args[L["boss"]].args[zone].args[L2["cmd"]] = cons or module.consoleOptions
			end
		end
	elseif module.consoleOptions then
		if module.external then
			self.cmdtable.args[L["extra"]].args[module.consoleCmd or name] = cons or module.consoleOptions
		else
			self.cmdtable.args[L["plugin"]].args[module.consoleCmd or name] = cons or module.consoleOptions
		end
	end

	module.registered = true
	if module.OnRegister and type(module.OnRegister) == "function" then
		module:OnRegister()
	end

	-- Set up target monitoring, in case the monitor module has already initialized
	--if module.zonename and module.enabletrigger then
	self:TriggerEvent("BigWigs_RegisterForTargetting", module.zonename, module.enabletrigger)
	--end
end

function BigWigs:EnableModule(moduleName, nosync)
	--local name = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName
	local m = self:GetModule(moduleName)
	-- a boss module only runs in its own zone
	if m and m:IsBossModule() and not self:ZoneIsTrigger(m, GetRealZoneText()) then return end
	if m and not self:IsModuleActive(moduleName) then
		self:ToggleModuleActive(moduleName, true)
		if m:IsBossModule() then
			--m.bossSync = m:ToString()
			if not m.translatedName then
				m.translatedName = m:ToString()
				self:DebugMessage("translatedName for module " .. m:ToString() .. " missing")
			end
			self:TriggerEvent("BigWigs_Message", string.format(L["%s mod enabled"], m.translatedName or "??"), "Core", true)
		end

		--if not nosync then self:TriggerEvent("BigWigs_SendSync", (m.external and "EnableExternal " or "EnableModule ") .. m.bossSync or (BB:GetReverseTranslation(moduleName))) end
		if not nosync then self:TriggerEvent("BigWigs_SendSync", (m.external and "EnableExternal " or "EnableModule ") .. (m.synctoken or BB:GetReverseTranslation(moduleName))) end

		self:SetupModule(moduleName)
	end
end

-- An event has one handler per module. A module that registers a death or combat event in OnEnable keeps its own handler
-- here: both run, the core check first. (A registration in OnSetup comes later and replaces the core check.)
local function RegisterCheck(m, event, check)
	local _, own = m:IsEventRegistered(event)
	if type(own) == "function" then return end -- already both, the module is set up again after a wipe
	if own and own ~= check then
		m:RegisterEvent(event, function(msg)
			m[check](m, msg)
			m[own](m, msg)
		end)
	else
		m:RegisterEvent(event, check)
	end
end

-- registers generic events
function BigWigs:SetupModule(moduleName)
	--local name = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName
	local m = self:GetModule(moduleName)
	if m and m:IsBossModule() then
		--m.bossSync = m:ToString()
		--m.bossSync = BB:GetReverseTranslation(moduleName) -- untranslated string
		--self:Print("bossSync: " .. string.gsub(BB:GetReverseTranslation(moduleName), "%s", ""))
		--m.bossSync = string.gsub(BB:GetReverseTranslation(moduleName), "%s", "") -- untranslated, unique string without spaces

		RegisterCheck(m, "PLAYER_REGEN_DISABLED", "CheckForEngage") -- addition
		RegisterCheck(m, "PLAYER_REGEN_ENABLED", "CheckForWipe")
		RegisterCheck(m, "CHAT_MSG_COMBAT_FRIENDLY_DEATH", "CheckForWipe")
		RegisterCheck(m, "CHAT_MSG_COMBAT_HOSTILE_DEATH", "CheckForBossDeath") -- addition

		m:RegisterEvent("BigWigs_RecvSync")

		m.engaged = false

		m:OnSetup()

		-- Set up while the player is already fighting (module rebooted, UI reloaded, module enabled mid-fight):
		-- no PLAYER_REGEN_DISABLED follows, so look for the boss now or the module never engages.
		if UnitAffectingCombat("player") then
			m:CheckForEngage()
		end
	end
end

function BigWigs:DisableModule(moduleName, leftZone)
	--local name = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName
	local m = self:GetModule(moduleName)
	if m then
		if m:IsBossModule() then
			m:Disengage(leftZone)
		end
		self:ToggleModuleActive(m, false)
	end
end

-- event handler
function BigWigs:BigWigs_RebootModule(moduleName)
	local moduleName = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName
	if not BigWigs:HasModule(moduleName) then
		return
	end
	local m = self:GetModule(moduleName)
	if m and m:IsBossModule() then
		self:DebugMessage("BigWigs:BigWigs_RebootModule(): " .. m:ToString())
		m:Disengage()
		self:SetupModule(moduleName)
	end
end


-------------------------------
--      Event Handler        --
-------------------------------

function BigWigs:BigWigs_RecvSync(sync, moduleName, nick)
	local s, m, n, playername = "-", "-", "-", UnitName("player")
	if sync then
		if type(sync) == "string" then
			s = sync
		else
			s = type(sync)
		end
	end
	if moduleName then
		if type(moduleName) == "string" then
			m = moduleName
		else
			m = type(moduleName)
		end
	end
	if nick then
		if type(nick) == "string" then
			if nick == playername then
				n = "you"
			else
				n = nick
			end
		else
			n = type(nick)
		end
	end
	self:DebugMessage("sync: " .. s .. " rest: " .. m .. " nick: " .. n)


	local elapsed
	if sync == "EngageElapsed" and type(moduleName) == "string" then
		local _, _, nm, el = string.find(moduleName, "^(.*)#(%d+%.?%d*)$")
		if nm then moduleName = nm elapsed = tonumber(el) end
	end

	local moduleName = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName
	local module = nil
	if self:HasModule(moduleName) then
		module = self:GetModule(moduleName)
	end

	if module and sync == "EnableModule" then
		moduleName = BB:HasTranslation(moduleName) and BB[moduleName] or moduleName

		local isInZone = false
		if type(module.zonename) == "string" and module.zonename == GetRealZoneText() then
			isInZone = true
		elseif type(module.zonename) == "table" then
			for _, v in pairs(module.zonename) do
				if v == GetRealZoneText() then
					isInZone = true
					break
				end
			end
		end

		if isInZone then self:EnableModule(moduleName, true) end
	elseif module and sync == "EnableExternal" then
		if module.zonename == GetRealZoneText() then
			self:EnableModule(moduleName, true)
		end
	elseif sync == "RebootModule" and moduleName then
		if nick ~= UnitName("player") then
			self:Print(string.format(L["%s has requested forced reboot for the %s module."], nick, moduleName))
		end
		self:TriggerEvent("BigWigs_RebootModule", moduleName)
	elseif module and sync == "EngageQuery" then
		-- a late joiner asks how long the fight has run
		if module.engaged and module.engageTime and nick ~= UnitName("player") then
			module:Sync("EngageElapsed " .. module.bossSync .. "#" .. string.format("%.1f", GetTime() - module.engageTime))
		end
	elseif module and sync == "EngageElapsed" then
		if module:IsBossModule() and not module.engaged and elapsed then
			module:CancelScheduledEvent(module:ToString().."_LateEngage")
			module:Engage(elapsed)
		end
	elseif module and sync == module:GetEngageSync() then
		if module:IsBossModule() then
			module:Engage()
		end
		--[[elseif module and sync == module:GetWipeSync() then
		if module:IsBossModule() and BigWigs:IsModuleActive(module) then
		self:TriggerEvent("BigWigs_RebootModule", moduleName)
		end]]
	elseif module and sync == module:GetBossDeathSync() then
		if module:IsBossModule() and BigWigs:IsModuleActive(module) then
			module:Victory()
		end
	end
end

function BigWigs:BigWigs_TargetSeen(mobname, unit)
	for name,module in self:IterateModules() do
		if module:IsBossModule() and self:ZoneIsTrigger(module, GetRealZoneText()) and self:MobIsTrigger(module, mobname)
			and (not module.VerifyEnable or module:VerifyEnable(unit)) then
			self:EnableModule(name)

			--[[if UnitExists(unit.."target") then
			-- if this is true the boss is apparantely already in combat!
			-- this situation can happen on bosses which spawn the same time they enter combat (Arlokk/Mandokir) or when a player without BigWigs engages the boss
			module:SendEngageSync()
			end]]
		end
	end
end

-------------------------------
--      	Utility		     --
-------------------------------

local battlegroundZones = { BZ["Warsong Gulch"], BZ["Arathi Basin"], BZ["Alterac Valley"] }
function BigWigs:InBattleground()
	local zone = GetRealZoneText()
	for _, z in pairs(battlegroundZones) do
		if z == zone then return true end
	end
	return false
end

-- A bar stops when the thing it tracks is gone. Leaving a zone turns off the boss modules that belong to it (their
-- bars, repeating timers and sync handlers with them) and stops the zone-bound bars of the plugins (zoneBars).
function BigWigs:ZoneCheck()
	local zone = GetRealZoneText()
	if not zone or zone == "" then return end -- not known yet during the loading screen
	for name, module in self:IterateModules() do
		if module:IsBossModule() then
			if not self:ZoneIsTrigger(module, zone) then
				if self:IsModuleActive(module) then
					module.leftFight = module.engaged
					self:DisableModule(name, true)
				end
			elseif module.leftFight then
				-- back in the zone of a fight you left: the wipe check ends it if the raid is out of combat
				module.leftFight = nil
				self:EnableModule(name, true)
				module:CheckForWipe()
			end
		elseif module.zoneBars and BigWigsBars:StopZoneBars(module, zone) then
			module:CancelAllScheduledEvents() -- what would start those bars again, or announce them
		end
	end
end

-- true when this raid member is in your zone. Syncs reach the whole raid, so a bar about a fight or portal in another
-- zone must not start here. GetRaidRosterInfo: 1 name, 7 zone. Not in the roster or no zone known = true.
function BigWigs:InMyZone(nick)
	local player = UnitName("player")
	if not nick or nick == player then return true end
	nick = string.gsub(nick, "%-.*$", "")
	local mine, theirs
	for i = 1, BigWigsK5Compat:GetRaidCount() do
		local name, _, _, _, _, _, zone = GetRaidRosterInfo(i)
		if name == player then mine = zone elseif name == nick then theirs = zone end
	end
	return not theirs or theirs == "" or theirs == mine or theirs == GetRealZoneText()
end

function BigWigs:ZoneIsTrigger(module, zone)
	local t = module.zonename
	if type(t) == "string" then return zone == t
	elseif type(t) == "table" then
		for _,mzone in pairs(t) do if mzone == zone then return true end end
	end
end


function BigWigs:MobIsTrigger(module, name)
	local t = module.enabletrigger
	if type(t) == "string" then
		return name == t
	elseif type(t) == "table" then
		for _,mob in pairs(t) do
			if mob == name then
				return true
			end
		end
	end
end


function BigWigs:CreateLoDMenu()
	local zonelist = BigWigsLoD:GetZones()
	for k,v in pairs( zonelist ) do
		if type(v) ~= "table" then
			self:AddLoDMenu( k )
		else
			self:AddLoDMenu( L["Other"] )
		end
	end
end


function BigWigs:AddLoDMenu( zonename )
	local zone = nil
	if L:HasTranslation(zonename) then
		zone = L[zonename]
	else
		zone = L["Other"]
	end
	if zone then
		if BZ:HasReverseTranslation(zonename) and L:HasTranslation(BZ:GetReverseTranslation(zonename)) then
			zone = L[BZ:GetReverseTranslation(zonename)]
		elseif L:HasTranslation(zonename) then
			zone = L[zonename]
		end
		zone = string.gsub(zone, "[%s]", "") -- AceConsole keys must not contain spaces

		if not self.cmdtable.args[L["boss"]].args[zone] then
			self.cmdtable.args[L["boss"]].args[zone] = {
				type = "group",
				name = zonename,
				desc = string.format(L["Options for bosses in %s."], zonename),
				args = {}
			}
		end
		-- if zone == L["Other"] then
		-- local zones = BigWigsLoD:GetZones()
		-- zones = zones[L["Other"]]
		-- self.cmdtable.args[L["boss"]].args[zone].args[L["Load"]] = {
		-- type = "execute",
		-- name = L["Load All"],
		-- desc = string.format( L["Load all %s modules."], zonename ),
		-- order = 1,
		-- func = function()
		-- for z, v in pairs( zones ) do
		-- BigWigsLoD:LoadZone( z )
		-- if self.cmdtable.args[L["boss"]].args[z] and self.cmdtable.args[L["boss"]].args[z].args[L["Load"]] then
		-- self.cmdtable.args[L["boss"]].args[z].args[L["Load"]] = nil
		-- end
		-- end
		-- self.cmdtable.args[L["boss"]].args[zone] = nil
		-- end
		-- }
		-- else
		-- self.cmdtable.args[L["boss"]].args[zone].args[L["Load"]] = {
		-- type = "execute",
		-- name = L["Load All"],
		-- desc = string.format( L["Load all %s modules."], zonename ),
		-- order = 1,
		-- func = function()
		-- BigWigsLoD:LoadZone( zonename )
		-- self.cmdtable.args[L["boss"]].args[zone].args[L["Load"]] = nil
		-- end
		-- }
		-- end
	end
end
