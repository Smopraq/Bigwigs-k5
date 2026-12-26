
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
local victorySounds = {
	"lekkerwinnen.mp3",
	"1.ogg", "2.ogg", "3.ogg", "4.ogg", "5.ogg", "6.ogg", "7.ogg", "8.ogg", "9.ogg", "10.ogg",
	"21.mp3", "22.mp3", "23.mp3",
	"Alarm.mp3", "Alert.mp3", "bandage.wav", "beep.mp3", "Beware.wav", "divine.wav",
	"dontlootgetaway.mp3", "eat.mp3", "fire.mp3", "goforbuff.wav", "gogogo.mp3",
	"healthstone.wav", "hide.mp3", "iceblock.wav", "incoming.mp3", "Info.ogg",
	"laststand.mp3", "Long.mp3", "meleeout.mp3", "potion.wav", "potionandbandage.wav",
	"RunAway.wav", "shieldwall.mp3", "stacks.mp3", "stopcasting.mp3", "Victory.mp3",
	"None",
}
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
			order = 1,
			get = function() return BigWigsSound.db.profile.sound end,
			set = function(v)
				BigWigsSound.db.profile.sound = v
				BigWigs:ToggleModuleActive(L["Sounds"], v)
			end,
		},
		[L["default"]] = {
			type = "toggle",
			name = L["Default only"],
			guiName = "Default sound only",
			desc = L["Use only the default sound."],
			order = 2,
			get = function() return BigWigsSound.db.profile.defaultonly end,
			set = function(v) BigWigsSound.db.profile.defaultonly = v end,
		},
		victory = {
			type = "text",
			name = L["Victory sound"],
			desc = L["The sound played when a boss dies."],
			order = 3,
			validate = victorySounds,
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
