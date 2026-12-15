-- Suppression Room: Death Talon Hatchers and Blackwing Taskmasters respawn 10 minutes after they die.
-- Source: CMaNGOS classic-db Updates/Instances/469_blackwing_lair.sql (spawntimesecsmin/max 600 for both,
-- creature_linking to Broodlord Lashlayer: no respawn once he is dead). Kronos = vanilla.
local module, L = BigWigs:ModuleDeclaration("Suppression Room", "Blackwing Lair")

local BB = AceLibrary("Babble-Boss-2.2")
local hatcher = BB["Death Talon Hatcher"]
local taskmaster = BB["Blackwing Taskmaster"]
local lashlayer = BB["Broodlord Lashlayer"]

module.revision = 20041
module.enabletrigger = {hatcher, taskmaster}
module.toggleoptions = {"respawn"}
module.trashMod = true
module.persistBars = true -- the 10 minute bars must outlive the fight (out of combat does not clear them)

L:RegisterTranslations("enUS", function() return {
	cmd = "SuppressionRoom",

	respawn_cmd = "respawn",
	respawn_name = "Respawn Timers",
	respawn_desc = "Shows a 10 minute bar for each Death Talon Hatcher and Blackwing Taskmaster you kill; they respawn until Broodlord Lashlayer is dead.",

	hatcher_bar = "Hatcher respawn %d",
	taskmaster_bar = "Taskmaster respawn %d",
} end )

local timer = {
	respawn = 600,
}

local icon = {
	hatcher = "INV_Misc_Head_Dragon_Black",
	taskmaster = "INV_Misc_Head_Dragon_Bronze",
}

local count = {}
local bars = {}

function module:OnEnable()
	self:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
end

function module:OnSetup()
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
