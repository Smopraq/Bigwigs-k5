
assert( BigWigs, "BigWigs not found!")


------------------------------
--      Are you local?      --
------------------------------

local L = AceLibrary("AceLocale-2.2"):new("BigWigsBars")
local TL = AceLibrary("AceLocale-2.2"):new("BigWigsCustomBar")

local paint = AceLibrary("PaintChips-2.0")
local minscale, maxscale = 0.25, 2
local candybar = AceLibrary("CandyBar-2.1")

local surface = AceLibrary("Surface-1.0")

local count = 1

-- Skinned bar style constants (Sleek, Slim, Icon timer).
-- Fonts that exist in both clients: 1.12.1 Interface\FrameXML\Fonts.xml and 1.14.2 framexml/sharedxml.
local FONTS = {
	["Arial Narrow"] = "Fonts\\ARIALN.TTF",
	["Friz Quadrata"] = "Fonts\\FRIZQT__.TTF",
	["Morpheus"] = "Fonts\\MORPHEUS.TTF",
	["Skurri"] = "Fonts\\skurri.ttf",
}
local FONT_LIST = {"Arial Narrow", "Friz Quadrata", "Morpheus", "Skurri"}
-- Font flags: both WoW.exe (1.12.1) and WowClassic.exe (1.14.2) contain the flag name THICKOUTLINE.
local OUTLINE_FLAGS = {["Thin"] = "OUTLINE", ["Thick"] = "THICKOUTLINE"}
local STYLE_LIST = {"Sleek", "Slim", "Icon timer", "Classic"}
local SKINNED = {["Sleek"] = true, ["Slim"] = true, ["Icon timer"] = true}
local function IsSkinned(style) return SKINNED[style] end
-- Oldskool skin (Gui/ConfigWindow.lua C.Oldskool): the bars are drawn as the original BigWigs drew them, CandyBar's own
-- layout with the BantoBar texture and the red flash. The saved style and texture stay as they are.
local function Oldskool() return BigWigsK5Config.Oldskool() end
local function BarStyle() if Oldskool() then return "Classic" end return BigWigsBars.db.profile.style end
local function BarTexture() if Oldskool() then return "BantoBar" end return BigWigsBars.db.profile.texture end
local OUTLINE_LIST = {"None", "Thin", "Thick"}
local ICON_LIST = {"Left", "Right", "Hidden"}
local FLASH_LIST = {"Soft glow", "Pixel border", "Moving lines", "Shine", "Red flash"}

local new, del
do
	local cache = setmetatable({},{__mode="k"})
	function new()
		local t = next(cache)
		if t then
			cache[t] = nil
			return t
		else
			return {}
		end
	end
	function del(t)
		if not t then return nil end
		for k in pairs(t) do
			t[k] = nil
		end
		cache[t] = true
		return nil
	end
end

----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function() return {
	["Bars"] = true,

	["bars"] = true,

	["Options for the timer bars."] = true,
	["Show the bar anchor frame."] = true,
	["Set the bar scale."] = true,
	["Group upwards"] = true,
	["Toggle bars grow upwards/downwards from anchor."] = true,

	["Timer bars"] = true,
	["Show anchor"] = true,
	["Grow bars upwards"] = true,
	["Scale"] = true,
	["Bar scale"] = true,

	["Bars now grow %2$s"] = true,
	["Bars now grow %s"] = true,
	["Scale is set to %s"] = true,
	["Scale is set to %2$s"] = true,

	["Up"] = true,
	["Down"] = true,

	["Test"] = true,
	["Close"] = true,

	["Texture"] = true,
	["Set the texture for the timerbars."] = true,




	["Reset position"] = true,
	["Reset the anchor position, moving it to the center of your screen."] = true,
	["Reverse"] = true,
	["Toggles if bars are reversed (fill up instead of emptying)."] = true,
	["Emphasize"] = true,
	["Emphasize bars that are close to completion (<10sec). Also note that bars started at less than 15 seconds initially will be emphasized right away."] = true,
	["Enable"] = true,
	["Enables emphasizing bars."] = true,
	["Flash"] = true,
	["Flashes the background red for bars that are emphasized."] = true,
	["Move"] = true,
	["Move bars that are emphasized to a second anchor."] = true,
	["Set the scale for emphasized bars."] = true,
	["Emphasize Bars"] = true,
	["Enable IntervalBars"] = true,
	["Keep timers visible untill the timed event happens"] = true,
} end)

L:RegisterTranslations("deDE", function() return {
	["Bars"] = "Anzeigebalken",

	["bars"] = "balken",

	["Options for the timer bars."] = "Optionen für die Timer Anzeigebalken.",
	["Show the bar anchor frame."] = "Verankerung der Anzeigebalken anzeigen.",
	["Set the bar scale."] = "Skalierung der Anzeigebalken wählen.",
	["Group upwards"] = "Nach oben fortsetzen",
	["Toggle bars grow upwards/downwards from anchor."] = "Anzeigebalken von der Verankerung aus nach oben/unten fortsetzen.",

	["Timer bars"] = "Timer Anzeigebalken",
	["Show anchor"] = "Verankerung anzeigen",
	["Grow bars upwards"] = "Anzeigebalken nach oben fortsetzen",
	["Scale"] = "Skalierung",
	["Bar scale"] = "Anzeigebalken Skalierung",

	["Bars now grow %2$s"] = "Anzeigebalken werden nun fortgesetzt nach: %2$s",
	["Scale is set to %2$s"] = "Skalierung jetzt: %2$s",

	["Up"] = "oben",
	["Down"] = "unten",

	["Test"] = "Test",
	["Close"] = "Schlie\195\159en",

	["Texture"] = "Textur",
	["Set the texture for the timerbars."] = "Textur der Anzeigebalken wählen.",




	["Reset position"] = "Position zurücksetzen",
	["Reset the anchor position, moving it to the center of your screen."] = "Die Verankerungsposition zurücksetzen (bewegt die Balken zur Mitte deines Interfaces).",
	["Reverse"] = "Umkehren",
	["Toggles if bars are reversed (fill up instead of emptying)."] = "Legt fest, ob sich die Anzeigebalken füllen oder leeren sollen.",
	["Emphasize"] = "Hervorheben",
	["Emphasize bars that are close to completion (<10sec). Also note that bars started at less than 15 seconds initially will be emphasized right away."] = "Anzeigebalken hervorheben die kurz vor Abschluss sind (<10sek). Anzeigebalken die mit einem Timer von weniger als 15 Sekunden starten werden von Beginn weg als hervorgehobene Balken dargestellt.",
	["Enable"] = "Aktivieren",
	["Enables emphasizing bars."] = "Aktiviert hervorgehobene Anzeigebalken.",
	["Flash"] = "Blinken",
	["Flashes the background red for bars that are emphasized."] = "Lässt den Hintergrund von hervorgehobenen Anzeigebalken rot blinken.",
	["Move"] = "Bewegen",
	["Move bars that are emphasized to a second anchor."] = "Hervorgehobene Anzeigebalken zu einem zweiten Ankerpunkt bewegen.",
	["Set the scale for emphasized bars."] = "Die Skalierung für hervorgehobene Anzeigebalken festlegen.",
	["Emphasize Bars"] = "Hervorgehobene Balken",
} end)

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsBars = BigWigs:NewModule(L["Bars"])
BigWigsBars.revision = tonumber(string.sub("$Revision: 20004 $", 12, -3))
BigWigsBars.defaultDB = {
	growup = false,
	scale = 1.0,
	opacity = 1.0, -- section opacity (Ctrl + mouse wheel over the anchor), 0.2 to 1
	texture = "K5 Sheen",

	-- Bar style (skinned styles, see "Skinned bar styles" below).
	style = "Sleek",
	font = "Friz Quadrata",
	fontSize = 14,
	outline = "Thin",
	barHeight = 22,
	barSpacing = 3,
	iconSide = "Left",
	spark = true,
	glowColor = {0.30, 0.68, 1.00},
	flashStyle = "Soft glow",

	posx = nil,
	posy = nil,

	emphasize = true,
	emphasizeMove = true,
	emphasizeFlash = true,
	emphasizePosX = nil,
	emphasizePosY = nil,
	emphasizeScale = 1.5,
	emphasizeOpacity = 1.0,
	emphasizeGrowup = false,

	duration = 0.5,

	width = nil,
	height = nil,
	reverse = nil,
	intervalbar = true,
}
BigWigsBars.consoleCmd = L["bars"]

local function getOption(key)
	if key == "anchor" then
		return BigWigsBars.frames.anchor and BigWigsBars.frames.anchor:IsShown()
	else
		return BigWigsBars.db.profile[key]
	end
end
local function setOption(key, value)
	if key == "anchor" then
		if value then
			BigWigsBars:BigWigs_ShowAnchors()
		else
			BigWigsBars:BigWigs_HideAnchors()
		end
	else
		BigWigsBars.db.profile[key] = value
	end
	if key == "growup" and BigWigsBars.frames.anchor then
		BigWigsBars:SetCandyBarGroupPoint("BigWigsGroup", value and "BOTTOM" or "TOP", BigWigsBars.frames.anchor, value and "TOP" or "BOTTOM", 0, 0)
		BigWigsBars:SetCandyBarGroupGrowth("BigWigsGroup", value)
	elseif key == "emphasizeGrowup" and BigWigsBars.frames.emphasizeAnchor then
		BigWigsBars:SetCandyBarGroupPoint("BigWigsEmphasizedGroup", value and "BOTTOM" or "TOP", BigWigsBars.frames.emphasizeAnchor, value and "TOP" or "BOTTOM", 0, 0)
		BigWigsBars:SetCandyBarGroupGrowth("BigWigsEmphasizedGroup", value)
	end
end
local function shouldDisableEmphasizeOption()
	return not BigWigsBars.db.profile.emphasize
end
local function notSkinned()
	return not IsSkinned(BarStyle())
end
local function setStyleOption(key, value)
	BigWigsBars.db.profile[key] = value
	BigWigsBars:RestyleBars()
end

BigWigsBars.consoleOptions = {
	type = "group",
	name = L["Bars"],
	desc = L["Options for the timer bars."],
	args   = {
		anchor = {
			type = "execute",
			name = L["Show anchor"],
			guiStage = true, -- options window: beside the sample bars
			desc = L["Show the bar anchor frame."],
			order = 1,
			func = function() BigWigsBars:BigWigs_ShowAnchors() end,
		},
		reset = {
			type = "execute",
			name = L["Reset position"],
			guiStage = true,
			danger = true,
			desc = L["Reset the anchor position, moving it to the center of your screen."],
			order = 2,
			func = function() BigWigsBars:ResetAnchor() end,
		},
		spacer = {
			type = "header",
			name = " ",
			order = 10,
		},
		intervalbar = {
			type = "toggle",
			name = L["Enable IntervalBars"],
			guiName = "Keep range bars",
			desc = "Bars with a from-to time stay on screen until the latest moment of the cast.",
			order = 12,
			get = function() return BigWigsBars.db.profile.intervalbar end,
			set = function(v) BigWigsBars.db.profile.intervalbar = v end,
		},
		growup = {
			type = "toggle",
			name = L["Grow bars upwards"],
			desc = L["Toggle bars grow upwards/downwards from anchor."],
			order = 13,
			get = function() return BigWigsBars.db.profile.growup end,
			set = function(v)
				BigWigsBars.db.profile.growup = v
				BigWigsBars:SetCandyBarGroupPoint("BigWigsGroup", v and "BOTTOM" or "TOP", BigWigsBars.frames.anchor, v and "TOP" or "BOTTOM", 0, 0)
				BigWigsBars:SetCandyBarGroupGrowth("BigWigsGroup", v)
			end,
			message = L["Bars now grow %2$s"],
			current = L["Bars now grow %2$s"],
			map = {[true] = L["Up"], [false] = L["Down"]},
		},
		reverse = {
			type = "toggle",
			name = L["Reverse"],
			guiName = "Bars fill up",
			desc = L["Toggles if bars are reversed (fill up instead of emptying)."],
			order = 14,
			get = function() return BigWigsBars.db.profile.reverse end,
			set = function(v) BigWigsBars.db.profile.reverse = v end,
		--passValue = "reverse",
		},
		scale = {
			type = "range",
			name = L["Bar scale"],
			desc = L["Set the bar scale."],
			order = 15,
			min = 0.2,
			max = 2.0,
			step = 0.1,
			get = function() return BigWigsBars.db.profile.scale end,
			set = function(v) BigWigsBars.db.profile.scale = v BigWigsBars:ApplyScale() end,
		},
		texture = {
			type = "text",
			name = L["Texture"],
			desc = L["Set the texture for the timerbars."],
			order = 16,
			get = function() return BigWigsBars.db.profile.texture end,
			set = function(v) BigWigsBars.db.profile.texture = v; BigWigsBars:RestyleBars() end,
			validate = surface:List(),
			disabled = Oldskool,
		},
		style = {
			type = "group",
			name = "Style",
			guiStage = true, -- options window: a page with the sample bars
			desc = "Look of the timer bars. Changes show at once on running bars and in config mode.",
			order = 17,
			args = {
				style = {
					type = "text",
					name = "Style",
					desc = "Sleek: dark bar with a border, drop shadow and full-height icon. Slim: name and time above a thin bar. Icon timer: large icon with the countdown on it. Classic: the original BigWigs look.",
					order = 1,
					validate = STYLE_LIST,
					get = function() return BigWigsBars.db.profile.style end,
					set = function(v) setStyleOption("style", v) end,
					disabled = Oldskool,
				},
				font = {
					type = "text",
					name = "Font",
					desc = "Font of the bar text.",
					order = 2,
					validate = FONT_LIST,
					get = function() return BigWigsBars.db.profile.font end,
					set = function(v) setStyleOption("font", v) end,
					disabled = notSkinned,
				},
				fontSize = {
					type = "range",
					name = "Font size",
					desc = "Size of the bar text.",
					order = 3,
					min = 8, max = 20, step = 1,
					get = function() return BigWigsBars.db.profile.fontSize end,
					set = function(v) setStyleOption("fontSize", v) end,
					disabled = notSkinned,
				},
				outline = {
					type = "text",
					name = "Text outline",
					desc = "Outline around the bar text.",
					order = 4,
					validate = OUTLINE_LIST,
					get = function() return BigWigsBars.db.profile.outline end,
					set = function(v) setStyleOption("outline", v) end,
					disabled = notSkinned,
				},
				barHeight = {
					type = "range",
					name = "Bar height",
					desc = "Height of a bar in pixels.",
					order = 5,
					min = 10, max = 40, step = 1,
					get = function() return BigWigsBars.db.profile.barHeight end,
					set = function(v) setStyleOption("barHeight", v) end,
					disabled = notSkinned,
				},
				barSpacing = {
					type = "range",
					name = "Bar spacing",
					desc = "Space between two bars in pixels.",
					order = 6,
					min = 0, max = 12, step = 1,
					get = function() return BigWigsBars.db.profile.barSpacing end,
					set = function(v) setStyleOption("barSpacing", v) end,
					disabled = notSkinned,
				},
				iconSide = {
					type = "text",
					name = "Icon",
					desc = "Show the spell icon left or right of the bar, or hide it.",
					order = 7,
					validate = ICON_LIST,
					get = function() return BigWigsBars.db.profile.iconSide end,
					set = function(v) setStyleOption("iconSide", v) end,
					disabled = notSkinned,
				},
				spark = {
					type = "toggle",
					name = "Spark",
					desc = "Show a thin light line at the end of the bar fill.",
					order = 8,
					get = function() return BigWigsBars.db.profile.spark end,
					set = function(v) setStyleOption("spark", v) end,
					disabled = notSkinned,
				},
				glowColor = {
					type = "color",
					name = "Glow color",
					desc = "Color of the pulsing halo on emphasized bars (flash style Glow).",
					order = 9,
					get = function() local c = BigWigsBars.db.profile.glowColor return c[1], c[2], c[3] end,
					set = function(r, g, b) setStyleOption("glowColor", {r, g, b}) end,
					disabled = notSkinned,
				},
			},
		},
		spacer2 = {
			type = "header",
			name = " ",
			order = 20,
		},
		emphasize = {
			type = "group",
			name = L["Emphasize"],
			guiStage = true,
			desc = L["Emphasize bars that are close to completion (<10sec). Also note that bars started at less than 15 seconds initially will be emphasized right away."],
			order = 21,
			args = {
				emphasize = {
					type = "toggle",
					name = L["Enable"],
					desc = L["Enables emphasizing bars."],
					get = function() return BigWigsBars.db.profile.emphasize end,
					set = function(v) BigWigsBars.db.profile.emphasize = v end,
					order = 1,
				},
				growup = {
					type = "toggle",
					name = L["Grow bars upwards"],
					desc = L["Toggle bars grow upwards/downwards from anchor."],
					order = 2,
					get = function() return BigWigsBars.db.profile.emphasizeGrowup end,
					set = function(v)
						BigWigsBars.db.profile.emphasizeGrowup = v
						BigWigsBars:SetCandyBarGroupPoint(BigWigsBars.frames.emphasizeAnchor.candyBarGroupId, v and "BOTTOM" or "TOP", BigWigsBars.frames.emphasizeAnchor, v and "TOP" or "BOTTOM", 0, 0)
						BigWigsBars:SetCandyBarGroupGrowth(BigWigsBars.frames.emphasizeAnchor.candyBarGroupId, v)
					end,
					disabled = shouldDisableEmphasizeOption,
				},
				flash = {
					type = "toggle",
					name = L["Flash"],
					desc = L["Flashes the background red for bars that are emphasized."],
					get = function() return BigWigsBars.db.profile.emphasizeFlash end,
					set = function(v) BigWigsBars.db.profile.emphasizeFlash = v end,
					disabled = shouldDisableEmphasizeOption,
					order = 3,
				},
				move = {
					type = "toggle",
					name = L["Move"],
					desc = L["Move bars that are emphasized to a second anchor."],
					get = function() return BigWigsBars.db.profile.emphasizeMove end,
					set = function(v) BigWigsBars.db.profile.emphasizeMove = v end,
					disabled = shouldDisableEmphasizeOption,
					order = 4,
				},
				scale = {
					type = "range",
					name = L["Bar scale"],
					desc = L["Set the scale for emphasized bars."],
					min = 0.2,
					max = 2.0,
					step = 0.1,
					get = function() return BigWigsBars.db.profile.emphasizeScale end,
					set = function(v) BigWigsBars.db.profile.emphasizeScale = v BigWigsBars:ApplyScale() end,
					disabled = function()
						if not BigWigsBars.db.profile.emphasizeMove then return true end
						return shouldDisableEmphasizeOption()
					end,
					order = 5,
				},
				flashStyle = {
					type = "text",
					name = "Flash style",
					desc = "How emphasized bars are highlighted. Soft glow, Pixel border, Moving lines and Shine use the glow color and need the Sleek, Slim or Icon timer style. Red flash: the classic red background flash.",
					order = 6,
					validate = FLASH_LIST,
					get = function() return BigWigsBars.db.profile.flashStyle end,
					set = function(v) setStyleOption("flashStyle", v) end,
					disabled = function()
						if not BigWigsBars.db.profile.emphasizeFlash or not IsSkinned(BarStyle()) then return true end
						return shouldDisableEmphasizeOption()
					end,
				},
			},
		},
	},
}


------------------------------
--      Initialization      --
------------------------------

function BigWigsBars:OnRegister()
	self.consoleOptions.args.texture.validate = surface:List()
	self:RegisterEvent("Surface_Registered", function()
		self.consoleOptions.args.texture.validate = surface:List()
	end)
end

function BigWigsBars:OnEnable()
	if not surface:Fetch(self.db.profile.texture) then self.db.profile.texture = "K5 Sheen" end
	-- Once: the old "Modern" style becomes Sleek, and the hard-to-read Arial Narrow becomes Friz Quadrata.
	if not self.db.profile.stylesMigrated then
		if self.db.profile.style == "Modern" or not IsSkinned(self.db.profile.style) and self.db.profile.style ~= "Classic" then self.db.profile.style = "Sleek" end
		if self.db.profile.font == "Arial Narrow" then self.db.profile.font = "Friz Quadrata" end
		self.db.profile.stylesMigrated = true
	end
	-- The flash style "Glow" was renamed "Soft glow".
	if self.db.profile.flashStyle == "Glow" then self.db.profile.flashStyle = "Soft glow" end
	self.frames = {}
	self:SetupFrames()
	self:SetupFrames(true)
	self:RegisterEvent("BigWigs_ShowAnchors")
	self:RegisterEvent("BigWigs_HideAnchors")
	self:RegisterEvent("BigWigs_StartBar")
	self:RegisterEvent("BigWigs_StopBar")
	self:RegisterEvent("BigWigs_StartCounterBar")
	self:RegisterEvent("BigWigs_StopCounterBar")
	self:RegisterEvent("BigWigs_SetCounterBar")
	self:RegisterEvent("BigWigs_StartHPBar")
	self:RegisterEvent("BigWigs_StopHPBar")
	self:RegisterEvent("BigWigs_SetHPBar")
	self:RegisterEvent("BigWigs_StartIntervalBar")
	self:RegisterEvent("Ace2_AddonDisabled") -- a module that is turned off takes its bars with it
	if not self:IsEventRegistered("Surface_Registered") then
		self:RegisterEvent("Surface_Registered", function()
			self.consoleOptions.args[L["Texture"]].validate = surface:List()
		end)
	end

	if self.frames.emphasizeAnchor then
		self.frames.emphasizeAnchor.flashTimers = new()
		self.frames.emphasizeAnchor.emphasizeTimers = new()
		self.frames.emphasizeAnchor.moduleBars = new()
		self.frames.emphasizeAnchor.movingBars = new()
	end
end

function BigWigsBars:OnDisable()
	self:BigWigs_HideAnchors()

	if self.frames.emphasizeAnchor then
		self.frames.emphasizeAnchor.flashTimers = del(self.frames.emphasizeAnchor.flashTimers)
		self.frames.emphasizeAnchor.emphasizeTimers = del(self.frames.emphasizeAnchor.emphasizeTimers)
		self.frames.emphasizeAnchor.moduleBars = del(self.frames.emphasizeAnchor.moduleBars)
		self.frames.emphasizeAnchor.movingBars = del(self.frames.emphasizeAnchor.movingBars)
	end
end


------------------------------
--      Event Handlers      --
------------------------------
local barCache = {
	-- [i] = {text, module}
	}
function BigWigsBars:Disable(module)
	if self.frames.emphasizeAnchor and self.frames.emphasizeAnchor.moduleBars[module] then
		if self.frames.emphasizeAnchor.emphasizeTimers[module] then
			for k, v in pairs(self.frames.emphasizeAnchor.emphasizeTimers[module]) do
				self:CancelScheduledEvent(v)
				self.frames.emphasizeAnchor.emphasizeTimers[module][k] = nil
			end
		end

		if self.frames.emphasizeAnchor.flashTimers[module] then
			for k, v in pairs(self.frames.emphasizeAnchor.flashTimers[module]) do
				self:CancelScheduledEvent(v)
				self.frames.emphasizeAnchor.flashTimers[module][k] = nil
			end
		end

		for k in pairs(self.frames.emphasizeAnchor.moduleBars[module]) do
			if self.frames.emphasizeAnchor.movingBars[k] then
				self.frames.emphasizeAnchor.movingBars[k] = del(self.frames.emphasizeAnchor.movingBars[k])
			end
			self:UnregisterCandyBar(k)
			self.frames.emphasizeAnchor.moduleBars[module][k] = nil
		end

		if not next(self.frames.emphasizeAnchor.movingBars) then
			self:CancelScheduledEvent("BigWigsBarMover")
		end
	else
		-- Only this module's bars: a module that started no bar (so has no moduleBars entry) used to stop
		-- every bar of every other module here, e.g. the Razorgore "Eggs destroyed" bar mid-fight.
		local keep = {}
		for i=1, table.getn(barCache) do
			if barCache[i][2] == module and module ~= BigWigs:GetModule(TL["Custom Bars"]) then
				BigWigsBars:BigWigs_StopBar(barCache[i][2], barCache[i][1])
			else
				table.insert(keep, barCache[i])
			end
		end
		barCache = keep
	end
end

function BigWigsBars:Ace2_AddonDisabled(module)
	BigWigsBars:Disable(module)
end

-- Stops the module's bars that were started in another zone than this one, except its keepBars.
-- Returns true when there were any.
function BigWigsBars:StopZoneBars(module, zone)
	local bars = self.frames and self.frames.emphasizeAnchor and self.frames.emphasizeAnchor.moduleBars
	if not bars or not bars[module] then return end
	local stopped
	for id, startZone in pairs(bars[module]) do
		local text = string.sub(id, string.len("BigWigsBar ") + 1)
		if startZone ~= zone and not (module.keepBars and module.keepBars[text]) then
			self:BigWigs_StopBar(module, text)
			stopped = true
		end
	end
	return stopped
end

function BigWigsBars:BigWigs_ShowAnchors()
	if not self.frames.anchor then self:SetupFrames() end
	self.frames.anchor:Show()

	if self.db.profile.emphasize and self.db.profile.emphasizeMove then
		if not self.frames.emphasizeAnchor then self:SetupFrames(true) end
		self.frames.emphasizeAnchor:Show()
	end
end


function BigWigsBars:BigWigs_HideAnchors()
	if not self.frames.anchor then return end
	self.frames.anchor:Hide()

	if self.frames.emphasizeAnchor then
		self.frames.emphasizeAnchor:Hide()
	end
end


-----------------------------------------------------------------------
--    Skinned bar styles: Sleek, Slim, Icon timer
--    Skins drawn on top of the CandyBar-2.1 bar frames
--    (Libs\CandyBar-2.1\CandyBar-2.1.lua AcquireBarFrame). The library itself is not changed.
--    Bar spacing: CandyBar stacks bars by their height (UpdateGroup), so the CandyBar height is
--    the row height + barSpacing and the visible row is drawn in the top pixels.
--    Soft edges (drop shadow, emphasized glow) use Textures\k5glow.tga as a 9-slice (Glow9).
--    Lua 5.0 syntax only.
-----------------------------------------------------------------------
local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local SKIN_BG = {0.05, 0.055, 0.07, 0.85}
local BORDER = {0, 0, 0, 1}
local ICON_GAP = 3 -- pixels between the icon and the bar
local SLIM_BAR = 5 -- thickness of the Slim bar
local SHADOW = 5 -- drop shadow size
local HALO = 10 -- emphasized soft glow size

local skinned = {} -- [bar id] = bar frame with a skin
local glowing = {} -- [bar id] = true while the emphasized halo is on
local driver

-- Solid color texture. 1.14.2 SetColorTexture, 1.12.1 SetTexture(r, g, b, a) (same as Gui\ConfigWindow.lua Solid).
local function Solid(t, r, g, b, a)
	if t.SetColorTexture then
		t:SetColorTexture(r, g, b, a or 1)
	else
		t:SetTexture(r, g, b, a or 1)
	end
end

-- Four textures forming a rectangle outline around frame "area": outer edge "off" pixels
-- outside the area, "th" pixels thick.
local function Ring(parent, area, off, th)
	local r = {}
	local t = parent:CreateTexture(nil, "OVERLAY")
	t:SetPoint("TOPLEFT", area, "TOPLEFT", -off, off)
	t:SetPoint("TOPRIGHT", area, "TOPRIGHT", off, off)
	t:SetHeight(th)
	r[1] = t
	t = parent:CreateTexture(nil, "OVERLAY")
	t:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", -off, -off)
	t:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", off, -off)
	t:SetHeight(th)
	r[2] = t
	t = parent:CreateTexture(nil, "OVERLAY")
	t:SetPoint("TOPLEFT", area, "TOPLEFT", -off, off - th)
	t:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", -off, -off + th)
	t:SetWidth(th)
	r[3] = t
	t = parent:CreateTexture(nil, "OVERLAY")
	t:SetPoint("TOPRIGHT", area, "TOPRIGHT", off, off - th)
	t:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", off, -off + th)
	t:SetWidth(th)
	r[4] = t
	return r
end

-- Emphasized bar effects. Textures\k5glow.tga is a 32x32 white radial falloff (opaque centre).
-- Glow9 draws it as a 9-slice just outside frame "area": the four quadrants are the rounded
-- corners, the centre texel row/column stretched gives the four edges, so the glow follows the
-- border exactly with curved corners and nothing outside the corners.
local GLOW = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5glow"
local GC0, GC1 = 15.5 / 32, 16.5 / 32 -- centre texel row/column of k5glow
local GLOW_SLICES = {
	-- point on the texture, point on the area, texcoord left, right, top, bottom, kind (c corner, h top/bottom, v left/right)
	{"BOTTOMRIGHT", "TOPLEFT", 0, 0.5, 0, 0.5, "c"},
	{"BOTTOMLEFT", "TOPRIGHT", 0.5, 1, 0, 0.5, "c"},
	{"TOPRIGHT", "BOTTOMLEFT", 0, 0.5, 0.5, 1, "c"},
	{"TOPLEFT", "BOTTOMRIGHT", 0.5, 1, 0.5, 1, "c"},
}
local function Glow9(parent, layer, area, size)
	local s = {}
	local i, d, t
	for i = 1, 4 do
		d = GLOW_SLICES[i]
		t = parent:CreateTexture(nil, layer)
		t:SetTexture(GLOW)
		t:SetTexCoord(d[3], d[4], d[5], d[6])
		t:SetPoint(d[1], area, d[2], 0, 0)
		t:SetWidth(size)
		t:SetHeight(size)
		s[i] = t
	end
	t = parent:CreateTexture(nil, layer) -- top
	t:SetTexture(GLOW)
	t:SetTexCoord(GC0, GC1, 0, 0.5)
	t:SetPoint("BOTTOMLEFT", area, "TOPLEFT", 0, 0)
	t:SetPoint("BOTTOMRIGHT", area, "TOPRIGHT", 0, 0)
	t:SetHeight(size)
	s[5] = t
	t = parent:CreateTexture(nil, layer) -- bottom
	t:SetTexture(GLOW)
	t:SetTexCoord(GC0, GC1, 0.5, 1)
	t:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, 0)
	t:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, 0)
	t:SetHeight(size)
	s[6] = t
	t = parent:CreateTexture(nil, layer) -- left
	t:SetTexture(GLOW)
	t:SetTexCoord(0, 0.5, GC0, GC1)
	t:SetPoint("TOPRIGHT", area, "TOPLEFT", 0, 0)
	t:SetPoint("BOTTOMRIGHT", area, "BOTTOMLEFT", 0, 0)
	t:SetWidth(size)
	s[7] = t
	t = parent:CreateTexture(nil, layer) -- right
	t:SetTexture(GLOW)
	t:SetTexCoord(0.5, 1, GC0, GC1)
	t:SetPoint("TOPLEFT", area, "TOPRIGHT", 0, 0)
	t:SetPoint("BOTTOMLEFT", area, "BOTTOMRIGHT", 0, 0)
	t:SetWidth(size)
	s[8] = t
	return s
end
BigWigsBars.K5Glow9 = Glow9 -- also used by Plugins\WarningSign.lua (Glow icon style)

-- Show, alpha and color for any list of textures (Lua 5.0: table.getn, no # operator).
local function PartsShow(list, show)
	for i = 1, table.getn(list) do
		if show then list[i]:Show() else list[i]:Hide() end
	end
end

local function PartsAlpha(list, a)
	for i = 1, table.getn(list) do list[i]:SetAlpha(a) end
end

local function PartsColor(list, c, a, blend)
	for i = 1, table.getn(list) do
		list[i]:SetVertexColor(c[1], c[2], c[3], a)
		list[i]:SetBlendMode(blend)
	end
end

-- Moving lines: one piece of a line on side "side" (1 top, 2 right, 3 bottom, 4 left, clockwise
-- from the top left corner), from distance a to b along that side, "o" pixels outside "area".
local function SidePiece(t, side, a, b, area, o, th)
	if b - a < 0.5 then
		t:Hide()
		return
	end
	t:ClearAllPoints()
	if side == 1 then
		t:SetPoint("TOPLEFT", area, "TOPLEFT", -o + a, o)
		t:SetWidth(b - a)
		t:SetHeight(th)
	elseif side == 2 then
		t:SetPoint("TOPRIGHT", area, "TOPRIGHT", o, o - a)
		t:SetWidth(th)
		t:SetHeight(b - a)
	elseif side == 3 then
		t:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", o - a, -o)
		t:SetWidth(b - a)
		t:SetHeight(th)
	else
		t:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", -o, -o + a)
		t:SetWidth(th)
		t:SetHeight(b - a)
	end
	t:Show()
end

-- Remainder of a / b for b > 0, without relying on math.mod or math.fmod.
local function Mod(a, b)
	return a - math.floor(a / b) * b
end

local LINES = 6 -- moving lines per bar
local LINE_TH = 2 -- line thickness
local LINE_OFF = 2 -- outer edge of the lines, pixels outside the border
local LINE_LAP = 3 -- seconds for one lap around the bar

-- Places the moving lines of skin "k" for time "now".
local function PlaceLines(k, now)
	local area = k.all
	local l, r, t, b = area:GetLeft(), area:GetRight(), area:GetTop(), area:GetBottom()
	if not l or not r or not t or not b then return end
	local o = LINE_OFF
	local W, H = r - l + 2 * o, t - b + 2 * o
	local len = {W, H, W, H}
	local P = 2 * W + 2 * H
	local L = math.min(P / (LINES * 2.5), H - 1)
	local i, s, side, e
	for i = 1, LINES do
		s = Mod(now / LINE_LAP * P + (i - 1) * P / LINES, P)
		e = s + L
		side = 1
		while s >= len[side] do
			s = s - len[side]
			e = e - len[side]
			side = side + 1
		end
		if e <= len[side] then
			SidePiece(k.lines[i * 2 - 1], side, s, e, area, o, LINE_TH)
			k.lines[i * 2]:Hide()
		else
			SidePiece(k.lines[i * 2 - 1], side, s, len[side], area, o, LINE_TH)
			SidePiece(k.lines[i * 2], Mod(side, 4) + 1, 0, e - len[side], area, o, LINE_TH)
		end
	end
end

local SHINE_SWEEP = 0.9 -- seconds for the streak to cross the bar
local SHINE_PAUSE = 0.9 -- seconds between two sweeps

-- Places the shine streak of skin "k" over bar frame "f" for time "now"; the streak is cut
-- off at the bar ends with SetTexCoord (textures cannot be clipped on 1.12.1).
local function PlaceShine(k, f, now)
	local sb = f.statusbar
	local l, r, t, b = sb:GetLeft(), sb:GetRight(), sb:GetTop(), sb:GetBottom()
	if not l or not r or not t or not b then return end
	local Wb, Hb = r - l, t - b
	local bw = Hb * 2.5
	local p = Mod(now, SHINE_SWEEP + SHINE_PAUSE) / SHINE_SWEEP
	local x0 = -bw + p * (Wb + bw)
	local x1 = x0 + bw
	local c0, c1 = math.max(x0, 0), math.min(x1, Wb)
	if p > 1 or c1 - c0 < 1 then
		k.shine:Hide()
		return
	end
	k.shine:SetTexCoord((c0 - x0) / bw, (c1 - x0) / bw, GC0, GC1)
	k.shine:ClearAllPoints()
	k.shine:SetPoint("TOPLEFT", sb, "TOPLEFT", c0, 0)
	k.shine:SetPoint("BOTTOMLEFT", sb, "BOTTOMLEFT", c0, 0)
	k.shine:SetWidth(c1 - c0)
	k.shine:Show()
end

-- Hides every emphasized effect of skin "k".
local function EffectsOff(k)
	PartsShow(k.halo, false)
	PartsShow(k.pix, false)
	PartsShow(k.lines, false)
	PartsShow(k.thin, false)
	k.shine:Hide()
end

-- Turns the emphasized effect of the chosen flash style on for skin "k".
local function EffectsOn(k, style)
	EffectsOff(k)
	if style == "Pixel border" then
		PartsShow(k.pix, true)
	elseif style == "Moving lines" then
		PartsShow(k.thin, true)
	elseif style == "Shine" then
		PartsShow(k.thin, true)
	elseif style ~= "Red flash" then
		PartsShow(k.halo, true)
	end
end

local function RingColor(r, c, a)
	for i = 1, 4 do Solid(r[i], c[1], c[2], c[3], a) end
end

local function RingShow(r, show)
	for i = 1, 4 do
		if show then r[i]:Show() else r[i]:Hide() end
	end
end

-- Row height of a skinned bar. Icon timer uses a larger square icon, so its row is taller.
local function RowHeight(db)
	local H = db.barHeight or 22
	if db.style == "Icon timer" then H = math.floor(H * 1.4) end
	return H
end

-- What the sample bars in the options window need to know (Gui\ConfigWindow.lua C:UpdateStage). slim: the height of
-- the thin bar in the Slim style. The Classic style and the Oldskool skin have CandyBar's own size, font and icon.
function BigWigsBars:GetLook()
	local db = self.db.profile
	local style = BarStyle()
	local look = {texture = surface:Fetch(BarTexture()), reverse = db.reverse}
	if IsSkinned(style) then
		look.height, look.spacing = RowHeight(db), db.barSpacing or 0
		look.font, look.fontSize = FONTS[db.font] or FONTS["Friz Quadrata"], db.fontSize or 14
		look.outline = OUTLINE_FLAGS[db.outline]
		look.iconSide, look.spark = db.iconSide or "Left", db.spark
		look.bg = SKIN_BG
		look.slim = style == "Slim" and SLIM_BAR or nil
		look.iconTime = style == "Icon timer"
	else
		local def = candybar.var.defaults
		look.height, look.spacing = db.height or def.height, 0
		look.font, look.fontSize = GameFontHighlight:GetFont(), def.fontsize
		look.iconSide, look.spark = "Left", true
		look.bg = def.bgcolor
	end
	return look
end

-- One OnUpdate frame for all skinned bars: follows the CandyBar fade-out, copies the
-- time onto the icon (Icon timer) and pulses the halo.

-- Two soft-glowing bars stacked closer than two glow sizes: the facing top/bottom glow pieces
-- are hidden and the side pieces run on to the middle of the gap, so the two glows join into one
-- shape instead of adding up to a bright line between the bars.
local soft = {}
local function JoinGlows(n)
	local i, j, a, b, al, ar, ab, bl, br, bt, gap, h, ty, by, ea, eb
	for i = 1, n do
		soft[i].joinTop = nil
		soft[i].joinBottom = nil
	end
	-- Edges are compared in screen pixels (GetLeft/GetTop are in each frame's own scaled units,
	-- and a bar growing into the emphasized anchor has another scale than its neighbours).
	-- A bar that is still moving to the emphasized anchor never joins.
	for i = 1, n do
		a = soft[i]
		ea = a.all:GetEffectiveScale()
		al, ar, ab = a.all:GetLeft(), a.all:GetRight(), a.all:GetBottom()
		if al and ar and ab and not a.moving then
			al, ar, ab = al * ea, ar * ea, ab * ea
			for j = 1, n do
				b = soft[j]
				if b ~= a and not b.moving then
					eb = b.all:GetEffectiveScale()
					bl, br, bt = b.all:GetLeft(), b.all:GetRight(), b.all:GetTop()
					if bl and br and bt then
						bl, br, bt = bl * eb, br * eb, bt * eb
						if bl < ar and br > al then
							gap = ab - bt -- b is below a
							if gap >= 0 and gap < 2 * HALO * math.min(ea, eb) then
								a.joinBottom = gap / ea
								b.joinTop = gap / eb
							end
						end
					end
				end
			end
		end
	end
	for i = 1, n do
		a = soft[i]
		h = a.halo
		if a.joinTop then h[1]:Hide() h[2]:Hide() h[5]:Hide() else h[1]:Show() h[2]:Show() h[5]:Show() end
		if a.joinBottom then h[3]:Hide() h[4]:Hide() h[6]:Hide() else h[3]:Show() h[4]:Show() h[6]:Show() end
		ty = 0
		by = 0
		if a.joinTop then ty = a.joinTop / 2 end
		if a.joinBottom then by = -a.joinBottom / 2 end
		h[7]:ClearAllPoints()
		h[7]:SetPoint("TOPRIGHT", a.all, "TOPLEFT", 0, ty)
		h[7]:SetPoint("BOTTOMRIGHT", a.all, "BOTTOMLEFT", 0, by)
		h[8]:ClearAllPoints()
		h[8]:SetPoint("TOPLEFT", a.all, "TOPRIGHT", 0, ty)
		h[8]:SetPoint("BOTTOMLEFT", a.all, "BOTTOMRIGHT", 0, by)
	end
	for i = n + 1, table.getn(soft) do soft[i] = nil end
end

local function DriverUpdate()
	local nGlow = 0
	local now = GetTime()
	local pulse = 0.5 + 0.5 * math.sin(now * 5)
	local any = false
	for id, f in pairs(skinned) do
		local h = candybar.var.handlers[id]
		if not h or h.frame ~= f or not f.k5 or not f:IsShown() then
			skinned[id] = nil
		else
			any = true
			local k = f.k5
			local a = 1
			if h.fading and h.fadetime and h.fadetime > 0 then
				a = (h.fadetime - (h.fadeelapsed or 0)) / h.fadetime
				if a < 0 then a = 0 end
			end
			k:SetAlpha(a)
			if k.iconTimeOn then k.iconTime:SetText(f.timertext:GetText()) end
			if glowing[id] then
				local fs = BigWigsBars.db.profile.flashStyle
				if fs == "Pixel border" then
					PartsAlpha(k.pix, 0.35 + 0.65 * pulse)
				elseif fs == "Moving lines" then
					PlaceLines(k, now)
				elseif fs == "Shine" then
					PlaceShine(k, f, now)
				elseif fs ~= "Red flash" then
					PartsAlpha(k.halo, 0.30 + 0.70 * pulse)
					nGlow = nGlow + 1
					soft[nGlow] = k
					local ean = BigWigsBars.frames and BigWigsBars.frames.emphasizeAnchor
					k.moving = ean and ean.movingBars and ean.movingBars[id] and true or nil
				end
			end
		end
	end
	JoinGlows(nGlow)
	if not any then driver:Hide() end
end

driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", DriverUpdate)

-- Creates the skin parts on a bar frame once; pooled frames keep them.
local function Build(f)
	local k = CreateFrame("Frame", nil, f)
	k:SetAllPoints(f)
	k:SetFrameLevel(f.statusbar:GetFrameLevel() + 2)
	k.barBorder = Ring(k, f.statusbar, 1, 1)
	RingColor(k.barBorder, BORDER, BORDER[4])

	k.iconBox = CreateFrame("Frame", nil, k)
	k.icon = k.iconBox:CreateTexture(nil, "ARTWORK")
	k.icon:SetAllPoints(k.iconBox)
	k.iconBorder = Ring(k.iconBox, k.iconBox, 1, 1)
	RingColor(k.iconBorder, BORDER, BORDER[4])
	k.iconTime = k.iconBox:CreateFontString(nil, "OVERLAY")
	k.iconTime:SetPoint("CENTER", k.iconBox, "CENTER", 1, 0)

	k.all = CreateFrame("Frame", nil, k)
	-- Drop shadow and soft glow sit on a frame one level below the bar frames (level set in
	-- Layout), so they never draw over a neighbouring bar or icon. Both use the 9-slice k5glow
	-- (rounded corners, nothing past the corners).
	k.back = CreateFrame("Frame", nil, k)
	k.back:SetAllPoints(f)
	k.shadow = Glow9(k.back, "BACKGROUND", k.all, SHADOW)
	PartsColor(k.shadow, BORDER, 0.7, "BLEND")
	k.halo = Glow9(k.back, "BORDER", k.all, HALO)
	k.pix = Ring(k, k.all, 2, 2)
	k.thin = Ring(k, k.all, 1, 1)
	k.lines = {}
	for i = 1, LINES * 2 do
		k.lines[i] = k:CreateTexture(nil, "OVERLAY")
		k.lines[i]:SetTexture(FLAT)
	end
	k.shine = k:CreateTexture(nil, "OVERLAY")
	k.shine:SetTexture(GLOW)
	EffectsOff(k)
	f.k5 = k
end

-- Undoes the parts of the skin that CandyBar's AcquireBarFrame does not reset itself:
-- the skin frame, the text anchors (AcquireBarFrame adds a point without ClearAllPoints),
-- the hidden time text (Icon timer) and the spark color.
local function Unskin(f)
	if not f or not f.k5 then return end
	f.k5:Hide()
	f.k5.iconTimeOn = nil
	f.text:ClearAllPoints()
	f.timertext:ClearAllPoints()
	f.timertext:Show()
	f.spark:SetVertexColor(1, 1, 1, 1)
end

local function SetBarFont(fs, path, size, flags)
	if flags then fs:SetFont(path, size, flags) else fs:SetFont(path, size) end
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 1)
end

-- Lays out a started bar in the current skinned style.
local function Layout(id, h, f, db)
	if not f.k5 then Build(f) end
	local k = f.k5
	local style = db.style
	local H = RowHeight(db)
	local width = h.width or candybar.var.defaults.width
	local side = db.iconSide or "Left"
	local hasIcon = side ~= "Hidden" and h.icon
	local barX, iconX, total

	if side == "Left" then
		iconX, barX, total = 0, H + ICON_GAP, H + ICON_GAP + width
	elseif side == "Right" then
		iconX, barX, total = width + ICON_GAP, 0, width + ICON_GAP + H
	else
		barX, total = 0, width
	end

	f:SetWidth(total)
	f:SetHeight(H + (db.barSpacing or 0))

	-- Slim: a thin bar along the bottom of the row, the text above it.
	local barY, barH = 0, H
	if style == "Slim" then barY, barH = H - SLIM_BAR, SLIM_BAR end

	-- CandyBar's own square icon button is replaced by the cropped icon.
	f.icon:Hide()

	f.statusbarbg:ClearAllPoints()
	f.statusbarbg:SetPoint("TOPLEFT", f, "TOPLEFT", barX, -barY)
	f.statusbarbg:SetWidth(width)
	f.statusbarbg:SetHeight(barH)
	f.statusbar:ClearAllPoints()
	f.statusbar:SetPoint("TOPLEFT", f, "TOPLEFT", barX, -barY)
	f.statusbar:SetWidth(width)
	f.statusbar:SetHeight(barH)

	k.iconBox:ClearAllPoints()
	if hasIcon then
		k.iconBox:SetPoint("TOPLEFT", f, "TOPLEFT", iconX, 0)
		k.iconBox:SetWidth(H)
		k.iconBox:SetHeight(H)
		k.icon:SetTexture(h.icon)
		k.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		k.iconBox:Show()
	else
		k.iconBox:Hide()
	end

	-- Area of the drop shadow and the halo: icon and bar together (Slim: the bar only).
	k.all:ClearAllPoints()
	if hasIcon and side == "Left" and style ~= "Slim" then
		k.all:SetPoint("TOPLEFT", k.iconBox, "TOPLEFT", -1, 1)
		k.all:SetPoint("BOTTOMRIGHT", f.statusbar, "BOTTOMRIGHT", 1, -1)
	elseif hasIcon and side == "Right" and style ~= "Slim" then
		k.all:SetPoint("TOPLEFT", f.statusbar, "TOPLEFT", -1, 1)
		k.all:SetPoint("BOTTOMRIGHT", k.iconBox, "BOTTOMRIGHT", 1, -1)
	else
		k.all:SetPoint("TOPLEFT", f.statusbar, "TOPLEFT", -1, 1)
		k.all:SetPoint("BOTTOMRIGHT", f.statusbar, "BOTTOMRIGHT", 1, -1)
	end
	local lvl = f:GetFrameLevel() - 1
	if lvl < 0 then lvl = 0 end
	k.back:SetFrameLevel(lvl)
	PartsShow(k.shadow, style ~= "Slim")
	local c = db.glowColor or {0.30, 0.68, 1.00}
	PartsColor(k.halo, c, 0.9, "ADD")
	PartsColor(k.pix, c, 1, "BLEND")
	PartsColor(k.thin, c, 0.55, "BLEND")
	PartsColor(k.lines, c, 1, "BLEND")
	k.shine:SetVertexColor(0.6 + 0.4 * c[1], 0.6 + 0.4 * c[2], 0.6 + 0.4 * c[3], 0.55)
	k.shine:SetBlendMode("ADD")
	if glowing[id] then EffectsOn(k, db.flashStyle) else EffectsOff(k) end

	-- Text: name left, time right and a little larger.
	local path = FONTS[db.font] or FONTS["Friz Quadrata"]
	local size = db.fontSize or 14
	local flags = OUTLINE_FLAGS[db.outline]
	local tsize = size + 2
	local tw = tsize * 3.2
	SetBarFont(f.text, path, size, flags)
	SetBarFont(f.timertext, path, tsize, flags)
	f.text:ClearAllPoints()
	f.timertext:ClearAllPoints()
	f.text:SetJustifyH("LEFT")
	f.timertext:SetJustifyH("RIGHT")
	f.timertext:SetWidth(tw)
	if style == "Slim" then
		local th = H - SLIM_BAR - 1
		f.timertext:SetPoint("BOTTOMRIGHT", f.statusbar, "TOPRIGHT", 0, 1)
		f.timertext:SetHeight(th)
		f.text:SetPoint("BOTTOMLEFT", f.statusbar, "TOPLEFT", 1, 1)
		f.text:SetWidth(width - tw - 4)
		f.text:SetHeight(th)
	else
		f.timertext:SetPoint("RIGHT", f.statusbar, "RIGHT", -5, 0)
		f.timertext:SetHeight(H)
		f.text:SetPoint("LEFT", f.statusbar, "LEFT", 6, 0)
		f.text:SetWidth(width - tw - 14)
		f.text:SetHeight(H)
	end

	-- Icon timer: the time in large numbers on the icon, the bar shows only the name.
	k.iconTimeOn = style == "Icon timer" and hasIcon
	if k.iconTimeOn then
		SetBarFont(k.iconTime, path, math.floor(H * 0.45), OUTLINE_FLAGS["Thick"])
		k.iconTime:SetText(f.timertext:GetText())
		k.iconTime:Show()
		f.timertext:Hide()
		f.text:SetWidth(width - 12)
	else
		k.iconTime:Hide()
		f.timertext:Show()
	end

	-- Spark: a thin soft line at the end of the fill.
	if db.spark and not h.fading then
		f.spark:SetTexture(FLAT)
		f.spark:SetBlendMode("ADD")
		f.spark:SetVertexColor(1, 1, 1, 0.8)
		f.spark:SetWidth(2)
		f.spark:SetHeight(barH)
		f.spark:Show()
	else
		f.spark:Hide()
	end

	k:SetAlpha(1)
	k:Show()
	skinned[id] = f
	driver:Show()
end

-- Applies the current style to one started bar.
function BigWigsBars:SkinBar(id)
	local h = candybar.var.handlers[id]
	if not h or not h.frame then return end
	if not IsSkinned(BarStyle()) then return end
	Layout(id, h, h.frame, self.db.profile)
end

-- Bar height and background for the current style, applied before the bar frame is built.
function BigWigsBars:ApplyBarStyle(id, skin)
	local h = candybar.var.handlers[id]
	if not h then return end
	local db = self.db.profile
	if skin then
		self:SetCandyBarHeight(id, RowHeight(db) + (db.barSpacing or 0))
	elseif type(db.height) == "number" then
		self:SetCandyBarHeight(id, db.height)
	else
		h.height = nil
	end
	local custom = BigWigsColors and type(BigWigsColors) == "table" and BigWigsColors.db.profile.bgc
	if not custom then
		if skin then
			self:SetCandyBarBackgroundColorRGB(id, SKIN_BG[1], SKIN_BG[2], SKIN_BG[3], SKIN_BG[4])
		else
			h.bgcolor = nil
		end
	end
end

-- Bar scale = section scale (scale or emphasizeScale) x global scale (Gui\ConfigWindow.lua C.GlobalScale).
function BigWigsBars:NormalScale()
	return (self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale()
end

function BigWigsBars:EmphasizedScale()
	return (self.db.profile.emphasizeScale or 1) * BigWigsK5Config.GlobalScale()
end

-- Bar opacity = section opacity (opacity or emphasizeOpacity, set with Ctrl + mouse wheel over the anchor,
-- Gui\ConfigWindow.lua C.ScaleWheel). It is the alpha of the CandyBar bar frame itself, which neither
-- CandyBar-2.1 nor this file sets otherwise: the end fade, the red flash and the skins work on the bar's
-- child regions and frames, so they keep working on top of it.
function BigWigsBars:BarOpacity(emphasized)
	local v = emphasized and self.db.profile.emphasizeOpacity or self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

local function SetBarAlpha(id, a)
	local h = candybar.var.handlers[id]
	if h and h.frame then h.frame:SetAlpha(a) end
end

-- Sets the current opacity on every running BigWigs bar; moving bars get it from UpdateBars.
function BigWigsBars:ApplyOpacity()
	if not self.db then return end
	local normal, emph = self:BarOpacity(), self:BarOpacity(true)
	local ea = self.frames and self.frames.emphasizeAnchor
	local emGroup = ea and ea.candyBarGroupId
	for id, h in pairs(candybar.var.handlers) do
		if type(id) == "string" and string.find(id, "^BigWigsBar ") and h.frame then
			if not (ea and ea.movingBars and ea.movingBars[id]) then
				h.frame:SetAlpha((emGroup and h.group == emGroup) and emph or normal)
			end
		end
	end
end

-- Sets the current scale on every running BigWigs bar. Bars that are moving to the emphasized anchor
-- get the new start and stop scale and finish their move with it.
function BigWigsBars:ApplyScale()
	if not self.db then return end
	local normal, emph = self:NormalScale(), self:EmphasizedScale()
	local ea = self.frames and self.frames.emphasizeAnchor
	local emGroup = ea and ea.candyBarGroupId
	local groups = {}
	for id, h in pairs(candybar.var.handlers) do
		if type(id) == "string" and string.find(id, "^BigWigsBar ") and h.frame then
			local moving = ea and ea.movingBars and ea.movingBars[id]
			if moving then
				moving.startScale = normal
				moving.stopScale = emph
			else
				self:SetCandyBarScale(id, (emGroup and h.group == emGroup) and emph or normal)
				if h.group then groups[h.group] = true end
			end
		end
	end
	for g in pairs(groups) do candybar:UpdateGroup(g) end
end

-- Restyles every BigWigs bar that is registered now (option changes, config mode).
function BigWigsBars:RestyleBars()
	if not self.db then return end
	local skin = IsSkinned(BarStyle())
	local tex = surface:Fetch(BarTexture())
	local groups = {}
	for id, h in pairs(candybar.var.handlers) do
		if type(id) == "string" and string.find(id, "^BigWigsBar ") and h.frame then
			local f = h.frame
			local shown = f:IsShown()
			if tex then self:SetCandyBarTexture(id, tex) end
			self:ApplyBarStyle(id, skin)
			Unskin(f)
			candybar:AcquireBarFrame(id)
			if shown then f:Show() end
			if h.fading then f.spark:Hide() end
			if h.elapsed then candybar:Update(id) end
			if skin then Layout(id, h, f, self.db.profile) else skinned[id] = nil end
			if h.group then groups[h.group] = true end
		end
	end
	for g in pairs(groups) do candybar:UpdateGroup(g) end
end

-- Gui/ConfigWindow.lua C.ApplyAllSkins calls this when the Oldskool skin is switched.
function BigWigsBars:ApplySkin()
	self:RestyleBars()
end

function BigWigsBars:StartGlow(id)
	glowing[id] = true
	local f = skinned[id]
	if f and f.k5 then EffectsOn(f.k5, self.db.profile.flashStyle) end
end

function BigWigsBars:StopGlow(id)
	glowing[id] = nil
	local f = skinned[id]
	if f and f.k5 then EffectsOff(f.k5) end
end

function BigWigsBars:BigWigs_StartBar(module, text, time, icon, otherc, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	if not text or not time then return end
	local id = "BigWigsBar "..text
	if not self.frames.anchor then self:SetupFrames() end
	-- A restarted bar starts without the emphasized glow; FlashBar below may turn it on again.
	self:StopGlow(id)

	if self.frames.emphasizeAnchor then
		if not self.frames.emphasizeAnchor.moduleBars[module] then
			self.frames.emphasizeAnchor.moduleBars[module] = {}
		end
		self.frames.emphasizeAnchor.moduleBars[module][id] = GetRealZoneText() or "" -- the zone it belongs to (StopZoneBars)
	end

	local bc, balpha, txtc
	if BigWigsColors and type(BigWigsColors) == "table" then
		if type(otherc) ~= "boolean" or not otherc then c1, c2, c3, c4, c5, c6, c7, c8, c9, c10 = BigWigsColors:BarColor(time) end
		bc, balpha, txtc = BigWigsColors.db.profile.bgc, BigWigsColors.db.profile.bga, BigWigsColors.db.profile.txtc
	end

	local groupId = self.frames.anchor.candyBarGroupId
	local scale = self:NormalScale()
	local emphasized = false
	if self.frames.emphasizeAnchor and self.db.profile.emphasize and (self.db.profile.emphasizeMove or self.db.profile.emphasizeFlash) then
		-- If the bar is started at more than 15 seconds, it won't be emphasized
		-- right away, but if it's started at 15 or less, it will be.
		if time > 15 then
			if count == 100 then count = 1 end
			if self.db.profile.emphasizeMove then
				if not self.frames.emphasizeAnchor.emphasizeTimers[module] then self.frames.emphasizeAnchor.emphasizeTimers[module] = {} end
				if self.frames.emphasizeAnchor.emphasizeTimers[module][id] then self:CancelScheduledEvent(self.frames.emphasizeAnchor.emphasizeTimers[module][id]) end
				self.frames.emphasizeAnchor.emphasizeTimers[module][id] = string.format("%s%d", "BigWigs-EmphasizeBar-", count)
				count = count + 1
				self:ScheduleEvent(self.frames.emphasizeAnchor.emphasizeTimers[module][id], self.EmphasizeBar, time - 10, self, module, id)
			end
			if self.db.profile.emphasizeFlash then
				if not self.frames.emphasizeAnchor.flashTimers[module] then self.frames.emphasizeAnchor.flashTimers[module] = {} end
				if self.frames.emphasizeAnchor.flashTimers[module][id] then self:CancelScheduledEvent(self.frames.emphasizeAnchor.flashTimers[module][id]) end
				self.frames.emphasizeAnchor.flashTimers[module][id] = string.format("%s%d", "BigWigs-FlashBar-", count)
				count = count + 1
				self:ScheduleEvent(self.frames.emphasizeAnchor.flashTimers[module][id], self.FlashBar, time - 10, self, module, id)
			end
		else
			-- Since it's 15 or less, just start it at the emphasized group
			-- right away.
			if self.db.profile.emphasizeMove then
				groupId = self.frames.emphasizeAnchor.candyBarGroupId
				if not self.frames.emphasizeAnchor then self:SetupFrames(true) end
				scale = self:EmphasizedScale()
				emphasized = true
			end
			if self.db.profile.emphasizeFlash then
				self:FlashBar(module, id)
			end
		end
	end

	-- When using the emphasize option, custom bar groups from the modules are
	-- not used when the bar reaches 10 seconds left, but moved to the
	-- emphasized group regardless of custom groups.
	if groupId == self.frames.anchor.candyBarGroupId and type(module.GetBarGroupId) == "function" then
		groupId = module:GetBarGroupId(text)
	end

	local skin = IsSkinned(BarStyle())

	self:RegisterCandyBar(id, time, text, icon, c1, c2, c3, c4, c5, c6, c8, c9, c10)
	-- A pooled bar frame may still carry the skin of an earlier bar.
	Unskin(candybar.var.handlers[id] and candybar.var.handlers[id].frame)
	self:RegisterCandyBarWithGroup(id, groupId)
	self:SetCandyBarTexture(id, surface:Fetch(BarTexture()))

	if bc then module:SetCandyBarBackgroundColor(id, bc, balpha) end
	if txtc then module:SetCandyBarTextColor(id, txtc) end

	if type(self.db.profile.width) == "number" then
		self:SetCandyBarWidth(id, self.db.profile.width)
	end
	self:ApplyBarStyle(id, skin)

	self:SetCandyBarFade(id, .5)
	if self.db.profile.reverse then
		self:SetCandyBarReversed(id, self.db.profile.reverse)
	end

	self:SetCandyBarScale(id, scale)

	self:StartCandyBar(id, true)
	SetBarAlpha(id, self:BarOpacity(emphasized))
	self:SkinBar(id)
	tinsert(barCache,{text, module})
	--[[
	local function OnBarClick(id)
	local exists, time, elapsed, running, paused = self:CandyBarStatus(id)
	if exists then
	BigWigs:TriggerEvent("BigWigs_Message", id .. " in " .. time .. "s", "Urgent", false, nil, true)
	end
	end

	self:SetCandyBarOnClick(id, OnBarClick, id)
	]]
end

function BigWigsBars:BigWigs_StopBar(module, text)
	if not text and type(text) ~= "string" then return end
	self:StopGlow("BigWigsBar "..text)
	if self.frames.emphasizeAnchor and self.frames.emphasizeAnchor.moduleBars[module] then
		local id = "BigWigsBar "..text

		if self.frames.emphasizeAnchor.movingBars[id] then
			self.frames.emphasizeAnchor.movingBars[id] = del(self.frames.emphasizeAnchor.movingBars[id])
		end

		if not next(self.frames.emphasizeAnchor.movingBars) then
			self:CancelScheduledEvent("BigWigsBarMover")
		end

		if self.frames.emphasizeAnchor.emphasizeTimers[module] and self.frames.emphasizeAnchor.emphasizeTimers[module][id] then
			self:CancelScheduledEvent(self.frames.emphasizeAnchor.emphasizeTimers[module][id])
			self.frames.emphasizeAnchor.emphasizeTimers[module][id] = nil
		end

		if self.frames.emphasizeAnchor.flashTimers[module] and self.frames.emphasizeAnchor.flashTimers[module][id] then
			self:CancelScheduledEvent(self.frames.emphasizeAnchor.flashTimers[module][id])
			self.frames.emphasizeAnchor.flashTimers[module][id] = nil
		end

		self:UnregisterCandyBar(id)
		self.frames.emphasizeAnchor.moduleBars[module][id] = nil
	end

	module:UnregisterCandyBar("BigWigsBar "..text)
end

function BigWigsBars:GetBarStatus(module, text)
	local id = "BigWigsBar " .. text
	local registered, time, elapsed, running = self:CandyBarStatus(id)
	return registered, time, elapsed, running
end

local counterBarCache = {
	-- [i] = {text, module}
	}
function BigWigsBars:BigWigs_StartCounterBar(module, text, max, icon, bar, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	if not text then return end
	local id = "BigWigsBar "..text
	BigWigsBars:BigWigs_StartBar(module, text, max, icon, bar, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	module:PauseCandyBar(id)
	module:SetCandyBarTimeFormat(id, function(t) return string.format("%d", t) end)
	tinsert(counterBarCache,{text, module})
end

function BigWigsBars:BigWigs_StopCounterBar(module, text)
	if not text then return end
	BigWigsBars:BigWigs_StopBar(module, text)
end

function BigWigsBars:BigWigs_SetCounterBar(module, text, value)
	if (not text) or (value == nil) or (value < 0) then return end
	local id = "BigWigsBar "..text
	local bar = candybar.var.handlers[id]
	if not bar then return end
	bar.elapsed = value
	candybar:Update(id)
	if bar.time <= value then
		BigWigsBars:BigWigs_StopBar(module, text)
	end
end

function BigWigsBars:BigWigs_HideCounterBars()
	-- Called from every module's Disengage (kill, wipe, reboot). Hides the counter bars of modules that are no
	-- longer in a fight; a module still engaged (Razorgore while another module disengages) keeps its bar.
	local keep = {}
	for i=1, table.getn(counterBarCache) do
		local m = counterBarCache[i][2]
		if m and m.engaged then
			table.insert(keep, counterBarCache[i])
		else
			BigWigsBars:BigWigs_StopCounterBar(m, counterBarCache[i][1])
		end
	end

	counterBarCache = keep
end

function BigWigsBars:BigWigs_StartHPBar(module, text, max, bar, icon, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	if not text then return end
	local id = "BigWigsBar "..text
	BigWigsBars:BigWigs_StartBar(module, text, max, bar, icon, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	module:PauseCandyBar(id)
	module:SetCandyBarTimeFormat(id, function(t) local timetext if t == 100 then timetext = "100" elseif t == 0 then timetext = "0%%" else timetext = string.format("%d", t) end return timetext end)
end

function BigWigsBars:BigWigs_StopHPBar(module, text)
	if not text then return end
	BigWigsBars:BigWigs_StopBar(module, text)
end


function BigWigsBars:BigWigs_SetHPBar(module, text, value)
	if (not text) or (value == nil) or (value < 0) then return end
	local id = "BigWigsBar "..text
	local bar = candybar.var.handlers[id]
	if not bar then return end
	bar.elapsed = value
	candybar:Update(id)
	if bar.time <= value then
		BigWigsBars:BigWigs_StopBar(module, text)
	end
end

function BigWigsBars:BigWigs_StartIntervalBar(module, text, intervalMin, intervalMax, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	-- started for the module itself, so that its wipe reset (Disable) finds and stops the bar
	self:BigWigs_StartBar(module, text, intervalMin, icon, otherColor, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10)
	if self.db.profile.intervalbar then
		self:SetCandyBarFade("BigWigsBar "..text, intervalMax-intervalMin)
	end
end

-----------------------------------------------------------------------
--    Emphasized Background Flashing
-----------------------------------------------------------------------
local flashColors
local generateColors
do
	local function ColorGradient(perc, r1,g1,b1, r2,g2,b2)
		if perc >= 1 then
			return r2,g2,b2
		elseif perc <= 0 then
			return r1,g1,b1
		end
		return r1 + (r2-r1)*perc, g1 + (g2-g1)*perc, b1 + (b2-b1)*perc
	end
	generateColors = function()
		flashColors = {}
		for i = 0.1, 1, 0.1 do
			local r, g, b = ColorGradient(i, 1,0,0, 0,0,0)
			table.insert(flashColors, {r, g, b, 0.5})
		end
	end
end

local flashBarUp, flashBarDown

local currentColor = {}
local function tablelength(T)
	local count = 0
	for _ in pairs(T) do count = count + 1 end
	return count
end
flashBarUp = function(id)
	--self:SetCandyBarBackgroundColor(id, bg.r, bg.g, bg.b, bg.a)
	local r, g, b, a = unpack(flashColors[currentColor[id]])
	--BigWigsBars:SetCandyBarBackgroundColor(id, unpack(flashColors[currentColor[id]]))
	BigWigsBars:SetCandyBarBackgroundColorRGB(id, r, g, b, a)
	--if currentColor[id] == #flashColors then
	if currentColor[id] == tablelength(flashColors) then
		BigWigsBars:ScheduleRepeatingEvent(id, flashBarDown, 0.1, id)
		return
	end
	currentColor[id] = currentColor[id] + 1
end
flashBarDown = function(id)
	local r, g, b, a = unpack(flashColors[currentColor[id]])
	--BigWigsBars:SetCandyBarBackgroundColor(id, unpack(flashColors[currentColor[id]]))
	BigWigsBars:SetCandyBarBackgroundColorRGB(id, r, g, b, a)
	if currentColor[id] == 1 then
		BigWigsBars:ScheduleRepeatingEvent(id, flashBarUp, 0.1, id)
		return
	end
	currentColor[id] = currentColor[id] - 1
end

function BigWigsBars:FlashBar(module, id)
	if self.frames.emphasizeAnchor and self.frames.emphasizeAnchor.flashTimers[module] then self.frames.emphasizeAnchor.flashTimers[module][id] = nil end
	-- Skinned styles: a pulsing halo instead of the red background flash.
	if IsSkinned(BarStyle()) and self.db.profile.flashStyle ~= "Red flash" then
		self:StartGlow(id)
		return
	end
	if not flashColors then generateColors() end
	-- Start flashing the bar
	currentColor[id] = 1
	self:ScheduleRepeatingEvent(id, flashBarUp, 0.1, id)
	self:ScheduleEvent(self.CancelScheduledEvent, 10, self, id)
end

-----------------------------------------------------------------------
--    Smooth Moving of Emphasized Bars
-----------------------------------------------------------------------

-- copied from PitBull_BarFader
local function CosineInterpolate(y1, y2, mu)
	local mu2 = (1-math.cos(mu*math.pi))/2
	return y1*(1-mu2)+y2*mu2
end

-- Each frame the bar's position and scale follow one eased progress value from the fixed start
-- (screen pixels and scale when the move began) to the fixed target, so the move and the grow run
-- together and end exactly where the emphasized group places the bar.
function BigWigsBars:UpdateBars()
	local now, count = GetTime(), 0
	local ea = self.frames.emphasizeAnchor

	if ea then
		for bar, opt in pairs(ea.movingBars) do
			count = count + 1
			if opt.stop <= now then
				ea.movingBars[bar] = del(ea.movingBars[bar])
				self:SetCandyBarScale(bar, self:EmphasizedScale())
				SetBarAlpha(bar, self:BarOpacity(true))
				self:RegisterCandyBarWithGroup(bar, ea.candyBarGroupId)
			else
				local p = 1 - ((opt.stop - now) / opt.duration)
				if p < 0 then p = 0 end
				local scale = CosineInterpolate(opt.startScale, opt.stopScale, p)
				self:SetCandyBarScale(bar, scale)
				SetBarAlpha(bar, CosineInterpolate(self:BarOpacity(), self:BarOpacity(true), p))
				local effscale = self:GetCandyBarEffectiveScale(bar)
				if type(effscale) == "number" and effscale > 0 then
					local x = CosineInterpolate(opt.startX, opt.targetX, p)
					local y = CosineInterpolate(opt.startY, opt.targetY, p)
					self:SetCandyBarPoint(bar, "CENTER", "UIParent", "BOTTOMLEFT", x/effscale, y/effscale)
				end
			end
		end
	end

	if count == 0 then
		self:CancelScheduledEvent("BigWigsBarMover")
	end
end

function BigWigsBars:EmphasizeBar(module, id)
	local centerX, centerY = self:GetCandyBarCenter(id)
	if type(centerX) ~= "number" or type(centerY) ~= "number" then return end

	if self.frames.emphasizeAnchor and self.frames.emphasizeAnchor.emphasizeTimers[module] then
		self.frames.emphasizeAnchor.emphasizeTimers[module][id] = nil
	end

	if not self.frames.emphasizeAnchor then self:SetupFrames(true) end

	if not self:IsEventScheduled("BigWigsBarMover") then
		self:ScheduleRepeatingEvent("BigWigsBarMover", self.UpdateBars, 0, self)
	end

	self:UnregisterCandyBarWithGroup(id, self.frames.anchor.candyBarGroupId)
	self:SetCandyBarPoint(id, "CENTER", "UIParent", "BOTTOMLEFT", centerX, centerY)

	local targetX, targetY = self:GetCandyBarNextBarPointInGroup(self.frames.emphasizeAnchor.candyBarGroupId)

	local db = self.db.profile
	local u = db.emphasizeGrowup

	-- Half the bar height in the bar's own units (centre to the edge the group anchors).
	local _, offsetTop, offsetBottom = self:GetCandyBarOffsets(id)
	local offsetY = u and centerY - offsetBottom or centerY - offsetTop

	local frameX = self.frames.emphasizeAnchor:GetCenter()
	local frameY = u and self.frames.emphasizeAnchor:GetTop() or self.frames.emphasizeAnchor:GetBottom()
	local frameScale = self.frames.emphasizeAnchor:GetEffectiveScale()

	-- Everything in screen pixels. The anchor edge is in the anchor's units; the group offsets and
	-- the bar's half height are in the bar's units at its final (emphasized) scale.
	local emScale = self:EmphasizedScale()
	local startEff = self:GetCandyBarEffectiveScale(id)
	local endEff = UIParent:GetEffectiveScale() * emScale
	local dur = self.db.profile.duration
	if type(dur) ~= "number" or dur <= 0 then dur = 0.01 end

	local opt = new()
	opt.duration = dur
	opt.stop = GetTime() + dur
	opt.startX = centerX * startEff
	opt.startY = centerY * startEff
	opt.targetX = (frameX * frameScale) + (targetX * endEff)
	opt.targetY = (frameY * frameScale) + ((targetY + offsetY) * endEff)
	opt.startScale = self:NormalScale()
	opt.stopScale = emScale
	self.frames.emphasizeAnchor.movingBars[id] = opt
end

------------------------------
--      Slash Handlers      --
------------------------------

function BigWigsBars:SetScale(msg, supressreport)
	local scale = tonumber(msg)
	if scale and scale >= minscale and scale <= maxscale then
		self.db.profile.scale = scale
		if not supressreport then self.core:Print(L["Scale is set to %s"], scale) end
	end
end

function BigWigsBars:ToggleUp(supressreport)
	self.db.profile.growup = not self.db.profile.growup
	local t = self.db.profile.growup
	if not supressreport then self.core:Print(L["Bars now grow %s"], (t and L["Up"] or L["Down"])) end
end


------------------------------
--    Create the Anchor     --
------------------------------

function BigWigsBars:SetupFrames(emphasize)
	if not self.db.profile.emphasize and self.frames.anchor then return end
	if self.db.profile.emphasize and self.frames.emphasizeAnchor then return end

	local f, t

	f, _, _ = GameFontNormal:GetFont()

	--self.frames = {}

	-- Flat anchor box, same look as the options window (Gui\ConfigWindow.lua C.AnchorBox).
	local frame = CreateFrame("Frame", emphasize and "BigWigsEmphasizedBarAnchor" or "BigWigsBarAnchor", UIParent)
	frame.owner = self
	frame:Hide()
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetMovable(true)
	frame:SetScript("OnDragStart", function(frame) frame = frame or this frame:StartMoving() end)
	frame:SetScript("OnDragStop", function(frame) frame = frame or this frame:StopMovingOrSizing() frame.owner:SavePosition() end)
	local scaleKey = emphasize and "emphasizeScale" or "scale"
	local opacityKey = emphasize and "emphasizeOpacity" or "opacity"
	frame.cheader, frame.leftbutton, frame.rightbutton = BigWigsK5Config.AnchorBox(frame, emphasize and L["Emphasize Bars"] or L["Bars"],
		function() self:TriggerEvent("BigWigs_Test") end,
		function() self:BigWigs_HideAnchors() end,
		function() return self.db.profile[scaleKey] or 1 end,
		function(v) self.db.profile[scaleKey] = v self:ApplyScale() end,
		function() return self:BarOpacity(emphasize) end,
		function(v) self.db.profile[opacityKey] = v self:ApplyOpacity() end)

	if emphasize then
		self.frames.emphasizeAnchor = frame

		local x = self.db.profile.emphasizePosX
		local y = self.db.profile.emphasizePosY
		if x and y then
			local scale = self.frames.emphasizeAnchor:GetEffectiveScale()
			self.frames.emphasizeAnchor:ClearAllPoints()
			self.frames.emphasizeAnchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
		else
			self:ResetAnchor("emphasize")
		end

		local value = self.db.profile.emphasizeGrowup
		self.frames.emphasizeAnchor.candyBarGroupId = "BigWigsEmphasizedGroup"
		self:RegisterCandyBarGroup(self.frames.emphasizeAnchor.candyBarGroupId)
		self:SetCandyBarGroupPoint(self.frames.emphasizeAnchor.candyBarGroupId, value and "BOTTOM" or "TOP", self.frames.emphasizeAnchor, value and "TOP" or "BOTTOM", 0, 0)
		self:SetCandyBarGroupGrowth(self.frames.emphasizeAnchor.candyBarGroupId, value)

		self.frames.emphasizeAnchor.flashTimers = new()
		self.frames.emphasizeAnchor.emphasizeTimers = new()
		self.frames.emphasizeAnchor.moduleBars = new()
		self.frames.emphasizeAnchor.movingBars = new()
	else
		self.frames.anchor = frame

		local x = self.db.profile.posx
		local y = self.db.profile.posy
		if x and y then
			local s = self.frames.anchor:GetEffectiveScale()
			self.frames.anchor:ClearAllPoints()
			self.frames.anchor:SetPoint("TOP", UIParent, "TOP", 0, 0)--self.frames.anchor:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
		else
			self:ResetAnchor("normal")
		end

		local value = self.db.profile.growup
		self.frames.anchor.candyBarGroupId = "BigWigsGroup"
		self:RegisterCandyBarGroup(self.frames.anchor.candyBarGroupId)
		self:SetCandyBarGroupPoint(self.frames.anchor.candyBarGroupId, value and "BOTTOM" or "TOP", self.frames.anchor, value and "TOP" or "BOTTOM", 0, 0)
		self:SetCandyBarGroupGrowth(self.frames.anchor.candyBarGroupId, value)
	end

	self:RestorePosition()
end

function BigWigsBars:ResetAnchor(specific)
	if not specific or specific == "reset" or specific == "normal" then
		if not self.frames.anchor then self:SetupFrames() end
		self.frames.anchor:ClearAllPoints()
		if self.db.profile.emphasize and self.db.profile.emphasizeMove then
			self.frames.anchor:SetPoint("TOP", UIParent, "TOP", 0, 0)
		else
			self.frames.anchor:SetPoint("CENTER", UIParent, "CENTER")
		end
		self.db.profile.posx = nil
		self.db.profile.posy = nil
	end

	if (not specific or specific == "reset" or specific == "emphasize") and self.db.profile.emphasize and self.db.profile.emphasizeMove then
		if not self.frames.emphasizeAnchor then self:SetupFrames(true) end
		self.frames.emphasizeAnchor:ClearAllPoints()
		self.frames.emphasizeAnchor:SetPoint("CENTER", UIParent, "CENTER")
		self.db.profile.emphasizePosX = nil
		self.db.profile.emphasizePosY = nil
	end
end

function BigWigsBars:SavePosition()
	if not self.frames.anchor then self:SetupFrames() end

	local s = self.frames.anchor:GetEffectiveScale()
	self.db.profile.posx = self.frames.anchor:GetLeft() * s
	self.db.profile.posy = self.frames.anchor:GetTop() * s

	if self.db.profile.emphasize and self.db.profile.emphasizeMove then
		if not self.frames.emphasizeAnchor then self:SetupFrames(true) end
		s = self.frames.emphasizeAnchor:GetEffectiveScale()
		self.db.profile.emphasizePosX = self.frames.emphasizeAnchor:GetLeft() * s
		self.db.profile.emphasizePosY = self.frames.emphasizeAnchor:GetTop() * s
	end
end


function BigWigsBars:RestorePosition()
	local x = self.db.profile.posx
	local y = self.db.profile.posy

	if not x or not y then return end

	local f = self.frames.anchor
	local s = f:GetEffectiveScale()

	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
end
