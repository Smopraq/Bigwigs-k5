
BigWigsWorldBuffs = BigWigs:NewModule("WorldBuffs")
BigWigsWorldBuffs.revision = 20061
BigWigsWorldBuffs.external = true
BigWigsWorldBuffs.consoleCmd = "WorldBuffs"

--[[Triggers and timers (checked 2026-12-11 against vmangos/core sql migrations)
Timer = seconds from the trigger line to the buff cast in the server script.
Ony Horde: Runthak yell 9491 at 1 s, buff 22888 at 16 s = 15 s (20230616201152, script 1439202)
Ony Alliance: Mattingly yell 9496 at 12 s, buff at 20 s = 8 s (script 7496)
Nef Horde: Saurfang yell 9867 at 1 s, buff at 16 s = 15 s (script 1472002)
Nef Alliance: Afrasiabi yell 9870 at 3 s, buff at 20 s = 17 s (script 7782)
Rend: Thrall say 6013 at 3 s, buff 16609 at 15 s = 12 s (script 4974)
ZG: Molthor say 10474 at 22 s, buff 24425 at 51 s = 29 s (20220624163458, quest 8183)
]]--

--[[for testing
/script SendAddonMessage("BigWigs","onyBuff", "RAID", "Relar");
]]--

local L = AceLibrary("AceLocale-2.2"):new("BigWigsWorldBuffs")

L:RegisterTranslations("enUS", function() return {
	["WorldBuffs"] = true,
	["Options for the WorldBuffs module."] = true,
	["Toggle WorldBuffs bars on or off."] = true,
	["Bars"] = true,

	onyBuffTrigger = "brood mother * Onyxia * slain",
	onyBuffNpc = "Overlord Runthak",
	onyBuffBar = "Ony Buff",
	onyBuffAddonMsg = "onyBuff",
	allyOnyBuffTrigger = "dread lady * Onyxia * hangs",
	allyOnyBuffAddonMsg = "allyOnyBuff",

	rendBuffTrigger = "Rend Blackhand * fallen", --is a say
	rendBuffNpc = "Thrall",
	rendBuffBar = "Rend Buff",
	rendBuffAddonMsg = "rendBuff",
	
	nefBuffTrigger = "Nefarian is slain",
	nefBuffNpc = "High Overlord Saurfang",
	nefBuffBar = "Nef Buff",
	nefBuffAddonMsg = "nefBuff",
	allyNefBuffTrigger = "Lord of Blackrock is slain",
	allyNefBuffAddonMsg = "allyNefBuff",

	zgBuffTrigger = "Begin the ritual",
	zgBuffNpc = "Molthor",
	zgBuffBar = "ZG Buff",
	zgBuffAddonMsg = "zgBuff",
} end)

BigWigsWorldBuffs.defaultDB = {
	bars = true,
}

BigWigsWorldBuffs.consoleOptions = {
	type = "group",
	name = L["WorldBuffs"],
	desc = L["Options for the WorldBuffs module."],
	args = {
		[L["Bars"]] = {
			type = "toggle",
			name = L["Bars"],
			desc = L["Toggle WorldBuffs bars on or off."],
			get = function() return BigWigsWorldBuffs.db.profile.bars end,
			set = function(v)
				BigWigsWorldBuffs.db.profile.bars = v
			end,
		},
	}
}

local icon = {
	onyBuffIcon = "inv_misc_head_dragon_01",
	rendBuffIcon = "spell_arcane_teleportorgrimmar",
	nefBuffIcon = "inv_misc_head_dragon_01",
	zgBuffIcon = "ability_creature_poison_05",
}

local timer = {
	onyBuffTimer = 15,
	allyOnyBuffTimer = 8,
	rendBuffTimer = 12,
	nefBuffTimer = 15,
	allyNefBuffTimer = 17,
	zgBuffTimer = 29,
}

local color = {
	onyBuffColor = "Red",
	rendBuffColor = "Orange",
	nefBuffColor = "Black",
	zgBuffColor = "Green",
}

local onyBuffTime = 0
local rendBuffTime = 0
local nefBuffTime = 0
local zgBuffTime = 0

function BigWigsWorldBuffs:OnEnable()
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "Event")
	self:RegisterEvent("CHAT_MSG_MONSTER_SAY", "Event")
	self:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE", "Event")
	self:RegisterEvent("CHAT_MSG_ADDON", "AddonMsg")
end

function BigWigsWorldBuffs:OnSetup()

end

function BigWigsWorldBuffs:Event(msg)
	if BigWigs:Reads(msg, L["onyBuffTrigger"]) then
		BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "BATTLEGROUND")
	end
	if BigWigs:Reads(msg, L["allyOnyBuffTrigger"]) then
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "BATTLEGROUND")
	end
	if BigWigs:Reads(msg, L["allyNefBuffTrigger"]) then
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "BATTLEGROUND")
	end
	if BigWigs:Reads(msg, L["rendBuffTrigger"]) then
		BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "BATTLEGROUND")
	end
	if BigWigs:Reads(msg, L["nefBuffTrigger"]) then
		if UnitName("player") == "Relar" or UnitName("player") == "Zbanka" then
			DEFAULT_CHAT_FRAME:AddMessage("nefBuffTrigger found")
		end
		BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "BATTLEGROUND")
	end
	if BigWigs:Reads(msg, L["zgBuffTrigger"]) then
		if UnitName("player") == "Relar" or UnitName("player") == "Zbanka" then
			DEFAULT_CHAT_FRAME:AddMessage("zgBuffTrigger found")
		end
		BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "PARTY")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "RAID")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "GUILD")
		BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "BATTLEGROUND")
	end
end

function BigWigsWorldBuffs:BuffBar(text, time, icon, otherColor, color)
	if self.db.profile.bars then self:Bar(text, time, icon, otherColor, color) end
end

function BigWigsWorldBuffs:AddonMsg(prefix,text,target,author)
	if prefix == "BigWigs" then
		if string.find(text, L["onyBuffAddonMsg"]) then
			if GetTime() > onyBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," onyBuff", "BATTLEGROUND")
				self:BuffBar(L["onyBuffBar"], timer.onyBuffTimer, icon.onyBuffIcon, true, color.onyBuffColor)
				onyBuffTime = GetTime()
			end
		end
		-- "allyOnyBuff" and "allyNefBuff" do not contain "onyBuff" or "nefBuff" (case-sensitive find).
		if string.find(text, L["allyOnyBuffAddonMsg"]) then
			if GetTime() > onyBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyOnyBuff", "BATTLEGROUND")
				self:BuffBar(L["onyBuffBar"], timer.allyOnyBuffTimer, icon.onyBuffIcon, true, color.onyBuffColor)
				onyBuffTime = GetTime()
			end
		end
		if string.find(text, L["allyNefBuffAddonMsg"]) then
			if GetTime() > nefBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," allyNefBuff", "BATTLEGROUND")
				self:BuffBar(L["nefBuffBar"], timer.allyNefBuffTimer, icon.nefBuffIcon, true, color.nefBuffColor)
				nefBuffTime = GetTime()
			end
		end
		if string.find(text, L["rendBuffAddonMsg"]) then
			if GetTime() > rendBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," rendBuff", "BATTLEGROUND")
				self:BuffBar(L["rendBuffBar"], timer.rendBuffTimer, icon.rendBuffIcon, true, color.rendBuffColor)
				rendBuffTime = GetTime()
			end
		end
		if string.find(text, L["nefBuffAddonMsg"]) then
			if GetTime() > nefBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," nefBuff", "BATTLEGROUND")
				self:BuffBar(L["nefBuffBar"], timer.nefBuffTimer, icon.nefBuffIcon, true, color.nefBuffColor)
				nefBuffTime = GetTime()
			end
		end
		if string.find(text, L["zgBuffAddonMsg"]) then
			if GetTime() > zgBuffTime + 30 then
				BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "PARTY")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "RAID")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "GUILD")
				BigWigsK5Compat:SendAddonMessage("BigWigs"," zgBuff", "BATTLEGROUND")
				self:BuffBar(L["zgBuffBar"], timer.zgBuffTimer, icon.zgBuffIcon, true, color.zgBuffColor)
				zgBuffTime = GetTime()
			end
		end
	end
end
