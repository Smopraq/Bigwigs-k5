--[[
by LYQ(Virose / MOUZU)
https://github.com/MOUZU/BigWigs

This is a small plugin which is inspried by ThaddiusArrows and how Sulfuras of Mesmerize (Warsong/Feenix) used it.
I wanted to convert his idea in a more dynamic, flexible and easy to use plugin.

At the current state it is built to only display one Icon at a time, at the moment I can not think of
a situation where it would be needed to display more than one.
--]]

------------------------------
--      Are you local?      --
------------------------------
local name = "WarningSign"
local L = AceLibrary("AceLocale-2.2"):new("BigWigs"..name)

local c = {
	-- currently displayed icon
	texture = "",       -- contains the texturePath
	endTime = 0,        -- to hide it appropriately
	force   = false,    -- will prevent it from being overwritten
}


----------------------------
--      Localization      --
----------------------------

L:RegisterTranslations("enUS", function() return {
	["WarningSign"] = true, -- console cmd
	["Warning Sign"] = true, -- module name
	["Options for the Warning Sign."] = true,
	["Show anchor"] = true,
	["Show the anchor frame."] = true,
	["Reset"] = true,
	["Reset the frame."] = true,
	["Test"] = true,
	["Close"] = true,

	["Disabled"] = true,
	["Disable the warning signs for all modules that use it."] = true,
	["Style"] = true,
	["Look of the warning sign. Icon card: icon with border and countdown. Glow icon: icon with a pulsing glow and the countdown on it. Alert: warning triangle with the icon small in its corner. Rune ring and Fire ring: icon inside a glowing spell ring. Banner: flat strip with icon and large countdown. Hazard: banner with moving warning stripes. Classic: the plain icon."] = true,
	["Size"] = true,
	["Size of the warning sign icon."] = true,
	["Drag to move"] = true,
	["Transparency"] = true,
	["Set the warning sign alpha value (0.1 to 1.0: transparent to opaque)."] = true,
} end)

L:RegisterTranslations("deDE", function() return {
	["WarningSign"] = "warnzeichen", -- console cmd
	["Warning Sign"] = "Warnzeichen", -- module name
	["Options for the Warning Sign."] = "Optionen für das Warnzeichen.",
	["Show anchor"] = "Verankerung anzeigen",
	["Show the anchor frame."] = "Zeige das Verankerungsfenster des Warnzeichens um dessen Position zu verändern.",
	["Reset"] = "Zurücksetzen",
	["Reset the frame."] = "Die Einstellungen des Warnzeichens zurücksetzen.",
	["Test"] = "Test",
	["Close"] = "Schlie\195\159en",

	["Disabled"] = "Deaktivieren",
	["Disable the warning signs for all modules that use it."] = "Deaktiviert die Anzeige der Warnzeichen für alle Module die sie benutzen.",
	["Size"] = "Größe",
	["Transparency"] = "Transparenz",
	["Set the warning sign alpha value (0.1 to 1.0: transparent to opaque)."] = "Den Alphawert des Warnzeichen definieren (0.1 bis 1.0: transparent bis deckend).",
} end)

----------------------------------
--      Module Declaration      --
----------------------------------

BigWigsWarningSign = BigWigs:NewModule(name)
BigWigsWarningSign.defaultDB = {
	posx = nil,
	posy = nil,
	isVisible = nil,
	disabled = false,
	scale = 1.0, -- section scale on top of size (mouse wheel over the anchor), times the global scale
	alpha = 0.8,
	opacity = 1.0, -- section opacity (Ctrl + mouse wheel over the anchor), times alpha
	size = 64,
	style = "Icon card",
}
BigWigsWarningSign.consoleCmd = L["WarningSign"]
BigWigsWarningSign.consoleOptions = {
	type = "group",
	name = L["Warning Sign"],
	desc = L["Options for the Warning Sign."],
	handler = BigWigsWarningSign,
	pass = true,
	get = function(key)
		return BigWigsWarningSign.db.profile[key]
	end,
	set = function(key, value)
		BigWigsWarningSign.db.profile[key] = value
	end,
	args = {
		show = {
			type = "toggle",
			name = L["Show anchor"],
			desc = L["Show the anchor frame."],
			order = 100,
			get = function() return BigWigsWarningSign.db.profile.isVisible end,
			set = function(v)
				BigWigsWarningSign:ShowAnchor()
			end,
		},
		style = {
			type = "text",
			name = L["Style"],
			desc = L["Look of the warning sign. Icon card: icon with border and countdown. Glow icon: icon with a pulsing glow and the countdown on it. Alert: warning triangle with the icon small in its corner. Rune ring and Fire ring: icon inside a glowing spell ring. Banner: flat strip with icon and large countdown. Hazard: banner with moving warning stripes. Classic: the plain icon."],
			order = 100.5,
			validate = {"Icon card", "Glow icon", "Alert", "Rune ring", "Fire ring", "Banner", "Hazard", "Classic"},
			get = function() return BigWigsWarningSign.db.profile.style end,
			disabled = function() return BigWigsK5Config.Oldskool() end,
			set = function(v)
				BigWigsWarningSign.db.profile.style = v
				BigWigsWarningSign:ApplyStyle()
			end,
		},
		size = {
			type = "range",
			name = L["Size"],
			desc = L["Size of the warning sign icon."],
			order = 101,
			min = 32,
			max = 80,
			step = 2,
			get = function() return BigWigsWarningSign.db.profile.size end,
			disabled = function() return BigWigsK5Config.Oldskool() end,
			set = function(v)
				BigWigsWarningSign.db.profile.size = v
				BigWigsWarningSign:ApplyStyle()
			end,
		},
		alpha = {
			type = "range",
			name = L["Transparency"],
			guiName = "Opacity",
			desc = "How solid the warning sign is: 0.1 is almost see-through, 1.0 is solid.",
			order = 102,
			min = 0.1,
			max = 1.0,
			step = 0.05,
			get = function() return BigWigsWarningSign.db.profile.alpha end,
			set = function(v)
				BigWigsWarningSign.db.profile.alpha = v
				BigWigsWarningSign:ApplyOpacity()
			end,
		},
		reset = {
			type = "execute",
			name = L["Reset"],
			guiName = "Reset warning sign",
			danger = true,
			desc = "Put the position, size, style and opacity of the warning sign back to their defaults.",
			order = 103,
			func = function()
				BigWigsWarningSign:ResetPosition()
				BigWigsWarningSign.db.profile.size = 64
				BigWigsWarningSign.db.profile.style = "Icon card"
				BigWigsWarningSign.db.profile.alpha = 0.8
				BigWigsWarningSign:ApplyStyle()
			end,
		},
		enabled = {
			type = "toggle",
			name = "Show the warning sign",
			desc = "Show warning signs, for all boss modules that use them.",
			order = 99,
			get = function() return not BigWigsWarningSign.db.profile.disabled end,
			set = function(v)
				BigWigsWarningSign.db.profile.disabled = not v
				if not v then
					BigWigsWarningSign:BigWigs_HideWarningSign("", true)
					BigWigsWarningSign:HideAnchor()
				end
			end,
		},
	--[[spacer = {
	type = "header",
	name = " ",
	order = 103,
	},]]
	}
}

------------------------------
--      Initialization      --
------------------------------

function BigWigsWarningSign:OnEnable()
	self.db.profile.isVisible = false

	self:RegisterEvent("BigWigs_ShowWarningSign")
	self:RegisterEvent("BigWigs_HideWarningSign")
	self:RegisterEvent("PLAYER_DEAD")
end



------------------------------
--      Event Handlers      --
------------------------------

function BigWigsWarningSign:BigWigs_ShowWarningSign(texturePath, duration, force)
	if self.db.profile.disabled then
		return
	end
	if not self.frames or not self.frames.anchor then
		self:SetupFrames()
	end

	-- force will overwrite the current icon shown, else it will do nothing
	if not type(texturePath) == "string" or not type(duration) == "number" then
		return
	end

	-- check if there is currently an icon displayed or if the force flags allow to overwrite
	-- addition: if texturePath is the same as currently displayed then reset the timer to duration
	if c.texture == "" or (force and not c.force) or c.texture == texturePath then
		c.texture   = texturePath;
		c.endTime   = GetTime() + duration;
		c.force     = force;

		self.texture:SetTexture(texturePath)
		self:UpdateSign(GetTime())
		self.frames.sign:Show()
		self.db.profile.isVisible = true

		-- initialize the OnUpdate
		self.frames.sign:SetScript('OnUpdate', function()
			local now = GetTime()
			self:UpdateSign(now)
			if now > c.endTime then
				c.texture   = "";
				self.frames.sign:Hide()
				self.db.profile.isVisible = false
				self.frames.sign:SetScript('OnUpdate', nil)
			end
		end)
	end
end

function BigWigsWarningSign:BigWigs_HideWarningSign(texturePath, forceHide)
	-- will only work if texturePath is still the icon displayed, this might not be the case when an icon gets forced
	-- forceHide is used upon BossDeath to hide no matter what is being displayed
	if forceHide or c.texture == texturePath then
		c.texture   = "";

		if self.frames and self.frames.sign then
			self.frames.sign:Hide()
			self.db.profile.isVisible = false
			self.frames.sign:SetScript('OnUpdate', nil)
		end
	end
end

function BigWigsWarningSign:PLAYER_DEAD()
	-- this should hide all Icons upon your own death
	self:BigWigs_HideWarningSign("", true)
end

function BigWigsWarningSign:ShowAnchor()
	if not self.frames or not self.frames.anchor then
		self:SetupFrames()
	end
	self.frames.anchor:Show()
end

function BigWigsWarningSign:HideAnchor()
	if not self.frames or not self.frames.anchor then
		self:SetupFrames()
	end
	self.frames.anchor:Hide()
end

------------------------------
--    Create the Frame     --
------------------------------
-- Look: the anchor uses the options window parts (Gui\ConfigWindow.lua C.COLOR, C.Tex, C.Text,
-- C.Border, C.FlatButton). The sign has four styles (STYLE_LIST); its size is in UI units,
-- 32 to 80, so the spell icon is no longer stretched to 100 x scale.
-- Lua 5.0 syntax only.

local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local ACCENT = {0.30, 0.68, 1.00} -- same as Gui\ConfigWindow.lua COLOR.accent
local PANEL = {0.05, 0.055, 0.07, 0.92}
local AMBER = {1.00, 0.62, 0.10} -- Hazard style
-- Textures\k5hazard.tga (diagonal stripes, from Details\images\overlay_indicator_1.blp) and
-- Textures\k5gloss.tga (top highlight, from Details\images\white_gradient.tga), both saved as
-- uncompressed 32bpp TGA like the 1.12.1 BigWigs textures. The stripes repeat every 80 of the
-- 256 texels, so a 0.6875 wide texcoord window scrolled by up to 80/256 loops without a seam.
local HAZARD = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5hazard"
local GLOSS = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5gloss"
local HAZARD_SPAN, HAZARD_PERIOD = 0.6875, 80 / 256
-- Alert, Rune ring and Fire ring styles. k5w_triangle, k5w_triangleborder and k5w_exclaim come from
-- WeakAuras\Media\Textures (triangle, triangle-border, exclamation-mark); k5w_rune, k5w_firering and
-- k5w_glow from the 1.14.2 client spell textures (spells folder: rune1c, firering128, yellow_glowd), which have
-- no alpha and are drawn with the ADD blend mode. All saved as uncompressed 32bpp TGA.
local TRI = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_triangle"
local TRI_BORDER = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_triangleborder"
local EXCLAIM = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_exclaim"
local RUNE = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_rune"
local FIRERING = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_firering"
local RING_GLOW = "Interface\\AddOns\\Bigwigs-k5\\Textures\\k5w_glow"

local function Solid(t, r, g, b, a)
	if t.SetColorTexture then
		t:SetColorTexture(r, g, b, a or 1)
	else
		t:SetTexture(r, g, b, a or 1)
	end
end

-- Four textures forming a rectangle outline "off" pixels outside "area", "th" pixels thick.
local function Ring(parent, layer, area, off, th)
	local r = {}
	local t = parent:CreateTexture(nil, layer)
	t:SetPoint("TOPLEFT", area, "TOPLEFT", -off, off)
	t:SetPoint("TOPRIGHT", area, "TOPRIGHT", off, off)
	t:SetHeight(th)
	r[1] = t
	t = parent:CreateTexture(nil, layer)
	t:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", -off, -off)
	t:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", off, -off)
	t:SetHeight(th)
	r[2] = t
	t = parent:CreateTexture(nil, layer)
	t:SetPoint("TOPLEFT", area, "TOPLEFT", -off, off - th)
	t:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", -off, -off + th)
	t:SetWidth(th)
	r[3] = t
	t = parent:CreateTexture(nil, layer)
	t:SetPoint("TOPRIGHT", area, "TOPRIGHT", off, off - th)
	t:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", off, -off + th)
	t:SetWidth(th)
	r[4] = t
	return r
end

local function PartsShow(list, show)
	for i = 1, table.getn(list) do
		if show then list[i]:Show() else list[i]:Hide() end
	end
end

local function PartsSolid(list, c, a)
	for i = 1, table.getn(list) do Solid(list[i], c[1], c[2], c[3], a) end
end

function BigWigsWarningSign:SetupFrames()
	self:CreateAnchor()
	self:CreateWarningSignFrame()
end

function BigWigsWarningSign:CreateAnchor()
	local S = BigWigsK5Config
	local COLOR = S.COLOR
	local a, t

	self.frames = {}
	a = CreateFrame("Frame", "BigWigsWarningSignAnchor", UIParent)
	self.frames.anchor = a
	a.owner = self
	a:Hide()
	a:SetWidth(200)
	a:SetHeight(68)
	a:SetFrameStrata("DIALOG")
	local bg = S.Tex(a, "BACKGROUND", COLOR.bg)
	bg:SetAllPoints(a)
	local b1, b2, b3, b4 = S.Border(a, COLOR.line, 0.12)
	t = S.Tex(a, "ARTWORK", COLOR.accent, 1)
	t:SetPoint("TOPLEFT", a, "TOPLEFT", 1, -1)
	t:SetPoint("TOPRIGHT", a, "TOPRIGHT", -1, -1)
	t:SetHeight(2)

	a:ClearAllPoints()
	a:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
	a:EnableMouse(true)
	a:RegisterForDrag("LeftButton")
	a:SetMovable(true)
	a:SetClampedToScreen(true)
	a:SetScript("OnDragStart", function(frame) frame = frame or this frame:StartMoving() end)
	a:SetScript("OnDragStop", function(frame) frame = frame or this frame:StopMovingOrSizing() frame.owner:SavePosition() end)

	-- Drag grip left of the title marks the anchor as draggable (Gui/ConfigWindow.lua C.DragGrip).
	self.frames.grip = S.DragGrip(a)
	self.frames.grip:SetPoint("TOPLEFT", a, "TOPLEFT", 10, -13)
	self.frames.cheader = S.Text(a, GameFontNormal)
	self.frames.cheader:SetPoint("TOPLEFT", a, "TOPLEFT", 22, -10)
	self.frames.cheader:SetText(L["Warning Sign"])
	self.frames.cheader:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])

	-- Mouse wheel over the anchor scales the sign; the badge in the title bar shows the scale
	-- (Gui/ConfigWindow.lua C.ScaleWheel).
	self.frames.scalebadge = S.ScaleWheel(a,
		function() return self.db.profile.scale or 1 end,
		function(v) self.db.profile.scale = v self:ApplyScale() end,
		nil, nil,
		function() return self:CurrentOpacity() end,
		function(v) self.db.profile.opacity = v self:ApplyOpacity() end)

	self.frames.leftbutton = S.FlatButton(a, 86, 22, L["Test"], "accent")
	self.frames.leftbutton:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", 10, 10)
	self.frames.leftbutton:SetScript("OnClick", function() self:TriggerEvent("BigWigs_Test") end)

	self.frames.rightbutton = S.FlatButton(a, 86, 22, L["Close"])
	self.frames.rightbutton:SetPoint("BOTTOMRIGHT", a, "BOTTOMRIGHT", -10, 10)
	self.frames.rightbutton:SetScript("OnClick", function() self:HideAnchor() end)

	-- Oldskool skin: the original box instead of these parts (Gui/ConfigWindow.lua C.OldBox).
	S.OldBox(a, {bg, b1, b2, b3, b4, t, self.frames.grip, self.frames.cheader, self.frames.leftbutton, self.frames.rightbutton},
		self.frames.cheader, L["Test"], L["Close"],
		function() self:TriggerEvent("BigWigs_Test") end,
		function() self:HideAnchor() end,
		self.frames.scalebadge)

	local x = self.db.profile.posx
	local y = self.db.profile.posy
	if x and y then
		local s = a:GetEffectiveScale()
		a:ClearAllPoints()
		a:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
	else
		self:ResetPosition()
	end
end

-- Section scale x global scale on the sign (Gui\ConfigWindow.lua C.ApplyAllScales calls this).
function BigWigsWarningSign:ApplyScale()
	if not self.frames or not self.frames.sign then return end
	self.frames.sign:SetScale((self.db.profile.scale or 1) * BigWigsK5Config.GlobalScale())
end

-- Sign alpha = the Transparency option (alpha) x the section opacity (Ctrl + mouse wheel over the anchor,
-- Gui\ConfigWindow.lua C.ScaleWheel). The pulse and glow work on the sign's child regions on top of it.
function BigWigsWarningSign:CurrentOpacity()
	local v = self.db.profile.opacity
	if type(v) ~= "number" then return 1 end
	return v
end

function BigWigsWarningSign:ApplyOpacity()
	if not self.frames or not self.frames.sign then return end
	self.frames.sign:SetAlpha((self.db.profile.alpha or 0.8) * self:CurrentOpacity())
end

function BigWigsWarningSign:CreateWarningSignFrame()
	local f = CreateFrame("Frame", "BigWigsWarningSignFrame", UIParent)
	self.frames.sign = f
	f:Hide()
	self.db.profile.isVisible = false
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)

	-- Banner panel: flat background, accent edge on the left.
	f.panel = f:CreateTexture(nil, "BACKGROUND")
	f.panel:SetTexture(FLAT)
	f.edge = f:CreateTexture(nil, "BORDER")
	f.hazard = f:CreateTexture(nil, "BORDER")
	f.hazard:SetTexture(HAZARD)
	f.hazard:SetAllPoints(f)
	f.hazard:SetVertexColor(AMBER[1], AMBER[2], AMBER[3], 0.30)

	f.iconBox = CreateFrame("Frame", nil, f)
	self.texture = f.iconBox:CreateTexture(nil, "ARTWORK")
	self.texture:SetAllPoints(f.iconBox)
	self.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- crop the icon's own baked-in border
	f.gloss = f.iconBox:CreateTexture(nil, "OVERLAY")
	f.gloss:SetTexture(GLOSS)
	f.gloss:SetPoint("TOPLEFT", f.iconBox, "TOPLEFT", 0, 0)
	f.gloss:SetPoint("TOPRIGHT", f.iconBox, "TOPRIGHT", 0, 0)
	f.gloss:SetVertexColor(1, 1, 1, 0.22)
	f.border = Ring(f.iconBox, "OVERLAY", f.iconBox, 1, 1)
	PartsSolid(f.border, {0, 0, 0}, 1)
	f.accent = Ring(f.iconBox, "OVERLAY", f.iconBox, 2, 1)
	f.glow = BigWigsBars.K5Glow9(f, "BACKGROUND", f.iconBox, 14)
	for i = 1, table.getn(f.glow) do
		f.glow[i]:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
		f.glow[i]:SetBlendMode("ADD")
	end

	-- Alert: warning triangle drawn on the sign frame itself, below the (small) icon.
	f.tri = f:CreateTexture(nil, "BORDER")
	f.tri:SetTexture(TRI)
	f.tri:SetAllPoints(f)
	f.tri:SetVertexColor(AMBER[1], AMBER[2], AMBER[3], 1)
	f.triBorder = f:CreateTexture(nil, "ARTWORK")
	f.triBorder:SetTexture(TRI_BORDER)
	f.triBorder:SetAllPoints(f)
	f.triBorder:SetVertexColor(0.08, 0.06, 0.03, 1)
	f.exclaim = f:CreateTexture(nil, "OVERLAY")
	f.exclaim:SetTexture(EXCLAIM)
	f.exclaim:SetVertexColor(0.10, 0.07, 0.03, 1)
	-- Rune ring and Fire ring: ring and soft glow behind the icon.
	f.ringGlow = f:CreateTexture(nil, "BACKGROUND")
	f.ringGlow:SetTexture(RING_GLOW)
	f.ringGlow:SetBlendMode("ADD")
	f.ring = f:CreateTexture(nil, "BORDER")
	f.ring:SetBlendMode("ADD")

	f.time = f:CreateFontString(nil, "OVERLAY")
	f.time:SetShadowOffset(1, -1)
	f.time:SetShadowColor(0, 0, 0, 1)

	self:ApplyStyle()
end

-- Gui/ConfigWindow.lua C.ApplyAllSkins calls this when the Oldskool skin is switched.
function BigWigsWarningSign:ApplySkin()
	self:ApplyStyle()
end

-- Lays out the sign in the chosen style and size; called on creation and on every option change.
function BigWigsWarningSign:ApplyStyle()
	if not self.frames or not self.frames.sign then return end
	local f = self.frames.sign
	local db = self.db.profile
	local style = db.style or "Icon card"
	local size = db.size or 64
	local font = GameFontNormal:GetFont()
	local below = 0 -- height of a countdown placed under the sign
	local gap = 8 -- space between the anchor box and the sign
	-- Oldskool skin: the original sign, a plain 100 x 100 icon that sits on the anchor. Saved style and size stay.
	if BigWigsK5Config.Oldskool() then style, size, gap = "Classic", 100, 0 end

	f:SetScale((db.scale or 1) * BigWigsK5Config.GlobalScale())
	f:SetAlpha((db.alpha or 0.8) * self:CurrentOpacity())
	f:ClearAllPoints()
	f:SetPoint("BOTTOM", self.frames.anchor, "TOP", 0, gap)
	f.iconBox:ClearAllPoints()
	f.time:ClearAllPoints()
	f.panel:Hide()
	f.edge:Hide()
	f.hazard:Hide()
	f.tri:Hide()
	f.triBorder:Hide()
	f.exclaim:Hide()
	f.ring:Hide()
	f.ringGlow:Hide()
	f.pulse = nil
	f.hazardOn = style == "Hazard"
	if style == "Classic" then f.gloss:Hide() else f.gloss:Show() end
	PartsShow(f.border, style ~= "Classic")
	PartsShow(f.accent, style == "Icon card")
	PartsShow(f.glow, style == "Glow icon")
	PartsSolid(f.accent, ACCENT, 0.9)
	f.timeOn = style ~= "Classic"
	if f.timeOn then f.time:Show() else f.time:Hide() end
	f.time:SetTextColor(1, 1, 1)

	if style == "Banner" or style == "Hazard" then
		local h = math.floor(size * 0.75)
		local accent = ACCENT
		if style == "Hazard" then
			-- Width 2.75 x height keeps the stripe texture at its own aspect (176 x 64 texels shown).
			f:SetWidth(math.floor(h * 2.75))
			accent = AMBER
			f.hazard:Show()
			f.time:SetTextColor(1, 0.85, 0.55)
		else
			f:SetWidth(h * 4)
		end
		f:SetHeight(h)
		f.panel:SetAllPoints(f)
		f.panel:SetVertexColor(PANEL[1], PANEL[2], PANEL[3], PANEL[4])
		f.panel:Show()
		Solid(f.edge, accent[1], accent[2], accent[3], 1)
		f.edge:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		f.edge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
		f.edge:SetWidth(3)
		f.edge:Show()
		f.iconBox:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -6)
		f.iconBox:SetWidth(h - 12)
		f.iconBox:SetHeight(h - 12)
		f.gloss:SetHeight(math.floor((h - 12) * 0.45))
		f.time:SetFont(font, math.floor(h * 0.55), "OUTLINE")
		f.time:SetJustifyH("RIGHT")
		f.time:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	else
		f:SetWidth(size)
		f:SetHeight(size)
		if style == "Alert" then
			-- Large warning triangle, the spell icon small in the lower right corner.
			local s = math.floor(size * 0.42)
			f.tri:Show()
			f.triBorder:Show()
			f.exclaim:ClearAllPoints()
			f.exclaim:SetPoint("CENTER", f, "CENTER", 0, -math.floor(size * 0.08))
			f.exclaim:SetWidth(math.floor(size * 0.46))
			f.exclaim:SetHeight(math.floor(size * 0.46))
			f.exclaim:Show()
			f.iconBox:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", math.floor(s * 0.45), -math.floor(s * 0.2))
			f.iconBox:SetWidth(s)
			f.iconBox:SetHeight(s)
			f.gloss:SetHeight(math.floor(s * 0.45))
			f.pulse = f.tri
		elseif style == "Rune ring" or style == "Fire ring" then
			-- Icon inside the ring's open centre, ring and glow around it.
			local s = math.floor(size * 0.56)
			f.iconBox:SetPoint("CENTER", f, "CENTER", 0, 0)
			f.iconBox:SetWidth(s)
			f.iconBox:SetHeight(s)
			f.gloss:SetHeight(math.floor(s * 0.45))
			-- Ring diameters put the bright band just outside the icon (measured radial profile:
			-- rune1c peaks at 0.44 and 0.75 of the radius, firering128 at 0.56).
			local d = 1.4
			if style == "Rune ring" then
				d = 1.6
				f.ring:SetTexture(RUNE)
				f.ring:SetVertexColor(1, 0.9, 0.6, 1)
			else
				f.ring:SetTexture(FIRERING)
				f.ring:SetVertexColor(1, 1, 1, 1)
			end
			f.ring:ClearAllPoints()
			f.ring:SetPoint("CENTER", f, "CENTER", 0, 0)
			f.ring:SetWidth(math.floor(size * d))
			f.ring:SetHeight(math.floor(size * d))
			f.ring:Show()
			f.ringGlow:ClearAllPoints()
			f.ringGlow:SetPoint("CENTER", f, "CENTER", 0, 0)
			f.ringGlow:SetWidth(math.floor(size * (d + 0.4)))
			f.ringGlow:SetHeight(math.floor(size * (d + 0.4)))
			f.ringGlow:SetVertexColor(1, 0.75, 0.35, 0.6)
			f.ringGlow:Show()
			f.pulse = f.ring
		else
			f.iconBox:SetAllPoints(f)
			f.gloss:SetHeight(math.floor(size * 0.45))
		end
		if style == "Glow icon" then
			f.time:SetFont(font, math.floor(size * 0.42), "THICKOUTLINE")
			f.time:SetJustifyH("CENTER")
			f.time:SetPoint("CENTER", f, "CENTER", 1, 0)
		else
			f.time:SetFont(font, math.max(12, math.floor(size * 0.3)), "OUTLINE")
			f.time:SetJustifyH("CENTER")
			if style == "Rune ring" or style == "Fire ring" then
				f.time:SetPoint("TOP", f, "BOTTOM", 0, -math.floor(size * 0.32))
				below = math.floor(size * 0.32)
			else
				f.time:SetPoint("TOP", f, "BOTTOM", 0, -5)
				below = 5
			end
			below = below + math.max(12, math.floor(size * 0.3))
		end
	end
	-- A countdown under the sign would sit behind the anchor box: lift the sign above it.
	if f.timeOn and below > 0 then
		f:ClearAllPoints()
		f:SetPoint("BOTTOM", self.frames.anchor, "TOP", 0, gap + below)
	end
end

-- Countdown text and the Glow icon pulse; called from the sign's OnUpdate.
function BigWigsWarningSign:UpdateSign(now)
	local f = self.frames.sign
	if f.timeOn then
		local left = c.endTime - now
		if left < 0 then left = 0 end
		if left < 10 then
			f.time:SetText(string.format("%.1f", left))
		else
			f.time:SetText(string.format("%d", math.floor(left + 0.5)))
		end
	end
	if f.hazardOn then
		local u = now * 0.6
		u = (u - math.floor(u)) * HAZARD_PERIOD
		f.hazard:SetTexCoord(u, u + HAZARD_SPAN, 0, 1)
	end
	if f.pulse then
		f.pulse:SetAlpha(0.7 + 0.3 * (0.5 + 0.5 * math.sin(now * 5)))
	end
	if f.glow[1]:IsShown() then
		local a = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(now * 5))
		for i = 1, table.getn(f.glow) do f.glow[i]:SetAlpha(a) end
	end
end

function BigWigsWarningSign:ResetPosition()
	--[[if not BigWigsWarningSign.frame then
	self:SetupFrames()
	end
	BigWigsWarningSign.frame:ClearAllPoints()
	--frame:SetPoint("CENTER", UIParent, "CENTER")
	--BigWigsWarningSign.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1000, 500)
	BigWigsWarningSign.frame:SetPoint("CENTER", 0, 150)
	self.db.profile.posx = nil
	self.db.profile.posy = nil]]

	if not self.frames or not self.frames.anchor then
		self:SetupFrames()
	end
	self.frames.anchor:ClearAllPoints()
	--frame:SetPoint("CENTER", UIParent, "CENTER")
	--BigWigsWarningSign.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1000, 500)
	self.frames.anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 100) --self.frames.anchor:SetPoint("CENTER", 0, 150)
	self.db.profile.posx = nil
	self.db.profile.posy = nil
end

function BigWigsWarningSign:SavePosition()
	--[[if not BigWigsWarningSign.frame then
	self:SetupFrames()
	end

	local s = BigWigsWarningSign.frame:GetEffectiveScale()
	self.db.profile.posx = BigWigsWarningSign.frame:GetLeft() * s
	self.db.profile.posy = BigWigsWarningSign.frame:GetTop() * s]]

	if not BigWigsWarningSign.frames.anchor then
		self:SetupFrames()
	end

	local s = BigWigsWarningSign.frames.anchor:GetEffectiveScale()
	self.db.profile.posx = BigWigsWarningSign.frames.anchor:GetLeft() * s
	self.db.profile.posy = BigWigsWarningSign.frames.anchor:GetTop() * s
end
