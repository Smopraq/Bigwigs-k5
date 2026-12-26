-- Bigwigs-k5: the boss slot library of EnemyFramesKronos (its libs\BossSlot.lua, version 1). This is the selector.
-- A jimsproxy with the exact targeting mod puts any mob in one of the game's five boss slots, so an addon reaches
-- that exact mob as a unit ("boss1" to "boss5") without anybody targeting it. The addon whispers itself an addon
-- message with prefix "JP"; the proxy keeps these messages from the server:
--   "BOSS\tHELLO"                the proxy answers with a hidden "JP" message "BOSS\tOK"; it changes no slot
--   "BOSS\tSET\t<slot>\t<guid>"  the mob with this UnitGUID text goes in the slot (1 to 5)
--   "BOSS\tCLEAR\t<slot>"        the slot is emptied
-- The library is one shared global, BossSlot: BossSlot.Set(slot, guid), BossSlot.Clear(slot), BossSlot.IsReady().
-- The newest copy wins, and the slots are shared: the last Set wins. EnemyFramesKronos uses slot 1.
--
-- EnemyFramesKronos starts its copy when it loads. This copy is the same code, but it starts only when Big Wigs
-- asks for it: BigWigsK5Compat:BossSlot(), called by Plugins\AddMarks.lua and Plugins\RaidTargets.lua while their
-- option is on, and by CheckExactTargeting below when the options window opens. Before that nothing is created,
-- registered or sent, and on 1.12.1 never (no C_ChatInfo and no boss slots there).
-- Lua 5.0 syntax only.

local VERSION = 1
local PREFIX = "JP" -- (the proxy keeps these messages from the server)

local function Start()
	local lib = BossSlot or {}
	BossSlot = lib
	lib.version = VERSION

	local function Send(message)
		return C_ChatInfo.SendAddonMessage(PREFIX, "BOSS\t" .. message, "WHISPER", UnitName("player"))
	end

	local function CheckSlot(slot)
		if slot ~= 1 and slot ~= 2 and slot ~= 3 and slot ~= 4 and slot ~= 5 then
			error("BossSlot: the slot must be a number from 1 to 5", 3)
		end
	end

	-- The proxy answered: Set and Clear work. Before that they send nothing and return false.
	function lib.IsReady()
		return lib.ready == true
	end

	-- Puts the mob with this GUID (UnitGUID) in a boss slot. No GUID, or one that is no mob: the slot is emptied.
	function lib.Set(slot, guid)
		CheckSlot(slot)
		if not lib.ready then return false end
		return Send("SET\t" .. slot .. "\t" .. (guid or ""))
	end

	function lib.Clear(slot)
		CheckSlot(slot)
		if not lib.ready then return false end
		return Send("CLEAR\t" .. slot)
	end

	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)

	lib.frame = lib.frame or CreateFrame("Frame")
	lib.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	lib.frame:RegisterEvent("CHAT_MSG_ADDON")
	lib.frame:SetScript("OnEvent", function(_, event, prefix, message)
		if event == "PLAYER_ENTERING_WORLD" then
			if not lib.ready then Send("HELLO") end
		elseif prefix == PREFIX and message == "BOSS\tOK" then
			lib.ready = true
		end
	end)

	if IsLoggedIn() and not lib.ready then Send("HELLO") end
end

-- The started library, or nil on a client without it (1.12.1). The first call starts it, unless EnemyFramesKronos
-- or another addon already started a copy of this version or a newer one.
function BigWigsK5Compat:BossSlot()
	if self.isVanilla then return nil end
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo.RegisterAddonMessagePrefix) then return nil end
	if not (BossSlot and (BossSlot.version or 0) >= VERSION) then Start() end
	return BossSlot
end

-- The patch status in the options window, 1.14.2 only: a line of text at the raid target bar and at the boss adds.
-- "HELLO" shows it: only a proxy with the patch answers "BOSS\tOK". jimsproxy 5.2.5-beta.1 without the patch keeps
-- the message and answers nothing (its ChatHandler.cs HandleJimsPlusSideband has no case "BOSS"). The proxy
-- answers itself, without the server, so no answer in ANSWER_TIME seconds shows as not active. An answer that comes
-- later still turns the line green.
local ANSWER_TIME = 3
local GREEN = {0.25, 0.82, 0.38}
local UNKNOWN = "Exact targeting: not known yet"
local ACTIVE = "Exact targeting: active"
local INACTIVE = "Exact targeting: not active. It needs the optional proxy patch."

local lines = {}
local text = UNKNOWN
local watch, waiting

local function ShowStatus(new)
	if text == new then return end
	text = new
	local i
	for i = 1, table.getn(lines) do
		lines[i].name = new
		lines[i].color = new == ACTIVE and GREEN or nil -- no color: the grey of a text line
	end
	if BigWigsK5Config and BigWigsK5Config.Refresh then BigWigsK5Config:Refresh() end
end

-- The option with the status, nil on 1.12.1. The command line does not list it.
function BigWigsK5Compat:ExactTargetingLine(order)
	if self.isVanilla then return nil end
	local line = {type = "description", order = order, cmdHidden = true, name = text}
	table.insert(lines, line)
	return line
end

-- Asks the proxy. Called when the options window opens (Gui\ConfigWindow.lua).
function BigWigsK5Compat:CheckExactTargeting()
	local lib = self:BossSlot()
	if not lib or text == ACTIVE then return end
	if lib.IsReady() then
		ShowStatus(ACTIVE)
		return
	end
	if waiting then return end
	if not watch then
		watch = CreateFrame("Frame")
		watch:RegisterEvent("CHAT_MSG_ADDON")
		watch:SetScript("OnEvent", function(_, _, prefix, message)
			if prefix == PREFIX and message == "BOSS\tOK" then ShowStatus(ACTIVE) end
		end)
	end
	-- not sent: nothing is known
	if not C_ChatInfo.SendAddonMessage(PREFIX, "BOSS\tHELLO", "WHISPER", UnitName("player")) then return end
	waiting = true
	C_Timer.After(ANSWER_TIME, function()
		waiting = false
		if text ~= ACTIVE then ShowStatus(INACTIVE) end
	end)
end
