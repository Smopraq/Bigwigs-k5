-- Suppression Room.
-- Respawn bars: Death Talon Hatchers and Blackwing Taskmasters respawn 10 minutes after they die.
-- Source: CMaNGOS classic-db Updates/Instances/469_blackwing_lair.sql (spawntimesecsmin/max 600 for both,
-- creature_linking to Broodlord Lashlayer: no respawn once he is dead). Kronos = vanilla.
-- Trap alert: the Suppression Devices (GO 179784) pulse "Suppression Aura" (spell 22247)
-- onto the raid every ~5 s while armed. Rogues disarm them; they re-arm 30-120 s later while
-- Broodlord Lashlayer lives (no event fires for the re-arm itself, only the pulse hitting players).
local module, L = BigWigs:ModuleDeclaration("Suppression Room", "Blackwing Lair")

local BB = AceLibrary("Babble-Boss-2.2")
local hatcher = BB["Death Talon Hatcher"]
local taskmaster = BB["Blackwing Taskmaster"]
local lashlayer = BB["Broodlord Lashlayer"]

module.revision = 20041
module.enabletrigger = {taskmaster, hatcher, lashlayer}
module.toggleoptions = {"respawn", "rogue", "whisper"}
module.optionDefaults = {rogue = true, whisper = false} -- the on-screen alert is on, the whisper is opt-in
module.trashMod = true
module.persistBars = true -- the 10 minute bars must outlive the fight (out of combat does not clear them)

L:RegisterTranslations("enUS", function() return {
	cmd = "SuppressionRoom",

	respawn_cmd = "respawn",
	respawn_name = "Respawn Timers",
	respawn_desc = "Shows a 10 minute bar for each Death Talon Hatcher and Blackwing Taskmaster you kill; they respawn until Broodlord Lashlayer is dead.",

	rogue_cmd = "rogue",
	rogue_name = "Rogue disarm alert",
	rogue_desc = "Rogues only: shows an attention message when a Suppression Device is armed (the Suppression Aura hits 3 or more players).",

	whisper_cmd = "whisper",
	whisper_name = "Whisper Rogues",
	whisper_desc = "When a Suppression Device is armed (the Suppression Aura hits 3 or more players), whispers every rogue in the raid once that a trap needs disarming.",

	trigger_other = "^(.+) (.+) afflicted by Suppression Aura",
	trigger_self = "^You are afflicted by Suppression Aura",

	message_rogue = "Suppression aura detected, disarm now!",

	hatcher_bar = "Hatcher respawn %d",
	taskmaster_bar = "Taskmaster respawn %d",
} end )

local timer = {
	respawn = 600,
	window = 3,       -- seconds in which the hits are counted
	quiet = 15,       -- no hit for this long = disarmed; the next burst counts as a re-arm
	minPlayers = 3,   -- distinct players hit within the window
}

local icon = {
	hatcher = "INV_Misc_Head_Dragon_Black",
	taskmaster = "INV_Misc_Head_Dragon_Bronze",
}

local syncName = {
	suppression = "SuppressionArmed",
}

local count = {}
local bars = {}
local hits = {}
local windowStart = 0
local lastHit = 0
local alerted = false

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_PARTY_DAMAGE", "Event")
	self:RegisterEvent("CHAT_MSG_SPELL_PERIODIC_FRIENDLYPLAYER_DAMAGE", "Event")
	self:ThrottleSync(10, syncName.suppression)
end

function module:OnSetup()
	hits = {}
	windowStart = 0
	lastHit = 0
	alerted = false
end

function module:OnEngage()
end

function module:OnDisengage()
end

local function Died(msg, name)
	return msg == string.format(UNITDIESOTHER, name) or msg == "You have slain " .. name .. "!"
end

function module:Start(kind, name)
	count[kind] = (count[kind] or 0) + 1
	local bar = format(L[kind .. "_bar"], count[kind])
	table.insert(bars, bar)
	self:Bar(bar, timer.respawn, icon[kind], true, "Yellow")
end

function module:CHAT_MSG_COMBAT_HOSTILE_DEATH(msg)
	if Died(msg, lashlayer) then
		-- Lashlayer dead: the suppression room mobs no longer respawn.
		for _, bar in ipairs(bars) do self:RemoveBar(bar) end
		bars = {}
		count = {}
	elseif self.db.profile.respawn then
		if Died(msg, hatcher) then
			self:Start("hatcher", hatcher)
		elseif Died(msg, taskmaster) then
			self:Start("taskmaster", taskmaster)
		end
	end
end

function module:Event(msg)
	local name
	if string.find(msg, L["trigger_self"]) then
		name = UnitName("player")
	else
		local _, _, who = string.find(msg, L["trigger_other"])
		name = who
	end
	if not name then return end

	local now = GetTime()
	if alerted and now - lastHit > timer.quiet then
		alerted = false
	end
	lastHit = now
	if alerted then return end

	if now - windowStart > timer.window then
		hits = {}
		windowStart = now
	end
	hits[name] = true
	local n = 0
	for _ in pairs(hits) do n = n + 1 end
	if n >= timer.minPlayers then
		alerted = true
		hits = {}
		self:Sync(syncName.suppression)
	end
end

function module:BigWigs_RecvSync(sync, rest, nick)
	if sync == syncName.suppression then
		self:Armed(nick)
	end
end

function module:Armed(nick)
	alerted = true
	lastHit = GetTime()
	-- Local alert on every rogue's own client (the sync reaches everyone); nobody else sees it.
	local _, myClass = UnitClass("player")
	if self.db.profile.rogue and myClass == "ROGUE" then
		self:Message(L["message_rogue"], "Urgent", true, "Alarm")
	end
	-- Only the client whose sync was accepted whispers (no duplicates).
	if self.db.profile.whisper and (not nick or nick == UnitName("player")) then
		for i = 1, BigWigsK5Compat:GetRaidCount() do
			local unit = "raid" .. i
			local name = UnitName(unit)
			local _, class = UnitClass(unit)
			if name and class == "ROGUE" and name ~= UnitName("player") then
				self:TriggerEvent("BigWigs_SendTell", name, L["message_rogue"], true)
			end
		end
	end
end
