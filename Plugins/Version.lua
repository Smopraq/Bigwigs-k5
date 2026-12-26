assert(BigWigs, "BigWigs not found!")

local BWL = nil
local BZ = AceLibrary("Babble-Zone-2.2")
local L = AceLibrary("AceLocale-2.2"):new("BigWigsVersionQuery")
local tablet = AceLibrary("Tablet-2.0")
local dewdrop = AceLibrary("Dewdrop-2.0")

local COLOR_GREEN = "00ff00"
local COLOR_RED = "ff0000"
local COLOR_WHITE = "ffffff"

local isInitialQuery = true

-- Outdated check (the text next to the title of the options window). The addon cannot look on the internet, so
-- players with Big Wigs K5 tell each other the .toc version, in the guild and in the group, under their own prefix.
-- "Q 3.0.8" asks and tells, "A 3.0.8" answers. The first answer keeps the others quiet.
local Compat = BigWigsK5Compat
local PREFIX = "BWK5Ver"
local ASK_GAP = 60      -- seconds between two questions
local myVersion = GetAddOnMetadata("Bigwigs-k5", "Version")
local compared = nil    -- true: another player told a version since login
local lastAsk = nil
local inGroup = nil
local greeted = nil     -- the load line was printed
local warned = nil      -- the newer version the red line was printed for

---------------------------------
--      Localization           --
---------------------------------

L:RegisterTranslations("enUS", function() return {
	["versionquery"] = true,
	["Version Query"] = true,
	["Commands for querying the raid for Big Wigs versions."] = true,
	["Query already running, please wait 5 seconds before trying again."] = true,
	["Querying versions for "] = true,
	["Big Wigs Version Query"] = true,
	["Close window"] = true, -- I know, it's really a Tablet.
	["Showing version for "] = true,
	["Green versions are newer than yours, red are older, and white are the same."] = true,
	["Player"] = true,
	["Version"] = true,
	["Current zone"] = true,
	["<zone>"] = true,
	["Version query done."] = true,
	["Runs a version query on your current zone."] = true,
	["Closes the version query window."] = true,
	["current"] = true,
	["Runs a version query on the given zone."] = true,
	["Zone"] = true,
	["zone"] = true,
	["N/A"] = true,
	["BigWigs"] = true,
	["Runs a version query on the BigWigs core."] = true,
	["Nr Replies"] = true,
	["Ancient"] = true,

	["A new BigWigs is available!\nPlease visit https://github.com/madScripting to get the latest version."] = true,
	["Close"] = true,
	["Cancel"] = true,

	["People with outdated BigWigs:"] = true,
	["Notify old versions"] = true,
	["Notify old versions"] = true,
	["List people with old versions to raid chat."] = true,
	["Download newest version from https://github.com/madScripting"] = true,

	["Show popup"] = true,
	["Show popup warning on out of date version"] = true,
	
} end )

L:RegisterTranslations("deDE", function() return {
	["versionquery"] = "Versionsabfrage",
	["Version Query"] = "Versionsabfrage",
	["Commands for querying the raid for Big Wigs versions."] = "Kommandos um den Schlachtzug nach verwendeten BigWigs Versionen abzufragen.",
	["Query already running, please wait 5 seconds before trying again."] = "Abfrage l\195\164uft bereits, bitte 5 Sekunden warten bis zum n\195\164chsten Versuch.",
	["Querying versions for "] = "Frage Versionen ab f\195\188r ",
	["Big Wigs Version Query"] = "BigWigs Versionsabfrage",
	["Close window"] = "Schlie\195\159e Fenster", -- I know, it's really a Tablet.
	["Showing version for "] = "Zeige Version f\195\188r ",
	["Green versions are newer than yours, red are older, and white are the same."] = "Gr\195\188ne Versionen sind neuer, rote sind \195\164lter, wei\195\159e sind gleich.",
	["Player"] = "Spieler",
	["Version"] = "Version",
	["Current zone"] = "Momentane Zone",
	["<zone>"] = "<zone>",
	["Version query done."] = "Versionsabfrage beendet.",
	["Runs a version query on your current zone."] = "Versionsabfrage f\195\188r die momentane Zone starten.",
	["Closes the version query window."] = "Schlie\195\159t das Versionsabfrage-Fenster.",
	["current"] = "gegenw\195\164rtig",
	["Runs a version query on the given zone."] = "Versionsabfrage in f\195\188r eine gegebene Zone starten.",
	["Zone"] = "Zone",
	["zone"] = "Zone",
	["N/A"] = "N/A",
	["BigWigs"] = "BigWigs",
	["Runs a version query on the BigWigs core."] = "Versionsabfrage f\195\188r die BigWigs Kernkomponente starten.",
	["Nr Replies"] = "Anzahl der Antworten",
	["Ancient"] = "Alt",

	["A new BigWigs is available!\nPlease visit https://github.com/madScripting to get the latest version."] = "Deine Version von Big Wigs Kronos ist veraltet! Bitte downloade die neuste Version von https://github.com/madScripting",
	["Close"] = "Schliessen",
	["Cancel"] = "Abbrechen",
} end )


---------------------------------
--      Addon Declaration      --
---------------------------------

BigWigsVersionQuery = BigWigs:NewModule("Version Query")

BigWigsVersionQuery.defaultDB = {
	popup = true,
}
BigWigsVersionQuery.consoleCmd = L["versionquery"]
BigWigsVersionQuery.consoleOptions = {
	type = "group",
	name = L["Version Query"],
	desc = L["Commands for querying the raid for Big Wigs versions."],
	args = {
		[L["BigWigs"]] = {
			type = "execute",
			name = L["BigWigs"],
			guiName = "Check Big Wigs versions",
			order = 1,
			desc = L["Runs a version query on the BigWigs core."],
			func = function() BigWigsVersionQuery:QueryVersion("BigWigs") end,
		},
		[L["current"]] = {
			type = "execute",
			name = L["Current zone"],
			guiName = "Check this zone",
			order = 2,
			desc = L["Runs a version query on your current zone."],
			func = function() BigWigsVersionQuery:QueryVersion() end,
		},
		[L["zone"]] = {
			type = "text",
			name = L["Zone"],
			guiName = "Check another zone",
			order = 3,
			desc = L["Runs a version query on the given zone."],
			usage = L["<zone>"],
			get = false,
			set = function(zone) BigWigsVersionQuery:QueryVersion(zone) end,
		},
		spacer = {
			type = "header",
			name = " ",
			order = 10,
		},
		popup = {
			type = "toggle",
			name = L["Show popup"],
			guiName = "Popup when outdated",
			desc = L["Show popup warning on out of date version"],
			order = 12,
			get = function() return BigWigsVersionQuery.db.profile.popup end,
			set = function(v) BigWigsVersionQuery.db.profile.popup = v end,
		},
	}
}

------------------------------
--      Initialization      --
------------------------------

function BigWigsVersionQuery:Test()
	BigWigsVersionQuery:QueryVersion("BigWigs")
end

function BigWigsVersionQuery:OnEnable()
	self.queryRunning = nil
	self.responseTable = {}
	self.zoneRevisions = nil
	self.currentZone = ""
	self.OutOfDateShown = false
	isInitialQuery = true -- reset after /console reloadui

	BWL = AceLibrary("AceLocale-2.2"):new("BigWigs")

	self:RegisterEvent("BigWigs_RecvSync")
	self:TriggerEvent("BigWigs_ThrottleSync", "BWVQ", 0)
	self:TriggerEvent("BigWigs_ThrottleSync", "BWVR", 0)

	--BigWigsVersionQuery:QueryVersion("BigWigs")
	self:ScheduleEvent("versionquerytest", BigWigsVersionQuery.Test, 1, self) -- check version in 1s

	self:PrintVersion()
	Compat:RegisterAddonPrefix(PREFIX)
	self:RegisterEvent("CHAT_MSG_ADDON")
	if Compat.isVanilla then
		self:RegisterEvent("PARTY_MEMBERS_CHANGED", "GroupChanged")
		self:RegisterEvent("RAID_ROSTER_UPDATE", "GroupChanged")
	else
		self:RegisterEvent("GROUP_ROSTER_UPDATE", "GroupChanged")
	end
	inGroup = Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0
	self:ScheduleEvent("BigWigsK5VersionAsk", self.AskVersion, 10, self)
end

------------------------------
--      Outdated check      --
------------------------------

-- "3.0.8" as one number to compare, nil for anything else
local function VersionNumber(v)
	local _, _, a, b, c = string.find(v or "", "^(%d%d?)%.(%d%d?)%.(%d%d?)$")
	if not a then return nil end
	return tonumber(a) * 10000 + tonumber(b) * 100 + tonumber(c)
end

local function SendVersion(kind, channel)
	Compat:SendAddonMessage(PREFIX, kind .. " " .. myVersion, channel)
end

-- the channel group members read (Plugins\Res.lua Channel)
local function GroupChannel()
	if BigWigs.InBattleground and BigWigs:InBattleground() then return nil end
	if Compat:GetRaidCount() > 0 then return "RAID" end
	if Compat:GetPartyCount() > 0 then return Compat.isVanilla and "RAID" or "PARTY" end
	return nil
end

-- Chat line when the addon loads: the version, or in red that it is outdated. The red line also comes when a
-- newer version is first heard of later.
function BigWigsVersionQuery:PrintVersion()
	local version, newer = self:GetVersionState()
	if not version then return end
	if newer then
		if warned == newer then return end
		warned = newer
		DEFAULT_CHAT_FRAME:AddMessage("|cffff2020Big Wigs K5 v" .. version .. " is outdated, " .. newer .. " is out. Update now!|r")
	elseif not greeted then
		DEFAULT_CHAT_FRAME:AddMessage("|cff4daeffBig Wigs K5|r v" .. version .. " loaded.")
	end
	greeted = true
end

function BigWigsVersionQuery:AskVersion()
	if not VersionNumber(myVersion) then return end
	if lastAsk and GetTime() - lastAsk < ASK_GAP then return end
	local group = GroupChannel()
	local guild = IsInGuild()
	if not group and not guild then return end
	lastAsk = GetTime()
	if guild then SendVersion("Q", "GUILD") end
	if group then SendVersion("Q", group) end
end

function BigWigsVersionQuery:GroupChanged()
	local now = Compat:GetRaidCount() > 0 or Compat:GetPartyCount() > 0
	if now and not inGroup then
		lastAsk = nil
		self:ScheduleEvent("BigWigsK5VersionAsk", self.AskVersion, 3, self)
	end
	inGroup = now
end

function BigWigsVersionQuery:CHAT_MSG_ADDON(prefix, msg, channel, sender)
	if prefix ~= PREFIX or type(msg) ~= "string" or not sender then return end
	sender = string.gsub(sender, "%-.*", "") -- 1.14.2 adds the realm
	if sender == UnitName("player") then return end
	local _, _, kind, version = string.find(msg, "^([QA]) (%S+)$")
	local theirs, mine = VersionNumber(version), VersionNumber(myVersion)
	if not theirs or not mine then return end

	compared = true
	if theirs > mine and theirs > (VersionNumber(self.db.profile.newest) or 0) then
		self.db.profile.newest = version
	end
	self:PrintVersion()
	BigWigsK5Config:UpdateVersion()

	local answer = "BigWigsK5VersionAnswer" .. (channel == "GUILD" and "GUILD" or "GROUP")
	if kind == "A" then
		-- somebody answered with this version or a newer one: nothing to add
		if theirs >= mine then self:CancelScheduledEvent(answer) end
	elseif not self:IsEventScheduled(answer) then
		self:ScheduleEvent(answer, function()
			local ch = GroupChannel()
			if channel == "GUILD" then ch = IsInGuild() and "GUILD" or nil end
			if ch then SendVersion("A", ch) end
		end, 1 + math.random() * 4)
	end
end

-- For the options window: the version, and the newer version (outdated), false (nobody has a newer one) or nil
-- (no other player compared yet).
function BigWigsVersionQuery:GetVersionState()
	local newest, mine = VersionNumber(self.db.profile.newest), VersionNumber(myVersion)
	if newest and mine and newest > mine then return myVersion, self.db.profile.newest end
	if compared then return myVersion, false end
	return myVersion, nil
end

function BigWigsVersionQuery:PopulateRevisions()
	self.zoneRevisions = {}
	for name, module in self.core:IterateModules() do
		if module:IsBossModule() and module.zonename and type(module.zonename) == "string" then
			-- Make sure to get the enUS zone name.
			local zone = BZ:HasReverseTranslation(module.zonename) and BZ:GetReverseTranslation(module.zonename) or module.zonename
			-- Get the abbreviated name from BW Core.
			local zoneAbbr = BWL:HasTranslation(zone) and BWL:GetTranslation(zone) or nil
			if not self.zoneRevisions[zone] or module.revision > self.zoneRevisions[zone] then
				self.zoneRevisions[zone] = module.revision
			end
			if zoneAbbr and (not self.zoneRevisions[zoneAbbr] or module.revision > self.zoneRevisions[zoneAbbr]) then
				self.zoneRevisions[zoneAbbr] = module.revision
			end
		end
	end
	self.zoneRevisions["BigWigs"] = self.core.revision
end

------------------------------
--      Event Handlers      --
------------------------------

-- Version query window: flat panel in the options window style (Gui\ConfigWindow.lua C.Panel,
-- C.CloseButton, C.FlatButton) instead of the detached Tablet-2.0 window and its Dewdrop menu.
local VW_ROWS = 20
function BigWigsVersionQuery:UpdateTablet()
	local S = BigWigsK5Config
	local w = self.window
	if not w then
		w = CreateFrame("Frame", "BigWigsK5VersionWindow", UIParent)
		self.window = w
		w:SetWidth(280)
		w:SetFrameStrata("DIALOG")
		w:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
		w:SetClampedToScreen(true)
		w:EnableMouse(true)
		w:SetMovable(true)
		w:RegisterForDrag("LeftButton")
		w:SetScript("OnDragStart", function(f) f = f or this f:StartMoving() end)
		w:SetScript("OnDragStop", function(f) f = f or this f:StopMovingOrSizing() end)
		S.Panel(w, L["Big Wigs Version Query"])
		S.CloseButton(w, function() w:Hide() end)
		local b1 = S.FlatButton(w, 80, 20, L["BigWigs"], "accent")
		b1:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -32)
		b1:SetScript("OnClick", function() self:QueryVersion("BigWigs") end)
		b1.tipTitle, b1.tipText = L["BigWigs"], L["Runs a version query on the BigWigs core."]
		local b2 = S.FlatButton(w, 80, 20, L["Current zone"])
		b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)
		b2:SetScript("OnClick", function() self:QueryVersion() end)
		b2.tipTitle, b2.tipText = L["Current zone"], L["Runs a version query on your current zone."]
		local b3 = S.FlatButton(w, 90, 20, L["Notify old versions"])
		b3:SetPoint("LEFT", b2, "RIGHT", 6, 0)
		b3:SetScript("OnClick", function() self:NotifyOldVersions() end)
		b3.tipTitle, b3.tipText = L["Notify old versions"], L["List people with old versions to raid chat."]
		w.info = S.Text(w, GameFontHighlightSmall)
		w.info:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -62)
		w.rows = {}
		local i
		for i = 1, VW_ROWS + 1 do
			local r = {}
			r.name = S.Text(w, GameFontHighlightSmall)
			r.name:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -62 - 16 * i)
			r.ver = S.Text(w, GameFontHighlightSmall)
			r.ver:SetJustifyH("RIGHT")
			r.ver:SetPoint("TOPRIGHT", w, "TOPRIGHT", -10, -62 - 16 * i)
			w.rows[i] = r
		end
		w.hint = S.Text(w, GameFontHighlightSmall)
		w.hint:SetTextColor(S.COLOR.muted[1], S.COLOR.muted[2], S.COLOR.muted[3])
		w.hint:SetWidth(260)
		w.hint:SetText(L["Green versions are newer than yours, red are older, and white are the same."])
	end

	-- Rows: player name and colored version, sorted by name.
	local list = {}
	for name, version in pairs(self.responseTable) do
		local text
		if version == -1 then
			text = "|cff" .. COLOR_RED .. L["N/A"] .. "|r"
		else
			if not self.zoneRevisions then self:PopulateRevisions() end
			local color = COLOR_WHITE
			if self.zoneRevisions[self.currentZone] and version > self.zoneRevisions[self.currentZone] then
				color = COLOR_RED
				if version > 20000 and version < 20700 then
					self:IsOutOfDate()
					color = COLOR_GREEN
				end
			elseif self.zoneRevisions[self.currentZone] and version < self.zoneRevisions[self.currentZone] then
				color = COLOR_RED
			end
			text = "|cff" .. color .. version .. "|r"
		end
		table.insert(list, {name, text})
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)

	w.info:SetText(L["Zone"] .. ": " .. tostring(self.currentZone) .. "    " .. L["Nr Replies"] .. ": " .. tostring(self.responses))
	local n = table.getn(list)
	local shown = n
	if shown > VW_ROWS then shown = VW_ROWS end
	local i
	for i = 1, VW_ROWS + 1 do
		local r = w.rows[i]
		if i <= shown then
			r.name:SetText(list[i][1])
			r.ver:SetText(list[i][2])
			r.name:Show() r.ver:Show()
		elseif i == shown + 1 and n > VW_ROWS then
			r.name:SetText("+ " .. (n - VW_ROWS))
			r.ver:SetText("")
			r.name:Show() r.ver:Show()
		else
			r.name:Hide() r.ver:Hide()
		end
	end
	local rowsUsed = shown
	if n > VW_ROWS then rowsUsed = shown + 1 end
	w.hint:ClearAllPoints()
	w.hint:SetPoint("TOPLEFT", w, "TOPLEFT", 10, -62 - 16 * (rowsUsed + 1) - 6)
	w:SetHeight(62 + 16 * (rowsUsed + 1) + 6 + 34)
	w:Show()
end

function BigWigsVersionQuery:UpdateVersions()
	for name, version in pairs(self.responseTable) do
		if not self.zoneRevisions then return end
		if version > 20000 and version < 20700 then
			if self.zoneRevisions[self.currentZone] and version > self.zoneRevisions[self.currentZone] then
				self:IsOutOfDate()
			end
		end
	end

	if not isInitialQuery then
		self:UpdateTablet()
	end
end

function BigWigsVersionQuery:IsOutOfDate()
	if not self.OutOfDateShown then
		self.OutOfDateShown = true
		BigWigs:Print(L["A new BigWigs is available!\nPlease visit https://github.com/madScripting to get the latest version."])

		if self.db.profile.popup then
			-- Flat popup with the download address ready to copy (Gui\ConfigWindow.lua C.Popup).
			BigWigsK5Config.Popup(L["A new BigWigs is available!\nPlease visit https://github.com/madScripting to get the latest version."], "https://github.com/madScripting")
		end
	end
end

function BigWigsVersionQuery:NotifyOldVersions()
	local line = ""
	for name, version in pairs(self.responseTable) do
		if self.zoneRevisions[self.currentZone] and version < self.zoneRevisions[self.currentZone] then
			if line == "" then
				line = name
			else
				line = line.." "..name
			end
		end
	end
	SendChatMessage(L["People with outdated BigWigs:"],"RAID")
	SendChatMessage(line,"RAID")
	SendChatMessage(L["Download newest version from https://github.com/madScripting"], "RAID")
end

function BigWigsVersionQuery:OnTooltipUpdate()
	local zoneCat = tablet:AddCategory(
		"columns", 1,
		"text", L["Zone"],
		"child_justify1", "LEFT"
	)
	zoneCat:AddLine("text", self.currentZone)
	local playerscat = tablet:AddCategory(
		"columns", 1,
		"text", L["Nr Replies"],
		"child_justify1", "LEFT"
	)
	playerscat:AddLine("text", self.responses)
	local cat = tablet:AddCategory(
		"columns", 2,
		"text", L["Player"],
		"text2", L["Version"],
		"child_justify1", "LEFT",
		"child_justify2", "RIGHT"
	)
	for name, version in pairs(self.responseTable) do
		if version == -1 then
			cat:AddLine("text", name, "text2", "|cff"..COLOR_RED..L["N/A"].."|r")
		else
			if not self.zoneRevisions then self:PopulateRevisions() end
			local color = COLOR_WHITE
			if self.zoneRevisions[self.currentZone] and version > self.zoneRevisions[self.currentZone] then
				color = COLOR_RED
				if version > 20000 and version < 20700 then
					self:IsOutOfDate()
					color = COLOR_GREEN
				end
			elseif self.zoneRevisions[self.currentZone] and version < self.zoneRevisions[self.currentZone] then
				color = COLOR_RED
			end
			cat:AddLine("text", name, "text2", "|cff"..color..version.."|r")
		end
	end

	tablet:SetHint(L["Green versions are newer than yours, red are older, and white are the same."])
end

function BigWigsVersionQuery:QueryVersionAndShowWindow(zone)
	self:QueryVersion(zone)
	self:UpdateVersions()
end
function BigWigsVersionQuery:QueryVersion(zone)
	if self.queryRunning then
		self.core:Print(L["Query already running, please wait 5 seconds before trying again."])
		return
	end
	if not zone or zone == "" or type(zone) ~= "string" then zone = GetRealZoneText() end
	-- If this is a shorthand zone, convert it to enUS full.
	-- Also, if this is a shorthand, we can't really know if the user is enUS or not.

	if not BWL then BWL = AceLibrary("AceLocale-2.2"):new("BigWigs") end
	if BWL ~= nil and zone ~= nil and type(zone) == "string" and BWL:HasReverseTranslation(zone) then
		zone = BWL:GetReverseTranslation(zone)
		-- If there is a translation for this to GetLocale(), get it, so we can
		-- print the zone name in the correct locale.
		if BZ:HasTranslation(zone) then
			zone = BZ:GetTranslation(zone)
		end
	end

	if not zone then
		error("The given zone is invalid.")
		return
	end

	-- ZZZ |zone| should be translated here.
	if not isInitialQuery then
		self.core:Print(L["Querying versions for "].."|cff"..COLOR_GREEN..zone.."|r.")
	end

	-- If this is a non-enUS zone, convert it to enUS.
	if BZ:HasReverseTranslation(zone) then zone = BZ:GetReverseTranslation(zone) end

	self.currentZone = zone

	self.queryRunning = true
	self:ScheduleEvent(	function()
		self.queryRunning = nil
		if not isInitialQuery then
			self.core:Print(L["Version query done."])
		end
		isInitialQuery = false
	end, 5)

	self.responseTable = {}

	if not self.zoneRevisions then self:PopulateRevisions() end
	if not self.zoneRevisions[zone] then
		self.responseTable[UnitName("player")] = -1
	else
		self.responseTable[UnitName("player")] = self.zoneRevisions[zone]
	end
	self.responses = 1
	self:TriggerEvent("BigWigs_SendSync", "BWVQ "..zone)
end

--[[ Parses the new style reply, which is "1111 <nick>" ]]
function BigWigsVersionQuery:ParseReply2(reply)
	-- If there's no space, it's just a version number we got.
	local first, last = string.find(reply, " ")
	if not first or not last then return reply, nil end

	local rev = string.sub(reply, 1, first)
	local nick = string.sub(reply, last + 1, string.len(reply))

	-- We need to check if rev or nick contains ':' - if it does, this is an old
	-- style reply.
	if tonumber(rev) == nil or string.find(rev, ":") or string.find(nick, ":") then
		return self:ParseReply(reply), nil
	end
	return tonumber(rev), nick
end

--[[ Parses the old style reply, which was MC:REV BWL:REV, etc. ]]
function BigWigsVersionQuery:ParseReply(reply)
	if not string.find(reply, ":") then return -1 end
	local zone = BWL:HasTranslation(self.currentZone) and BWL:GetTranslation(self.currentZone) or self.currentZone

	local zoneIndex, zoneEnd = string.find(reply, zone)
	if not zoneIndex then return -1 end

	local revision = string.sub(reply, zoneEnd + 2, zoneEnd + 6)
	local convertedRev = tonumber(revision)
	if revision and convertedRev ~= nil then return convertedRev end

	return -1
end

--[[
-- Version reply syntax history:
--  Old Style:           MC:REV BWL:REV ZG:REV
--  First Working Style: REV
--  New Style:           REV QuereeNick
--]]

function BigWigsVersionQuery:BigWigs_RecvSync(sync, rest, nick)
	if sync == "BWVQ" and nick ~= UnitName("player") and rest then
		if not self.zoneRevisions then
			self:PopulateRevisions()
		end
		if not self.zoneRevisions[rest] then
			self:TriggerEvent("BigWigs_SendSync", "BWVR -1 "..nick)
		else
			self:TriggerEvent("BigWigs_SendSync", "BWVR " .. self.zoneRevisions[rest] .. " " .. nick)
		end
	elseif sync == "BWVR" and self.queryRunning and nick and rest then
		-- Means it's either a old style or new style reply.
		-- The "working style" is just the number, which was the second type of
		-- version reply we had.
		local revision, queryNick = nil, nil
		if tonumber(rest) == nil then
			revision, queryNick = self:ParseReply2(rest)
		else
			revision = tonumber(rest)
		end
		if queryNick == nil or queryNick == UnitName("player") then
			self.responseTable[nick] = tonumber(revision)
			self.responses = self.responses + 1
			self:UpdateVersions()
		end
	end
end

