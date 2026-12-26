
assert(BigWigs, "BigWigs not found!")

------------------------------
--      Are you local?      --
------------------------------

local L = AceLibrary("AceLocale-2.2"):new("BigWigsSound")
--~~ local dewdrop = DewdropLib:GetInstance("1.0")

local sounds = {
	Long = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Long.mp3",
	Info = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Info.ogg",
	Alert = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Alert.mp3",
	Alarm = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Alarm.mp3",
	Victory = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Victory.mp3",
	
	Beep = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\beep.mp3",
	Beware = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\Beware.wav",
	RunAway = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\RunAway.wav",

	One = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\1.ogg",
	Two = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\2.ogg",
	Three = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\3.ogg",
	Four = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\4.ogg",
	Five = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\5.ogg",
	Six = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\6.ogg",
	Seven = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\7.ogg",
	Eight = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\8.ogg",
	Nine = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\9.ogg",
	Ten = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\10.ogg",

	Murloc = "Sound\\Creature\\Murloc\\mMurlocAggroOld.wav",
	Pain = "Sound\\Creature\\Thaddius\\THAD_NAXX_ELECT.wav",
	
	stopcasting = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\stopcasting.mp3",
	gogogo = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\gogogo.mp3",
	dontlootgetaway = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\dontlootgetaway.mp3",
	hide = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\hide.mp3",
	meleeout = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\meleeout.mp3",
	fire = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\fire.mp3",
	stacks = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\stacks.mp3",
	shieldwall = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\shieldwall.mp3",
	laststand = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\laststand.mp3",
	twentythree = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\23.mp3",
	twentytwo = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\22.mp3",
	twentyone = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\21.mp3",
	incoming = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\incoming.mp3",
}

-- Victory sound: the sound of the boss kill message (sound key "Victory", Core.lua
-- modulePrototype:Victory). The player picks any file of the Sounds folder or None.
local VICTORY_DIR = "Interface\\AddOns\\Bigwigs-k5\\Sounds\\"
local VICTORY_DEFAULT = "lekkerwinnen.mp3"
local VICTORY_NONE = "None"
-- The columns of the choice list in the options window: {file, name}, an entry without a name is a heading.
local victoryChoices = {
	{
		{"Victory"}, {"lekkerwinnen.mp3", "Lekker winnen"}, {"Victory.mp3", "Victory"}, {VICTORY_NONE, "No sound"},
		{"Signals"}, {"Alarm.mp3", "Alarm"}, {"Alert.mp3", "Alert"}, {"beep.mp3", "Beep"}, {"Info.ogg", "Info"}, {"Long.mp3", "Long"},
	},
	{
		{"Warnings"}, {"Beware.wav", "Beware"}, {"dontlootgetaway.mp3", "Don't loot, get away"}, {"fire.mp3", "Fire"},
		{"gogogo.mp3", "Go go go"}, {"hide.mp3", "Hide"}, {"incoming.mp3", "Incoming"}, {"meleeout.mp3", "Melee out"},
		{"RunAway.wav", "Run away"}, {"stacks.mp3", "Stacks"}, {"stopcasting.mp3", "Stop casting"},
	},
	{
		{"Items and abilities"}, {"bandage.wav", "Bandage"}, {"divine.wav", "Divine"}, {"eat.mp3", "Eat"},
		{"goforbuff.wav", "Go for buff"}, {"healthstone.wav", "Healthstone"}, {"iceblock.wav", "Ice Block"},
		{"laststand.mp3", "Last Stand"}, {"potion.wav", "Potion"}, {"potionandbandage.wav", "Potion and bandage"},
		{"shieldwall.mp3", "Shield Wall"},
	},
	{
		{"Numbers"}, {"1.ogg", "One"}, {"2.ogg", "Two"}, {"3.ogg", "Three"}, {"4.ogg", "Four"}, {"5.ogg", "Five"},
		{"6.ogg", "Six"}, {"7.ogg", "Seven"}, {"8.ogg", "Eight"}, {"9.ogg", "Nine"}, {"10.ogg", "Ten"},
		{"21.mp3", "Twenty-one"}, {"22.mp3", "Twenty-two"}, {"23.mp3", "Twenty-three"},
	},
}
local victorySounds = {}
for c = 1, table.getn(victoryChoices) do
	for i = 1, table.getn(victoryChoices[c]) do
		local item = victoryChoices[c][i]
		if item[2] then table.insert(victorySounds, item[1]) end
	end
end
local victoryValid = {}
for i = 1, table.getn(victorySounds) do victoryValid[victorySounds[i]] = true end


----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function() return {
	["Sounds"] = true,
	["sounds"] = true,
	["Options for sounds."] = true,

	["toggle"] = true,
	["Use sounds"] = true,
	["Toggle sounds on or off."] = true,
	["default"] = true,
	["Default only"] = true,
	["Use only the default sound."] = true,
	["Victory sound"] = true,
	["The sound played when a boss dies."] = true,
} end)

L:RegisterTranslations("koKR", function() return {
	["Sounds"] = "효과음",
	["Options for sounds."] = "효과음 옵션.",

	["Use sounds"] = "효과음 사용",
	["Toggle sounds on or off."] = "효과음을 켜거나 끔.",
	["Default only"] = "기본음",
	["Use only the default sound."] = "기본음만 사용.",
} end)

L:RegisterTranslations("deDE", function() return {
	["Sounds"] = "Sound",
	["Options for sounds."] = "Optionen f\195\188r Sound.",
	["Use sounds"] = "Sound nutzen",
	["Toggle sounds on or off."] = "Sound aktivieren/deaktivieren.",
	["Default only"] = "Nur Standard",
	["Use only the default sound."] = "Nur Standard Sound.",
} end)

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsSound = BigWigs:NewModule(L["Sounds"])
BigWigsSound.defaultDB = {
	defaultonly = false,
	sound = true,
	victory = VICTORY_DEFAULT,
}
BigWigsSound.consoleCmd = L["sounds"]
BigWigsSound.consoleOptions = {
	type = "group",
	name = L["Sounds"],
	desc = L["Options for sounds."],
	args = {
		[L["toggle"]] = {
			type = "toggle",
			name = L["Sounds"],
			desc = L["Toggle sounds on or off."],
			get = function() return BigWigsSound.db.profile.sound end,
			set = function(v)
				BigWigsSound.db.profile.sound = v
				BigWigs:ToggleModuleActive(L["Sounds"], v)
			end,
		},
		[L["default"]] = {
			type = "toggle",
			name = L["Default only"],
			desc = L["Use only the default sound."],
			get = function() return BigWigsSound.db.profile.defaultonly end,
			set = function(v) BigWigsSound.db.profile.defaultonly = v end,
		},
		victory = {
			type = "text",
			name = L["Victory sound"],
			desc = L["The sound played when a boss dies."],
			validate = victorySounds,
			guiChoices = victoryChoices,
			get = function() return BigWigsSound.db.profile.victory end,
			set = function(v) BigWigsSound.db.profile.victory = v end,
			disabled = function() return not BigWigsSound.db.profile.sound or BigWigsSound.db.profile.defaultonly end,
		},
	}
}

------------------------------
--      Initialization      --
------------------------------

function BigWigsSound:OnEnable()
	self:RegisterEvent("BigWigs_Message")
	self:RegisterEvent("BigWigs_Sound")
end
function BigWigsSound:OnDisable()
	BigWigs:DebugMessage("OnDisable")
end

function BigWigsSound:BigWigs_Message(text, color, noraidsay, sound, broadcastonly)
	if self.db.profile.sound then
		if not text or sound == false or broadcastonly then return end

		if sound == "Victory" and not self.db.profile.defaultonly then
			local v = self.db.profile.victory
			if not victoryValid[v] then v = VICTORY_DEFAULT end
			if v ~= VICTORY_NONE then PlaySoundFile(VICTORY_DIR .. v) end
			return
		end

		if sounds[sound] and not self.db.profile.defaultonly then PlaySoundFile(sounds[sound])
		else BigWigsK5Compat:PlayRaidWarningSound() end
	end
end

function BigWigsSound:BigWigs_Sound( sound )
	if self.db.profile.sound then
		if sounds[sound] and not self.db.profile.defaultonly then
			PlaySoundFile(sounds[sound])
		else
			BigWigsK5Compat:PlayRaidWarningSound()
		end
	end
end
