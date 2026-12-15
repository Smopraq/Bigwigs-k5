-- Suppression Room: the Suppression Devices (GO 179784) pulse "Suppression Aura" (spell 22247)
-- onto the raid every ~5 s while armed. Rogues disarm them; they re-arm 30-120 s later while
-- Broodlord Lashlayer lives (no event fires for the re-arm itself, only the pulse hitting players).
local module, L = BigWigs:ModuleDeclaration("Suppression Room", "Blackwing Lair")

module.revision = 20041
module.enabletrigger = {"Blackwing Taskmaster", "Death Talon Hatcher", "Broodlord Lashlayer"}
module.toggleoptions = {"whisper"}
module.trashMod = true

L:RegisterTranslations("enUS", function() return {
	cmd = "SuppressionRoom",

	whisper_cmd = "whisper",
	whisper_name = "Whisper Rogues",
	whisper_desc = "When a Suppression Device is armed (the Suppression Aura hits 4 or more players), whispers every rogue in the raid once that a trap needs disarming.",

	trigger_other = "^(.+) (.+) afflicted by Suppression Aura",
	trigger_self = "^You are afflicted by Suppression Aura",

	message_rogue = "There is a trap that needs disarming!",
} end )

local timer = {
	window = 3,       -- seconds in which the hits are counted
	quiet = 15,       -- no hit for this long = disarmed; the next burst counts as a re-arm
	minPlayers = 4,   -- more than 3 distinct players
}

local syncName = {
	suppression = "SuppressionArmed",
}

local hits = {}
local windowStart = 0
local lastHit = 0
local alerted = false

function module:OnEnable()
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
	local count = 0
	for _ in pairs(hits) do count = count + 1 end
	if count >= timer.minPlayers then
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
	-- A rogue sender cannot whisper themselves, so they get the line on screen instead.
	local _, myClass = UnitClass("player")
	if self.db.profile.whisper and myClass == "ROGUE" and (not nick or nick == UnitName("player")) then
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
