
BigWigsBattlegrounds = BigWigs:NewModule("Battlegrounds")
BigWigsBattlegrounds.revision = 20057
BigWigsBattlegrounds.external = true
BigWigsBattlegrounds.consoleCmd = "Battlegrounds"

--[[ToDo
	WSG - 	Add EFC hp% (sync)
			powerUps respawn bars: done 2026-12-11 (see PowerUpEnable)

	AB - Confirm defending flag works
			victory/defeat bar: done 2026-12-11 ("The Alliance wins!" / "The Horde wins!", 120 s)
	AV - capture bars from the Herald yells (checked against a live yell, 8 November 2026)
]]--
--[[
/script landmarksQty = GetNumMapLandmarks();
/script DEFAULT_CHAT_FRAME:AddMessage("landmarksQty: "..landmarksQty );

/script a=1;
/script name, desc, typ, x, y = GetMapLandmarkInfo(a);
/script DEFAULT_CHAT_FRAME:AddMessage(a.." name: "..name);
/script DEFAULT_CHAT_FRAME:AddMessage(a.." desc: "..desc);
/script DEFAULT_CHAT_FRAME:AddMessage(a.." typ: "..typ);
/script DEFAULT_CHAT_FRAME:AddMessage(a.." x: "..x);
/script DEFAULT_CHAT_FRAME:AddMessage(a.." y: "..y);

typ:
Alterac Valley
	0 = Mines, no icon
	1 = Horde controlled mine
	2 = Alliance controlled mine
	3 = Horde graveyard attacked by Alliance
	4 = Towns (Booty Bay, Stonard, etc)
	5 = Destroyed tower
	6 = 
	7 = Uncontrolled Graveyard (Snowfall at start)
	8 = Horde tower attacked by Alliance
	9 = Horde controlled tower
	10 = Alliance controlled tower
	11 = Alliance tower attacked by Horde
	12 = Horde controlled graveyard
	13 = Alliance graveyard attacked by Horde
	14 = Alliance controlled graveyard
	15 = Garrisons/Caverns, no icon
Arathi Basin
	16 - Gold Mine - Uncontrolled
	17 - Gold Mine .. in conflict (Alliance capturing)
	18 - Gold Mine - Alliance controlled
	19 = Gold Mine .. in conflict (Horde capturing)
	20 = Gold Mine - Horde Controlled
	21 = Lumber Mill - Uncontrolled
	22 = Lumber Mill .. in conflict (Alliance capturing)
	23 = Lumber Mill - Alliance controlled
	24 = Lumber Mill .. in conflict (Horde capturing)
	25 = Lumber Mill - Horde Controlled
	26 = Blacksmith - Uncontrolled
	27 = Blacksmith .. in conflict (Alliance capturing)
	28 = Blacksmith - Alliance controlled
	29 = Blacksmith .. in conflict (Horde capturing)
	30 = Blacksmith - Horde controlled
	31 = Farm - Uncontrolled
	32 = Farm .. in conflict (Alliance capturing)
	33 = Farm - Alliance controlled
	34 = Farm .. in conflict (Horde capturing)
	35 = Farm - Horde controlled
	36 = Stables - Uncontrolled
	37 = Stables .. in conflict (Alliance capturing)
	38 = Stables - Alliance controlled
	39 = Stables .. in conflict (Horde capturing)
	40 = Stables - Horde controlled
--]]

local L = AceLibrary("AceLocale-2.2"):new("BigWigsBattlegrounds")

L:RegisterTranslations("enUS", function() return {
	["Battlegrounds"] = true,
	["Options for the Battlegrounds module."] = true,
	["Toggle Battlegrounds bars on or off."] = true,
	["Bars"] = true,
	
	["Resurrection"] = true,
	["Toggle Battlegrounds Resurrection bars on or off."] = true,

	-- Options page (Gui/ConfigWindow.lua page "Battlegrounds")
	["General"] = true,
	["Battleground bars"] = true,
	["Show timer bars in battlegrounds. Turning this off hides every battleground bar below."] = true,
	["Horde bar color"] = true,
	["Color of Horde flag carrier and base capture bars."] = true,
	["Alliance bar color"] = true,
	["Color of Alliance flag carrier and base capture bars."] = true,
	["Show test bars"] = true,
	["Start a set of sample battleground bars on your screen. Nothing is sent to anyone."] = true,
	["Battle start"] = true,
	["Battle begins"] = true,
	["Countdown bar to the start of the battle, from the 30 seconds warning."] = true,
	["Warsong Gulch"] = true,
	["Flag carrier"] = true,
	["Bar with the name of each flag carrier while they hold the flag."] = true,
	["Flag respawn"] = true,
	["Bar until both flags respawn after a capture."] = true,
	["Graveyard resurrection"] = true,
	["Bar until the next spirit healer resurrection wave."] = true,
	["Arathi Basin"] = true,
	["Base capture"] = true,
	["Bar until an assaulted or claimed base is captured."] = true,
	["Bar until the next spirit healer resurrection wave at each base you hold."] = true,
	["Victory and defeat"] = true,
	["Bar until the battle ends once the winner is decided."] = true,
	["Dropped flag return"] = true,
	["Power-up respawn"] = true,
	["Bar until a used Speed, Restoration or Berserking power-up respawns, with the name of the player who took it."] = true,
	wsgSpeedBar = "Speed: ",
	wsgRestorationBar = "Restoration: ",
	wsgBerserkingBar = "Berserking: ",
	["Bar until a dropped flag returns to its base."] = true,
	["Queue invitation"] = true,
	["Bar until a battleground invitation expires and you are removed from the queue."] = true,
	["Alterac Valley"] = true,
	["Graveyard and tower capture"] = true,
	["Bar until an assaulted graveyard is captured or an assaulted tower is destroyed."] = true,
	["Bar until the spirit healer you are waiting at resurrects you."] = true,
	["Mine reset"] = true,
	["Bar until a captured mine goes back to neutral."] = true,
	
	--Outside
	clickTimeBar = "Enter ",
	
	--All BG
	gameStartTrigger = "30 seconds",
	gameStartBar = "Game Start",
	
	--WSG
	wsgFlagCapTrigger = "captured",
	wsgFlagSpawnBar = "Flags spawn",
	
	wsgHordeFcTrigger = "The Alliance Flag was picked up by (.+)!",
	wsgHordeFcDropTrigger = "The Alliance Flag was dropped by (.+)!",
	wsgHordeFcBar = "Horde FC ",
	
	wsgAllianceFcTrigger = "The Horde flag was picked up by (.+)!",
	wsgAllianceFcDropTrigger = "The Horde flag was dropped by (.+)!",
	wsgAllianceFcBar = "Alliance FC ",

	wsgAllianceFlagReturnBar = "Alliance flag returns",
	wsgHordeFlagReturnBar = "Horde flag returns",

	wsgResBar = "Resurrection",
	
	--AB
		--Cap
	abFarmCapHordeTrigger = "claims the farm! If left unchallenged, the Horde will",
	abBlacksmithCapHordeTrigger = "claims the blacksmith! If left unchallenged, the Horde will",
	abGoldMineCapHordeTrigger = "claims the mine! If left unchallenged, the Horde will",
	abLumberMillCapHordeTrigger = "claims the lumber mill! If left unchallenged, the Horde will",
	abStablesCapHordeTrigger = "claims the stables! If left unchallenged, the Horde will",
	
	abFarmCapAllianceTrigger = "claims the farm! If left unchallenged, the Alliance will",
	abBlacksmithCapAllianceTrigger = "claims the blacksmith! If left unchallenged, the Alliance will",
	abGoldMineCapAllianceTrigger = "claims the mine! If left unchallenged, the Alliance will",
	abLumberMillCapAllianceTrigger = "claims the lumber mill! If left unchallenged, the Alliance will",
	abStablesCapAllianceTrigger = "claims the stables! If left unchallenged, the Alliance will",
		--Defend
	abFarmSaveTrigger = "has defended the farm",
	abBlacksmithSaveTrigger = "has defended the blacksmith",
	abGoldMineSaveTrigger = "has defended the mine",
	abLumberMillSaveTrigger = "has defended the lumber mill",
	abStablesSaveTrigger = "has defended the stables",
	
	abFarmCapHordeBar = "Farm Horde Cap",
	abBlacksmithCapHordeBar = "Blacksmith Horde Cap",
	abGoldMineCapHordeBar = "Gold Mine Horde Cap",
	abLumberMillCapHordeBar = "Lumber Mill Horde Cap",
	abStablesCapHordeBar = "Stables Horde Cap",
		--Assault
	abFarmAssaultTrigger = "(.+) has assaulted the farm",
	abBlacksmithAssaultTrigger = "(.+) has assaulted the blacksmith",
	abGoldMineAssaultTrigger = "(.+) has assaulted the mine",
	abLumberMillAssaultTrigger = "(.+) has assaulted the lumber mill",
	abStablesAssaultTrigger = "(.+) has assaulted the stables",
		--Bars
	abFarmCapHordeBar = "Farm Horde Cap",
	abBlacksmithCapHordeBar = "Blacksmith Horde Cap",
	abGoldMineCapHordeBar = "Gold Mine Horde Cap",
	abLumberMillCapHordeBar = "Lumber Mill Horde Cap",
	abStablesCapHordeBar = "Stables Horde Cap",
	
	abFarmCapAllianceBar = "Farm Alliance Cap",
	abBlacksmithCapAllianceBar = "Blacksmith Alliance Cap",
	abGoldMineCapAllianceBar = "Gold Mine Alliance Cap",
	abLumberMillCapAllianceBar = "Lumber Mill Alliance Cap",
	abStablesCapAllianceBar = "Stables Alliance Cap",
	
	-- Winner text: broadcast_text 10633/10634, CHAT_MSG_BG_SYSTEM_NEUTRAL (vmangos BattleGround.cpp
	-- EndBattleGround; cmangos mangos_string 600/601 "The Alliance wins!" / "The Horde wins!").
	abAllianceWinsTrigger = "The Alliance wins!",
	abHordeWinsTrigger = "The Horde wins!",
	abVictoryEndTimerBar = "Victory",
	abDefeatEndTimerBar = "Defeat",
	
	abFarmResBar = "Fm Resurrect",
	abBlacksmithResBar = "Bs Resurrect",
	abGoldMineResBar = "Gm Resurrect",
	abStablesResBar = "St Resurrect",
	abLumberMillResBar = "Lm Resurrect",

	--AV (Herald yells, same text as cmangos mangos_string 759-764: one space after "attack!")
	avAttackTrigger = "^(.-) is under attack! +If left unchecked, the (%a+) will %a+ it!",
	avTakenTrigger = "^(.-) was taken by the (%a+)!",
	avDestroyedTrigger = "^(.-) was destroyed by the (%a+)!",
	avMineTrigger = "^The (%a+) has taken the (.-)!",
	avResBar = "Resurrection",
	
	--[[AV
	Galv dead
	Bitch dead
	summons
	Coldtooth Mine
	Irondeep Mine
	
	Ivus the Forest Lord
	Lokholar the Icelord
	avAidStationHordeCapTrigger = "Hello World",
	avStormpikeGyHordeCapTrigger = "Hello World",
	avStonehearthGyHordeCapTrigger = "Hello World",
	avSnowfallGyHordeCapTrigger = "Hello World",
	avIcebloodGyHordeCapTrigger = "Hello World",
	avReliefHutHordeCapTrigger = "Hello World",
	
	avAidStationAllianceCapTrigger = "Hello World",
	avStormpikeGyAllianceCapTrigger = "Hello World",
	avStonehearthGyAllianceCapTrigger = "Hello World",
	avSnowfallGyAllianceCapTrigger = "Hello World",
	avIcebloodGyAllianceCapTrigger = "Hello World",
	avReliefHutAllianceCapTrigger = "Hello World",
	
	avGyCapBar = " Gy Cap",
	
	avIcebloodTowerHordeSaveTrigger = "Hello World",
	avTowerpointHordeSaveTrigger = "Hello World",
	avWestFrostwolfTowerHordeSaveTrigger = "Hello World",
	avEastFrostwolfTowerHordeSaveTrigger = "Hello World",
	avIcewingBunkerHordeCapTrigger = "Hello World",
	avStonehearthBunkerHordeCapTrigger = "Hello World",
	avDunBaldarSouthBunkerHordeCapTrigger = "Hello World",
	avDunBaldarNorthBunkerHordeCapTrigger = "Hello World",
	
	avIcebloodTowerAllianceCapTrigger = "Hello World",
	avTowerpointAllianceCapTrigger = "Hello World",
	avWestFrostwolfTowerAllianceCapTrigger = "Hello World",
	avEastFrostwolfTowerAllianceCapTrigger = "Hello World",
	avIcewingBunkerAllianceSaveTrigger = "Hello World",
	avStonehearthBunkerAllianceSaveTrigger = "Hello World",
	avDunBaldarSouthBunkerAllianceSaveTrigger = "Hello World",
	avDunBaldarNorthBunkerAllianceSaveTrigger = "Hello World",

	avTowerCapBar = " Tower Cap",
	]]--
} end)

BigWigsBattlegrounds.defaultDB = {
	bars = true,
	start = true,
	wsgFc = true,
	wsgFlagSpawn = true,
	wsgRes = true,
	abCap = true,
	abRes = true,
	abEnd = true,
	wsgFlagDrop = true,
	wsgPowerUp = true,
	queuePop = true,
	avCap = true,
	avRes = true,
	avMine = true,
	hordeColor = "ff0000",
	allianceColor = "0000ff",
}

local PaintChips = AceLibrary("PaintChips-2.0")

-- Battleground state. All of it belongs to one battleground and is cleared when the player
-- leaves it (BigWigsBattlegrounds:ZoneCheck below).
local currentBg -- GetRealZoneText() of the battleground the state belongs to, nil outside one
local bgBars = {} -- texts of the bars started for that battleground (the queue bars are not in it)
local hordeFc, allianceFc -- current flag carriers in Warsong Gulch
-- Resurrection wave syncs: 1 once this client sends the wave sync itself, then syncs from
-- others are ignored.
local wsgResTimerScheduled = 0
local abFarmResTimerScheduled, abBlacksmithResTimerScheduled, abGoldMineResTimerScheduled = 0, 0, 0
local abLumberMillResTimerScheduled, abStablesResTimerScheduled = 0, 0
-- Every repeating or delayed event this module schedules.
local bgEvents = {
	"wsgResTimerStart",
	"abFarmResDelayedTimerStart", "abFarmResTimerStart",
	"abBlacksmithResDelayedTimerStart", "abBlacksmithResTimerStart",
	"abGoldMineResDelayedTimerStart", "abGoldMineResTimerStart",
	"abLumberMillResDelayedTimerStart", "abLumberMillResTimerStart",
	"abStablesResDelayedTimerStart", "abStablesResTimerStart",
}

local function BarsOff()
	return not BigWigsBattlegrounds.db.profile.bars
end

local function ToggleOption(key, name, desc, order)
	return {
		type = "toggle",
		name = L[name],
		desc = L[desc],
		order = order,
		disabled = BarsOff,
		get = function() return BigWigsBattlegrounds.db.profile[key] end,
		set = function(v) BigWigsBattlegrounds.db.profile[key] = v end,
	}
end

local function ColorOption(key, name, desc, order)
	return {
		type = "color",
		name = L[name],
		desc = L[desc],
		order = order,
		disabled = BarsOff,
		get = function()
			local hex = BigWigsBattlegrounds.db.profile[key]
			PaintChips:RegisterHex(hex)
			local _, r, g, b = PaintChips:GetRGBPercent(hex)
			return r, g, b
		end,
		set = function(r, g, b)
			local hex = string.format("%02x%02x%02x", r*255, g*255, b*255)
			PaintChips:RegisterHex(hex)
			BigWigsBattlegrounds.db.profile[key] = hex
		end,
	}
end

BigWigsBattlegrounds.consoleOptions = {
	type = "group",
	name = L["Battlegrounds"],
	desc = L["Options for the Battlegrounds module."],
	args = {
		generalHeader = {type = "header", name = L["General"], order = 1},
		bars = {
			type = "toggle",
			name = L["Battleground bars"],
			desc = L["Show timer bars in battlegrounds. Turning this off hides every battleground bar below."],
			order = 2,
			get = function() return BigWigsBattlegrounds.db.profile.bars end,
			set = function(v) BigWigsBattlegrounds.db.profile.bars = v end,
		},
		hordeColor = ColorOption("hordeColor", "Horde bar color", "Color of Horde flag carrier and base capture bars.", 3),
		allianceColor = ColorOption("allianceColor", "Alliance bar color", "Color of Alliance flag carrier and base capture bars.", 4),
		test = {
			type = "execute",
			name = L["Show test bars"],
			desc = L["Start a set of sample battleground bars on your screen. Nothing is sent to anyone."],
			order = 5,
			func = function() BigWigsBattlegrounds:TestBars() end,
		},
		startHeader = {type = "header", name = L["Battle start"], order = 10},
		start = ToggleOption("start", "Battle begins", "Countdown bar to the start of the battle, from the 30 seconds warning.", 11),
		queuePop = ToggleOption("queuePop", "Queue invitation", "Bar until a battleground invitation expires and you are removed from the queue.", 12),
		wsgHeader = {type = "header", name = L["Warsong Gulch"], order = 20},
		wsgFc = ToggleOption("wsgFc", "Flag carrier", "Bar with the name of each flag carrier while they hold the flag.", 21),
		wsgFlagSpawn = ToggleOption("wsgFlagSpawn", "Flag respawn", "Bar until both flags respawn after a capture.", 22),
		wsgRes = ToggleOption("wsgRes", "Graveyard resurrection", "Bar until the next spirit healer resurrection wave.", 23),
		wsgFlagDrop = ToggleOption("wsgFlagDrop", "Dropped flag return", "Bar until a dropped flag returns to its base.", 24),
		wsgPowerUp = ToggleOption("wsgPowerUp", "Power-up respawn", "Bar until a used Speed, Restoration or Berserking power-up respawns, with the name of the player who took it.", 25),
		abHeader = {type = "header", name = L["Arathi Basin"], order = 30},
		abCap = ToggleOption("abCap", "Base capture", "Bar until an assaulted or claimed base is captured.", 31),
		abRes = ToggleOption("abRes", "Graveyard resurrection", "Bar until the next spirit healer resurrection wave at each base you hold.", 32),
		abEnd = ToggleOption("abEnd", "Victory and defeat", "Bar until the battle ends once the winner is decided.", 33),
		avHeader = {type = "header", name = L["Alterac Valley"], order = 40},
		avCap = ToggleOption("avCap", "Graveyard and tower capture", "Bar until an assaulted graveyard is captured or an assaulted tower is destroyed.", 41),
		avRes = ToggleOption("avRes", "Graveyard resurrection", "Bar until the spirit healer you are waiting at resurrects you.", 42),
		avMine = ToggleOption("avMine", "Mine reset", "Bar until a captured mine goes back to neutral.", 43),
	}
}

local icon = {
	clickTimeIcon = "inv_misc_pocketwatch_01",
	gameStartIcon = "inv_misc_pocketwatch_01",
	resIcon = "spell_holy_resurrection",

	--WSG
	wsgHordeFcIcon = "inv_bannerpvp_01",
	wsgAllianceFcIcon = "inv_bannerpvp_02",
	
	--AB
	abFlagCapHordeIcon = "inv_bannerpvp_01",
	abFlagCapAllianceIcon = "inv_bannerpvp_02",
	abEndTimerIcon = "inv_misc_pocketwatch_01",

	--AV
	avCapHordeIcon = "inv_bannerpvp_01",
	avCapAllianceIcon = "inv_bannerpvp_02",
	avMineIcon = "inv_pick_02",
}

local timer = {
	gameStartTimer = 30,
	resTimer = 30,
	
	--WSG
	wsgFlagSpawnTimer = 23, -- BG_WS_FLAG_RESPAWN_TIME (vmangos, cmangos-classic)
	wsgFlagDropTimer = 10, -- BG_WS_FLAG_DROP_TIME (vmangos, cmangos-classic)
	wsgFcTimer = 3600,

	--AB
	abFlagCapTimer = 60,
	abEndTimer = 120, -- TIME_TO_AUTOREMOVE 120000 ms (vmangos BattleGroundDefines.h, cmangos BattleGround.h)

	--AV
	avCapTimer = 300, -- BG_AV_CAPTIME (vmangos 300 s, cmangos 240 s; L chose 300 on 2026-12-11)
	avMineTimer = 1200, -- BG_AV_MINE_RECLAIM_TIMER, 20 min (vmangos, cmangos-classic; both mark the value "TODO: get the right value")
}

local color = {
	hordeColor = "PvPHorde", -- replaced by the color chosen in the options (FactionColor below)
	allianceColor = "PvPAlliance",
	
	resColor = "White",
	
	abVictoryColor = "White",
	abDefeatColor = "Black",
}

-- True when the master switch and the switch of this bar kind (a key of the defaults) are on.
-- kind nil = master switch only.
local function PvPBarOn(kind)
	local p = BigWigsBattlegrounds.db.profile
	if not p.bars then return false end
	if kind and not p[kind] then return false end
	return true
end

local function FactionColor(c)
	local p = BigWigsBattlegrounds.db.profile
	if c == color.hordeColor then return p.hordeColor end
	if c == color.allianceColor then return p.allianceColor end
	return c
end

function BigWigsBattlegrounds:PvPBar(kind, text, time, icon, otherc, c1)
	if not PvPBarOn(kind) then return end
	if kind ~= "queuePop" then bgBars[text] = true end
	-- The flag carrier bars pass the faction color as 4th argument; Plugins/Bars.lua only uses a
	-- color when the 4th argument is true, so move it to c1.
	if otherc == color.hordeColor or otherc == color.allianceColor then
		c1 = otherc
		otherc = true
	end
	self:Bar(text, time, icon, otherc, FactionColor(c1))
end

-- Sample bars for the options page. Local only: no sync, no chat.
function BigWigsBattlegrounds:TestBars()
	local p = self.db.profile
	PaintChips:RegisterHex(p.hordeColor)
	PaintChips:RegisterHex(p.allianceColor)
	self:Bar("Test: " .. L["gameStartBar"], timer.gameStartTimer, icon.gameStartIcon)
	self:Bar("Test: " .. L["wsgHordeFcBar"] .. "Name", 45, icon.wsgHordeFcIcon, true, p.hordeColor)
	self:Bar("Test: " .. L["wsgAllianceFcBar"] .. "Name", 45, icon.wsgAllianceFcIcon, true, p.allianceColor)
	self:Bar("Test: " .. L["wsgFlagSpawnBar"], timer.wsgFlagSpawnTimer, icon.gameStartIcon, true, "Black")
	self:Bar("Test: " .. L["abFarmCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, p.hordeColor)
	self:Bar("Test: " .. L["abStablesCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, p.allianceColor)
	self:Bar("Test: " .. L["wsgResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:Bar("Test: " .. L["wsgSpeedBar"] .. "Name", 150, "inv_enchant_essencenetherlarge", true, "White")
	self:Bar("Test: " .. L["abVictoryEndTimerBar"], timer.abEndTimer, icon.abEndTimerIcon, true, color.abVictoryColor)
end

function BigWigsBattlegrounds:OnEnable()
	local p = self.db.profile
	-- Carry over the old single "Resurrection" switch (saved as res) once.
	if p.res == false and not p.resMigrated then
		p.wsgRes = false
		p.abRes = false
	end
	p.resMigrated = true
	PaintChips:RegisterHex(p.hordeColor)
	PaintChips:RegisterHex(p.allianceColor)

	self:RegisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL", "Event")
	self:RegisterEvent("CHAT_MSG_BG_SYSTEM_ALLIANCE", "Event")
	self:RegisterEvent("CHAT_MSG_BG_SYSTEM_HORDE", "Event")
	
	self:RegisterEvent("CHAT_MSG_ADDON", "AddonMsg")
	
	self:RegisterEvent("CHAT_MSG_MONSTER_YELL", "AvYell")
	self:RegisterEvent("AREA_SPIRIT_HEALER_IN_RANGE", "AvResStart")
	self:RegisterEvent("AREA_SPIRIT_HEALER_OUT_OF_RANGE", "AvResStop")
	self:RegisterEvent("UPDATE_BATTLEFIELD_STATUS", "BattlefieldStatus")
	self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "ZoneCheck")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "ZoneCheck")
	self:PowerUpEnable()
	--self:RegisterEvent("UPDATE_WORLD_STATES", "WorldStates")
	self:ZoneCheck()
end

function BigWigsBattlegrounds:OnDisable()
	self:PowerUpDisable()
	self:ResetBattleground()
	currentBg = nil
end

function BigWigsBattlegrounds:OnSetup()

end

function BigWigsBattlegrounds:WorldStates(msg)
	
end

-- Queue invitation bar. GetBattlefieldPortExpiration returns milliseconds on 1.12.1
-- (FrameXML BattlefieldFrame.lua:150 divides by 1000) and seconds on 1.14.2
-- (interface_vanilla framexml minimap.lua:497). MAX_BATTLEFIELD_QUEUES = 3 on both clients.
local queueBars = {}

function BigWigsBattlegrounds:BattlefieldStatus()
	for i = 1, (MAX_BATTLEFIELD_QUEUES or 3) do
		local status, mapName = GetBattlefieldStatus(i)
		local old = queueBars[i]
		if status == "confirm" and mapName then
			local bar = L["clickTimeBar"] .. mapName
			if old ~= bar then
				if old then self:RemoveBar(old) end
				local left = GetBattlefieldPortExpiration(i)
				if left and BigWigsK5Compat.isVanilla then left = left / 1000 end
				if left and left > 0 then
					self:PvPBar("queuePop", bar, left, icon.clickTimeIcon)
					queueBars[i] = bar
				end
			end
		elseif old then
			self:RemoveBar(old)
			queueBars[i] = nil
		end
	end
end

-- Alterac Valley graveyard and tower assaults (zone yells, CHAT_MSG_MONSTER_YELL).
local function AvNode(name)
	local _, _, rest = string.find(name, "^The (.+)$")
	return rest or name
end

function BigWigsBattlegrounds:AvYell(msg)
	if not msg or GetZoneText() ~= "Alterac Valley" then return end
	local _, _, node, faction = string.find(msg, L["avAttackTrigger"])
	if node then
		node = AvNode(node)
		if faction == "Horde" then
			self:PvPBar("avCap", node, timer.avCapTimer, icon.avCapHordeIcon, true, color.hordeColor)
		else
			self:PvPBar("avCap", node, timer.avCapTimer, icon.avCapAllianceIcon, true, color.allianceColor)
		end
		return
	end
	_, _, node = string.find(msg, L["avTakenTrigger"])
	if not node then
		_, _, node = string.find(msg, L["avDestroyedTrigger"])
	end
	if node then
		self:RemoveBar(AvNode(node))
		return
	end
	-- A mine taken by the other side restarts the bar of the same name.
	local mine
	_, _, faction, mine = string.find(msg, L["avMineTrigger"])
	if mine then
		self:PvPBar("avMine", mine, timer.avMineTimer, icon.avMineIcon, true, faction == "Horde" and color.hordeColor or color.allianceColor)
	end
end

-- Alterac Valley resurrection. Every spirit healer runs its own 30 s wave, so the server's own time
-- for the healer you wait at is used: GetAreaSpiritHealerTime, in seconds, is what the game's
-- "Resurrection in" popup shows on this event (1.12.1 FrameXML StaticPopup.lua:1211-1217 and
-- UIParent.lua:429, 1.14.2 staticpopup.lua:3014-3020 and interface_vanilla uiparent.lua:949).
function BigWigsBattlegrounds:AvResStart()
	if GetZoneText() ~= "Alterac Valley" then return end
	local left = GetAreaSpiritHealerTime()
	if left and left > 0 then
		self:PvPBar("avRes", L["avResBar"], left, icon.resIcon, true, color.resColor)
	end
end

function BigWigsBattlegrounds:AvResStop()
	if GetZoneText() ~= "Alterac Valley" then return end
	self:RemoveBar(L["avResBar"])
end

-- Warsong Gulch power-up respawn bars.
-- Objects and spells: 179871 Speed Buff = spell 23451, 179904 Food Buff = 23493 (aura name
-- "Restoration"), 179905 Berserk Buff = 23505 (gameobject_template data3; vmangos migration
-- 20171229022458 sets 179905 to 23505). Respawn 150/20/120 s (vmangos migration 20221210194950).
-- The aura names are shared with other spells (1.12.1 Spell.dbc): Speed = Swiftness Potion 2379
-- (15 s) and Nifty Stopwatch 14530 (10 s); Restoration = Restorative Potion 11359 (30 s);
-- Berserking = troll racial (10 s). So the name alone never starts a bar:
-- 1.14.2: the combat log hands addons spell id 0, so it gives the name only; the spell id of the buff
--   (UnitBuff 10th value, as LibHealComm-4.0 reads it) is checked on the player who gained it instead.
-- 1.12.1: the buff icon is checked on the player who gained it (player, raid, party, target,
--   mouseover or a raid member's target). Icons in 1.12.1 SpellIcon.dbc: 23451
--   INV_Enchant_EssenceNetherLarge, 23493 INV_Misc_Fork&Knife, 23505 Spell_Nature_BloodLust; the
--   colliding spells use other icons. On both clients, when the player cannot be found, Restoration (10 s) and
--   Berserking (60 s) are still confirmed when the buff fades after exactly its own duration, which
--   no colliding spell of that name has; the bar then starts with the time already passed taken off.
--   Speed has no such fallback (Nifty Stopwatch also lasts 10 s).
local powerUps = {
	{ id = 23451, name = "Speed", bar = "wsgSpeedBar", respawn = 150, duration = 10, icon = "inv_enchant_essencenetherlarge", fade = false },
	{ id = 23493, name = "Restoration", bar = "wsgRestorationBar", respawn = 20, duration = 10, icon = "inv_misc_fork&knife", fade = true },
	{ id = 23505, name = "Berserking", bar = "wsgBerserkingBar", respawn = 120, duration = 60, icon = "spell_nature_bloodlust", fade = true },
}
local powerUpByName = {}
for _, data in ipairs(powerUps) do
	powerUpByName[data.name] = data
end
local powerUpPending = {}
local powerUpFrame

local function InWsg()
	return GetZoneText() == "Warsong Gulch"
end

function BigWigsBattlegrounds:PowerUpBar(data, player, left)
	self:PvPBar("wsgPowerUp", L[data.bar] .. player, left, data.icon, true, "White")
end

-- unit id of a player name, or nil.
local function PowerUpUnit(name)
	if name == UnitName("player") then return "player" end
	local raid = BigWigsK5Compat:GetRaidCount()
	for i = 1, raid do
		if UnitName("raid" .. i) == name then return "raid" .. i end
	end
	for i = 1, 4 do
		if UnitName("party" .. i) == name then return "party" .. i end
	end
	if UnitName("target") == name then return "target" end
	if UnitName("mouseover") == name then return "mouseover" end
	for i = 1, raid do
		if UnitName("raid" .. i .. "target") == name then return "raid" .. i .. "target" end
	end
	return nil
end

-- true when the unit has this power-up's buff: 1.12.1 by its icon (UnitBuff returns the texture path),
-- 1.14.2 by its spell id (UnitBuff: 1 name, 10 spell id).
local function PowerUpHasBuff(unit, data)
	local i = 1
	if BigWigsK5Compat.isVanilla then
		local texture = UnitBuff(unit, i)
		while texture do
			if string.find(string.lower(texture), data.icon, 1, true) then return true end
			i = i + 1
			texture = UnitBuff(unit, i)
		end
	else
		local name, _, _, _, _, _, _, _, _, id = UnitBuff(unit, i)
		while name do
			if id == data.id then return true end
			i = i + 1
			name, _, _, _, _, _, _, _, _, id = UnitBuff(unit, i)
		end
	end
	return false
end

function BigWigsBattlegrounds:PowerUpGain(msg)
	if not msg or not InWsg() then return end
	local _, _, player, spell = string.find(msg, "^(.+) gains (.+)%.$")
	if not player then
		_, _, spell = string.find(msg, "^You gain (.+)%.$")
		player = UnitName("player")
	end
	self:PowerUpGained(player, spell)
end

function BigWigsBattlegrounds:PowerUpGained(player, spell)
	local data = spell and powerUpByName[spell]
	if not data then return end
	local unit = PowerUpUnit(player)
	if unit and PowerUpHasBuff(unit, data) then
		powerUpPending[player .. ":" .. spell] = nil
		self:PowerUpBar(data, player, data.respawn)
	elseif data.fade then
		powerUpPending[player .. ":" .. spell] = GetTime()
	end
end

function BigWigsBattlegrounds:PowerUpFade(msg)
	if not msg or not InWsg() then return end
	local _, _, spell, player = string.find(msg, "^(.+) fades from (.+)%.$")
	if not spell then return end
	if player == "you" then player = UnitName("player") end
	self:PowerUpGone(player, spell)
end

function BigWigsBattlegrounds:PowerUpGone(player, spell)
	local key = player .. ":" .. spell
	local started = powerUpPending[key]
	powerUpPending[key] = nil
	local data = powerUpByName[spell]
	if not started or not data then return end
	local passed = GetTime() - started
	if math.abs(passed - data.duration) <= 1.5 then
		self:PowerUpBar(data, player, data.respawn - passed)
	end
end

function BigWigsBattlegrounds:PowerUpEnable()
	powerUpPending = {}
	if BigWigsK5Compat.isVanilla then
		self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_BUFFS", "PowerUpGain")
		self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_BUFFS", "PowerUpGain")
		self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_BUFFS", "PowerUpGain")
		self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_HOSTILEPLAYER_BUFFS", "PowerUpGain")
		self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_SELF", "PowerUpFade")
		self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_PARTY", "PowerUpFade")
		self:RegisterEvent("CHAT_MSG_SPELL_AURA_GONE_OTHER", "PowerUpFade")
	elseif BigWigsK5Compat.hasCombatLog then
		if not powerUpFrame then
			powerUpFrame = CreateFrame("Frame")
			powerUpFrame:SetScript("OnEvent", function()
				if not InWsg() then return end
				local _, sub, _, _, _, _, _, _, dName, _, _, _, spell = CombatLogGetCurrentEventInfo()
				if not dName or not spell or not powerUpByName[spell] then return end
				local _, _, short = string.find(dName, "^([^%-]+)")
				if sub == "SPELL_AURA_APPLIED" then
					BigWigsBattlegrounds:PowerUpGained(short or dName, spell)
				elseif sub == "SPELL_AURA_REMOVED" then
					BigWigsBattlegrounds:PowerUpGone(short or dName, spell)
				end
			end)
		end
		powerUpFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
	end
end

function BigWigsBattlegrounds:PowerUpDisable()
	powerUpPending = {}
	if powerUpFrame then powerUpFrame:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
end

-- Stops every timer, bar and flag of the battleground. The queue invitation bars stay: an
-- invitation is still open after leaving a battleground (BattlefieldStatus keeps those).
function BigWigsBattlegrounds:ResetBattleground()
	for _, id in ipairs(bgEvents) do
		self:CancelScheduledEvent(id)
	end
	for text in pairs(bgBars) do
		self:RemoveBar(text)
	end
	bgBars = {}
	hordeFc, allianceFc = nil, nil
	wsgResTimerScheduled = 0
	abFarmResTimerScheduled, abBlacksmithResTimerScheduled, abGoldMineResTimerScheduled = 0, 0, 0
	abLumberMillResTimerScheduled, abStablesResTimerScheduled = 0, 0
	powerUpPending = {}
end

-- Leaving a battleground by any route (match end, /afk, hearthstone, portal, a move straight into
-- the next battleground) changes the zone. Both clients fire ZONE_CHANGED_NEW_AREA with the new
-- zone already set (the game's own zone banner reads GetZoneText there: 1.12.1 FrameXML
-- ZoneText.xml:88-98, 1.14.2 interface framexml zonetext.lua:78-86), and PLAYER_ENTERING_WORLD
-- after the loading screen. A logout clears everything anyway.
function BigWigsBattlegrounds:ZoneCheck()
	local zone = BigWigs:InBattleground() and GetRealZoneText() or nil
	if zone ~= currentBg then
		self:ResetBattleground()
		currentBg = zone
	end
end

function BigWigsBattlegrounds:Event(msg)
	if string.find(msg, L["gameStartTrigger"]) then
		self:PvPBar("start", L["gameStartBar"], timer.gameStartTimer, icon.gameStartIcon)
		if "Warsong Gulch" == GetZoneText() then
			self:ScheduleRepeatingEvent("wsgResTimerStart", self.BigWigs_Battlegrounds_WsgResTimerStart, 30, self)
		end
	end
	
	--WSG
		--Horde
	if string.find(msg, L["wsgHordeFcTrigger"]) then
		self:RemoveBar(L["wsgAllianceFlagReturnBar"])
		_,_,hordeFc,_ = string.find(msg, L["wsgHordeFcTrigger"])
		self:PvPBar("wsgFc", string.format(L["wsgHordeFcBar"] .. hordeFc), timer.wsgFcTimer, icon.wsgHordeFcIcon, color.hordeColor)
		self:SetCandyBarOnClick("BigWigsBar "..string.format(L["wsgHordeFcBar"] .. hordeFc), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, hordeFc)
	end
	if string.find(msg, L["wsgHordeFcDropTrigger"]) then
		self:PvPBar("wsgFlagDrop", L["wsgAllianceFlagReturnBar"], timer.wsgFlagDropTimer, icon.wsgAllianceFcIcon, true, color.allianceColor)
		if hordeFc ~= nil then
			self:RemoveBar(string.format(L["wsgHordeFcBar"] .. hordeFc))
		end
	end
		--Alliance
	if string.find(msg, L["wsgAllianceFcTrigger"]) then
		self:RemoveBar(L["wsgHordeFlagReturnBar"])
		_,_,allianceFc,_ = string.find(msg, L["wsgAllianceFcTrigger"])
		self:PvPBar("wsgFc", string.format(L["wsgAllianceFcBar"] .. allianceFc), timer.wsgFcTimer, icon.wsgAllianceFcIcon, color.allianceColor)
		self:SetCandyBarOnClick("BigWigsBar "..string.format(L["wsgAllianceFcBar"] .. allianceFc), function(name, button, extra) BigWigsK5Compat:TargetByName(extra) end, allianceFc)
	end
	if string.find(msg, L["wsgAllianceFcDropTrigger"]) then
		self:PvPBar("wsgFlagDrop", L["wsgHordeFlagReturnBar"], timer.wsgFlagDropTimer, icon.wsgHordeFcIcon, true, color.hordeColor)
		if allianceFc ~= nil then
			self:RemoveBar(string.format(L["wsgAllianceFcBar"] .. allianceFc))
		end
	end
		--Both
	if string.find(msg, L["wsgFlagCapTrigger"]) then
		if hordeFc ~= nil then
			self:RemoveBar(string.format(L["wsgHordeFcBar"] .. hordeFc))
		end
		if allianceFc ~= nil then
			self:RemoveBar(string.format(L["wsgAllianceFcBar"] .. allianceFc))
		end
		self:PvPBar("wsgFlagSpawn", L["wsgFlagSpawnBar"], timer.wsgFlagSpawnTimer, icon.gameStartIcon, true, "Black")
	end
	
	--AB
		--Horde
	if string.find(msg, L["abFarmCapHordeTrigger"]) then
		self:PvPBar("abCap", L["abFarmCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		self:ScheduleRepeatingEvent("abFarmResDelayedTimerStart", self.BigWigs_Battlegrounds_AbFarmResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abBlacksmithCapHordeTrigger"]) then
		self:PvPBar("abCap", L["abBlacksmithCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		self:ScheduleRepeatingEvent("abBlacksmithResDelayedTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abGoldMineCapHordeTrigger"]) then
		self:PvPBar("abCap", L["abGoldMineCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		self:ScheduleRepeatingEvent("abGoldMineResDelayedTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abLumberMillCapHordeTrigger"]) then
		self:PvPBar("abCap", L["abLumberMillCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		self:ScheduleRepeatingEvent("abLumberMillResDelayedTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abStablesCapHordeTrigger"]) then
		self:PvPBar("abCap", L["abStablesCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		self:ScheduleRepeatingEvent("abStablesResDelayedTimerStart", self.BigWigs_Battlegrounds_AbStablesResDelayedTimerStart, 62, self)
	end
		--Alliance
	if string.find(msg, L["abFarmCapAllianceTrigger"]) then
		self:PvPBar("abCap", L["abFarmCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		self:ScheduleRepeatingEvent("abFarmResDelayedTimerStart", self.BigWigs_Battlegrounds_AbFarmResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abBlacksmithCapAllianceTrigger"]) then
		self:PvPBar("abCap", L["abBlacksmithCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		self:ScheduleRepeatingEvent("abBlacksmithResDelayedTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abGoldMineCapAllianceTrigger"]) then
		self:PvPBar("abCap", L["abGoldMineCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		self:ScheduleRepeatingEvent("abGoldMineResDelayedTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abLumberMillCapAllianceTrigger"]) then
		self:PvPBar("abCap", L["abLumberMillCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		self:ScheduleRepeatingEvent("abLumberMillResDelayedTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResDelayedTimerStart, 62, self)
	end
	if string.find(msg, L["abStablesCapAllianceTrigger"]) then
		self:PvPBar("abCap", L["abStablesCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		self:ScheduleRepeatingEvent("abStablesResDelayedTimerStart", self.BigWigs_Battlegrounds_AbStablesResDelayedTimerStart, 62, self)
	end
		--Both
			--Save
	if string.find(msg, L["abFarmSaveTrigger"]) then
		self:RemoveBar(L["abFarmCapHordeBar"])
		self:RemoveBar(L["abFarmCapAllianceBar"])
		self:CancelScheduledEvent("abFarmResDelayedTimerStart")
		self:CancelScheduledEvent("abFarmResTimerStart")
		self:RemoveBar(L["abFarmResBar"])
		self:ScheduleRepeatingEvent("abFarmResDelayedTimerStart", self.BigWigs_Battlegrounds_AbFarmResDelayedTimerStart, 2, self)
	end
	if string.find(msg, L["abBlacksmithSaveTrigger"]) then
		self:RemoveBar(L["abBlacksmithCapHordeBar"])
		self:RemoveBar(L["abBlacksmithCapAllianceBar"])
		self:CancelScheduledEvent("abBlacksmithResDelayedTimerStart")
		self:CancelScheduledEvent("abBlacksmithResTimerStart")
		self:RemoveBar(L["abBlacksmithResBar"])
		self:ScheduleRepeatingEvent("abBlacksmithResDelayedTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResDelayedTimerStart, 2, self)
	end
	if string.find(msg, L["abGoldMineSaveTrigger"]) then
		self:RemoveBar(L["abGoldMineCapHordeBar"])
		self:RemoveBar(L["abGoldMineCapAllianceBar"])
		self:CancelScheduledEvent("abGoldMineResDelayedTimerStart")
		self:CancelScheduledEvent("abGoldMineResTimerStart")
		self:RemoveBar(L["abGoldMineResBar"])
		self:ScheduleRepeatingEvent("abGoldMineResDelayedTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResDelayedTimerStart, 2, self)
	end
	if string.find(msg, L["abLumberMillSaveTrigger"]) then
		self:RemoveBar(L["abLumberMillCapHordeBar"])
		self:RemoveBar(L["abLumberMillCapAllianceBar"])
		self:CancelScheduledEvent("abLumberMillResDelayedTimerStart")
		self:CancelScheduledEvent("abLumberMillResTimerStart")
		self:RemoveBar(L["abLumberMillResBar"])
		self:ScheduleRepeatingEvent("abLumberMillResDelayedTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResDelayedTimerStart, 2, self)
	end
	if string.find(msg, L["abStablesSaveTrigger"]) then
		self:RemoveBar(L["abStablesCapHordeBar"])
		self:RemoveBar(L["abStablesCapAllianceBar"])
		self:CancelScheduledEvent("abStablesResDelayedTimerStart")
		self:CancelScheduledEvent("abStablesResTimerStart")
		self:RemoveBar(L["abStablesResBar"])
		self:ScheduleRepeatingEvent("abStablesResDelayedTimerStart", self.BigWigs_Battlegrounds_AbStablesResDelayedTimerStart, 2, self)
	end
			--Assault
	if string.find(msg, L["abFarmAssaultTrigger"]) then
		self:RemoveBar(L["abFarmCapHordeBar"])
		self:RemoveBar(L["abFarmCapAllianceBar"])
		self:CancelScheduledEvent("abFarmResDelayedTimerStart")
		self:CancelScheduledEvent("abFarmResTimerStart")
		self:RemoveBar(L["abFarmResBar"])
		self:ScheduleRepeatingEvent("abFarmResDelayedTimerStart", self.BigWigs_Battlegrounds_AbFarmResDelayedTimerStart, 62, self)
		
		local _,_,assaulter,_ = string.find(msg, L["abFarmAssaultTrigger"])
		local englishFaction, localizedFaction = UnitFactionGroup("player")
		local members = BigWigsK5Compat:GetRaidCount()
		sameFaction = false
		for i = 1,members do
			raidMember = UnitName("raid"..i);
			if raidMember == assaulter then
				sameFaction = true
			end
		end
		if sameFaction == true then
			assaulterFaction = englishFaction
		else
			if englishFaction == "Horde" then
				assaulterFaction = "Alliance"
			else
				assaulterFaction = "Horde"
			end
		end
		if assaulterFaction == "Horde" then
			self:PvPBar("abCap", L["abFarmCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		end
		if assaulterFaction == "Alliance" then
			self:PvPBar("abCap", L["abFarmCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		end
	end
	if string.find(msg, L["abBlacksmithAssaultTrigger"]) then
		self:RemoveBar(L["abBlacksmithCapHordeBar"])
		self:RemoveBar(L["abBlacksmithCapAllianceBar"])
		self:CancelScheduledEvent("abBlacksmithResDelayedTimerStart")
		self:CancelScheduledEvent("abBlacksmithResTimerStart")
		self:RemoveBar(L["abBlacksmithResBar"])
		self:ScheduleRepeatingEvent("abBlacksmithResDelayedTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResDelayedTimerStart, 62, self)
		
		local _,_,assaulter,_ = string.find(msg, L["abBlacksmithAssaultTrigger"])
		local englishFaction, localizedFaction = UnitFactionGroup("player")
		local members = BigWigsK5Compat:GetRaidCount()
		sameFaction = false
		for i = 1,members do
			raidMember = UnitName("raid"..i);
			if raidMember == assaulter then
				sameFaction = true
			end
		end
		if sameFaction == true then
			assaulterFaction = englishFaction
		else
			if englishFaction == "Horde" then
				assaulterFaction = "Alliance"
			else
				assaulterFaction = "Horde"
			end
		end
		if assaulterFaction == "Horde" then
			self:PvPBar("abCap", L["abBlacksmithCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		end
		if assaulterFaction == "Alliance" then
			self:PvPBar("abCap", L["abBlacksmithCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		end
	end
	if string.find(msg, L["abGoldMineAssaultTrigger"]) then
		self:RemoveBar(L["abGoldMineCapHordeBar"])
		self:RemoveBar(L["abGoldMineCapAllianceBar"])
		self:CancelScheduledEvent("abGoldMineResDelayedTimerStart")
		self:CancelScheduledEvent("abGoldMineResTimerStart")
		self:RemoveBar(L["abGoldMineResBar"])
		self:ScheduleRepeatingEvent("abGoldMineResDelayedTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResDelayedTimerStart, 62, self)

		local _,_,assaulter,_ = string.find(msg, L["abGoldMineAssaultTrigger"])
		local englishFaction, localizedFaction = UnitFactionGroup("player")
		local members = BigWigsK5Compat:GetRaidCount()
		sameFaction = false
		for i = 1,members do
			raidMember = UnitName("raid"..i);
			if raidMember == assaulter then
				sameFaction = true
			end
		end
		if sameFaction == true then
			assaulterFaction = englishFaction
		else
			if englishFaction == "Horde" then
				assaulterFaction = "Alliance"
			else
				assaulterFaction = "Horde"
			end
		end
		if assaulterFaction == "Horde" then
			self:PvPBar("abCap", L["abGoldMineCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		end
		if assaulterFaction == "Alliance" then
			self:PvPBar("abCap", L["abGoldMineCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		end
	end
	if string.find(msg, L["abLumberMillAssaultTrigger"]) then
		self:RemoveBar(L["abLumberMillCapHordeBar"])
		self:RemoveBar(L["abLumberMillCapAllianceBar"])
		self:CancelScheduledEvent("abLumberMillResDelayedTimerStart")
		self:CancelScheduledEvent("abLumberMillResTimerStart")
		self:RemoveBar(L["abLumberMillResBar"])
		self:ScheduleRepeatingEvent("abLumberMillResDelayedTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResDelayedTimerStart, 62, self)
		
		local _,_,assaulter,_ = string.find(msg, L["abLumberMillAssaultTrigger"])
		local englishFaction, localizedFaction = UnitFactionGroup("player")
		local members = BigWigsK5Compat:GetRaidCount()
		sameFaction = false
		for i = 1,members do
			raidMember = UnitName("raid"..i);
			if raidMember == assaulter then
				sameFaction = true
			end
		end
		if sameFaction == true then
			assaulterFaction = englishFaction
		else
			if englishFaction == "Horde" then
				assaulterFaction = "Alliance"
			else
				assaulterFaction = "Horde"
			end
		end
		if assaulterFaction == "Horde" then
			self:PvPBar("abCap", L["abLumberMillCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		end
		if assaulterFaction == "Alliance" then
			self:PvPBar("abCap", L["abLumberMillCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		end
	end
	if string.find(msg, L["abStablesAssaultTrigger"]) then
		self:RemoveBar(L["abStablesCapHordeBar"])
		self:RemoveBar(L["abStablesCapAllianceBar"])
		self:CancelScheduledEvent("abStablesResDelayedTimerStart")
		self:CancelScheduledEvent("abStablesResTimerStart")
		self:RemoveBar(L["abStablesResBar"])
		self:ScheduleRepeatingEvent("abStablesResDelayedTimerStart", self.BigWigs_Battlegrounds_AbStablesResDelayedTimerStart, 62, self)
		
		local _,_,assaulter,_ = string.find(msg, L["abStablesAssaultTrigger"])
		local englishFaction, localizedFaction = UnitFactionGroup("player")
		local members = BigWigsK5Compat:GetRaidCount()
		sameFaction = false
		for i = 1,members do
			raidMember = UnitName("raid"..i);
			if raidMember == assaulter then
				sameFaction = true
			end
		end
		if sameFaction == true then
			assaulterFaction = englishFaction
		else
			if englishFaction == "Horde" then
				assaulterFaction = "Alliance"
			else
				assaulterFaction = "Horde"
			end
		end
		if assaulterFaction == "Horde" then
			self:PvPBar("abCap", L["abStablesCapHordeBar"], timer.abFlagCapTimer, icon.abFlagCapHordeIcon, true, color.hordeColor)
		end
		if assaulterFaction == "Alliance" then
			self:PvPBar("abCap", L["abStablesCapAllianceBar"], timer.abFlagCapTimer, icon.abFlagCapAllianceIcon, true, color.allianceColor)
		end
	end
		--Time to victory/defeat
	if GetZoneText() == "Arathi Basin" then
		local winner
		if string.find(msg, L["abAllianceWinsTrigger"], 1, true) then winner = "Alliance"
		elseif string.find(msg, L["abHordeWinsTrigger"], 1, true) then winner = "Horde" end
		if winner then
			if winner == UnitFactionGroup("player") then
				self:PvPBar("abEnd", L["abVictoryEndTimerBar"], timer.abEndTimer, icon.abEndTimerIcon, true, color.abVictoryColor)
			else
				self:PvPBar("abEnd", L["abDefeatEndTimerBar"], timer.abEndTimer, icon.abEndTimerIcon, true, color.abDefeatColor)
			end
		end
	end

	--[[AV
	]]--
end

--WSG res
function BigWigsBattlegrounds:BigWigs_Battlegrounds_WsgResTimerStart()
	self:PvPBar("wsgRes", L["wsgResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	wsgResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","wsgResTimerStart", "BATTLEGROUND")
end

--AB res
	--Farm
function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbFarmResDelayedTimerStart()
	self:PvPBar("abRes", L["abFarmResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:ScheduleRepeatingEvent("abFarmResTimerStart", self.BigWigs_Battlegrounds_AbFarmResTimerStart, 30, self)
	self:CancelScheduledEvent("abFarmResDelayedTimerStart")
end

function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbFarmResTimerStart()
	self:PvPBar("abRes", L["abFarmResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	abFarmResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","abFarmResTimerStart", "BATTLEGROUND")
end

	--Blacksmith
function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbBlacksmithResDelayedTimerStart()
	self:PvPBar("abRes", L["abBlacksmithResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:ScheduleRepeatingEvent("abBlacksmithResTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResTimerStart, 30, self)
	self:CancelScheduledEvent("abBlacksmithResDelayedTimerStart")
end

function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbBlacksmithResTimerStart()
	self:PvPBar("abRes", L["abBlacksmithResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	abBlacksmithResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","abBlacksmithResTimerStart", "BATTLEGROUND")
end

	--GoldMine
function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbGoldMineResDelayedTimerStart()
	self:PvPBar("abRes", L["abGoldMineResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:ScheduleRepeatingEvent("abGoldMineResTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResTimerStart, 30, self)
	self:CancelScheduledEvent("abGoldMineResDelayedTimerStart")
end

function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbGoldMineResTimerStart()
	self:PvPBar("abRes", L["abGoldMineResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	abGoldMineResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","abGoldMineResTimerStart", "BATTLEGROUND")
end

	--LumberMill
function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbLumberMillResDelayedTimerStart()
	self:PvPBar("abRes", L["abLumberMillResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:ScheduleRepeatingEvent("abLumberMillResTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResTimerStart, 30, self)
	self:CancelScheduledEvent("abLumberMillResDelayedTimerStart")
end

function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbLumberMillResTimerStart()
	self:PvPBar("abRes", L["abLumberMillResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	abLumberMillResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","abLumberMillResTimerStart", "BATTLEGROUND")
end

	--Stables
function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbStablesResDelayedTimerStart()
	self:PvPBar("abRes", L["abStablesResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	self:ScheduleRepeatingEvent("abStablesResTimerStart", self.BigWigs_Battlegrounds_AbStablesResTimerStart, 30, self)
	self:CancelScheduledEvent("abStablesResDelayedTimerStart")
end

function BigWigsBattlegrounds:BigWigs_Battlegrounds_AbStablesResTimerStart()
	self:PvPBar("abRes", L["abStablesResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
	abStablesResTimerScheduled = 1
	BigWigsK5Compat:SendAddonMessage("BigWigs","abStablesResTimerStart", "BATTLEGROUND")
end

--AddonMsg aka BattlegroundSync
function BigWigsBattlegrounds:AddonMsg(prefix,text,target,author)
	-- A sync only counts in the battleground it belongs to: one that arrives after leaving
	-- (or after moving on to another battleground) must not start its timers again.
	if prefix ~= "BigWigs" or type(text) ~= "string" then return end
	if string.find(text, "^wsg") then
		if currentBg ~= "Warsong Gulch" then return end
	elseif string.find(text, "^ab") then
		if currentBg ~= "Arathi Basin" then return end
	end
	--WSG
	if prefix == "BigWigs" and text =="wsgResTimerStart" and wsgResTimerScheduled == 0 then
		self:PvPBar("wsgRes", L["wsgResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("wsgResTimerStart", self.BigWigs_Battlegrounds_WsgResTimerStart, 30, self)
	
	--AB
		--Farm
	elseif prefix == "BigWigs" and text =="abFarmResTimerStart" and abFarmResTimerScheduled == 0 then
		self:PvPBar("abRes", L["abFarmResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("abFarmResTimerStart", self.BigWigs_Battlegrounds_AbFarmResTimerStart, 30, self)
		--Blacksmith
	elseif prefix == "BigWigs" and text =="abBlacksmithResTimerStart" and abBlacksmithResTimerScheduled == 0 then
		self:PvPBar("abRes", L["abBlacksmithResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("abBlacksmithResTimerStart", self.BigWigs_Battlegrounds_AbBlacksmithResTimerStart, 30, self)
		--GoldMin
	elseif prefix == "BigWigs" and text =="abGoldMineResTimerStart" and abGoldMineResTimerScheduled == 0 then
		self:PvPBar("abRes", L["abGoldMineResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("abGoldMineResTimerStart", self.BigWigs_Battlegrounds_AbGoldMineResTimerStart, 30, self)
		--LumberMill
	elseif prefix == "BigWigs" and text =="abLumberMillResTimerStart" and abLumberMillResTimerScheduled == 0 then
		self:PvPBar("abRes", L["abLumberMillResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("abLumberMillResTimerStart", self.BigWigs_Battlegrounds_AbLumberMillResTimerStart, 30, self)
		--Stables
	elseif prefix == "BigWigs" and text =="abStablesResTimerStart" and abStablesResTimerScheduled == 0 then
		self:PvPBar("abRes", L["abStablesResBar"], timer.resTimer, icon.resIcon, true, color.resColor)
		self:ScheduleRepeatingEvent("abStablesResTimerStart", self.BigWigs_Battlegrounds_AbStablesResTimerStart, 30, self)
	
	--AV
	end
end
