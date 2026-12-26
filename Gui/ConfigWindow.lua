-- Bigwigs-k5 options window.
-- Shows every option of BigWigs.cmdtable (the Ace2 options table that /bw and the old Dewdrop menu
-- used), so boss modules and plugins need no changes. Adds the General, Profiles and Timer deviations
-- pages. Opened by /bw without arguments and by the minimap icon (Options.lua).
-- Works on 1.12.1 and 1.14.2. Lua 5.0 syntax only.

BigWigsK5Config = {}
local C = BigWigsK5Config

local WIDTH, HEIGHT = 800, 540
local HEADER_H = 58
local BOTTOM_PAD = 10 -- free space under the rows of a page
local NAV_W = 220
local ROW_H = 26
local NAV_ROW_H = 24
local PAD = 16
local CONTROL_W = 200
-- The rows of a page stand in two columns; a section that needs the full width goes under them.
local LIST_W = WIDTH - NAV_W - 2 * PAD - 8
local COL_GAP = 12
local COL_W = (LIST_W - COL_GAP) / 2
local COL_CONTROL_W = 116 -- width of a slider, choice list or edit box in a column
local WIDE_TEXT = 80      -- a text line with more characters than this needs the full width

local COLOR = {
	bg = {0.050, 0.054, 0.070, 0.97},
	nav = {0.070, 0.075, 0.098, 1},
	line = {1, 1, 1, 0.07},
	hover = {1, 1, 1, 0.05},
	accent = {0.30, 0.68, 1.00},
	accent2 = {0.74, 0.38, 1.00},
	text = {0.92, 0.93, 0.96},
	muted = {0.55, 0.58, 0.66},
	off = {0.20, 0.21, 0.26},
	danger = {0.48, 0.14, 0.16},   -- buttons that reset, delete or switch off
	control = {0.11, 0.12, 0.15},
}

local ICON = "Interface\\AddOns\\Bigwigs-k5\\Icons\\core-enabled"
local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"

----------------------------------------------------------------
--      Drawing helpers
----------------------------------------------------------------

-- Solid color texture. 1.14.2 uses SetColorTexture (sharedxml\addonlist.lua:213),
-- 1.12.1 SetTexture(r, g, b, a) (Libs\Dewdrop-2.0 texture:SetTexture(1, 1, 1)).
local function Solid(t, r, g, b, a)
	if t.SetColorTexture then
		t:SetColorTexture(r, g, b, a or 1)
	else
		t:SetTexture(r, g, b, a or 1)
	end
end

local function Tex(parent, layer, c, a)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	if c then Solid(t, c[1], c[2], c[3], a or c[4] or 1) end
	return t
end

local function Gradient(t, orient, r1, g1, b1, a1, r2, g2, b2, a2)
	t:SetTexture(FLAT)
	if t.SetGradientAlpha then
		t:SetGradientAlpha(orient, r1, g1, b1, a1, r2, g2, b2, a2)
	else
		t:SetVertexColor(r1, g1, b1, a1)
	end
end

local function Text(parent, font, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFontObject(font or GameFontHighlight)
	fs:SetJustifyH("LEFT")
	return fs
end

local function SetColor(fs, c, a)
	fs:SetTextColor(c[1], c[2], c[3], a or 1)
end

-- 1px border made of four textures. Returns them (top, bottom, left, right), so the Oldskool skin can hide them.
local function Border(f, c, a)
	local top = Tex(f, "BORDER", c, a)
	top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0) top:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) top:SetHeight(1)
	local bottom = Tex(f, "BORDER", c, a)
	bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0) bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0) bottom:SetHeight(1)
	local left = Tex(f, "BORDER", c, a)
	left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0) left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0) left:SetWidth(1)
	local right = Tex(f, "BORDER", c, a)
	right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0) right:SetWidth(1)
	return top, bottom, left, right
end

-- Splits text into lines of at most "max" characters at spaces (the flat tooltip uses
-- single-line font strings, sized with GetStringWidth).
-- Uses only string.find and string.sub (same on Lua 5.0 and 5.1).
local function WrapText(text, max)
	local lines = {}
	local line = ""
	local pos = 1
	local len = string.len(text)
	while pos <= len do
		local s, e, word, sep = string.find(text, "^([^%s]+)(%s*)", pos)
		if not s then
			pos = pos + 1
		else
			if line == "" then
				line = word
			elseif string.len(line) + 1 + string.len(word) <= max then
				line = line .. " " .. word
			else
				table.insert(lines, line)
				line = word
			end
			if string.find(sep, "\n") then
				table.insert(lines, line)
				line = ""
			end
			pos = e + 1
		end
	end
	if line ~= "" then table.insert(lines, line) end
	return lines
end

-- Option tooltips use the addon's flat tooltip (C.TipShow below) instead of GameTooltip.
local tipOwner
local function ShowTip(owner, title, text)
	if not title and not text then return end
	local lines = {}
	if text and text ~= "" and text ~= title then
		local wrapped = WrapText(text, 48)
		local i
		for i = 1, table.getn(wrapped) do
			table.insert(lines, {text = wrapped[i], color = {COLOR.muted[1] + 0.2, COLOR.muted[2] + 0.2, COLOR.muted[3] + 0.2}})
		end
	end
	if tipOwner then tipOwner.k5hover = false end
	tipOwner = owner
	owner.k5hover = true
	C.TipShow(owner, title or "", lines, nil, "right")
end

local function HideTip()
	if tipOwner then tipOwner.k5hover = false end
	tipOwner = nil
	C.TipHide()
end

-- Flat button with a label. kind "accent" is filled, otherwise outlined.
local function FlatButton(parent, w, h, label, kind)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w)
	b:SetHeight(h)
	b.bg = Tex(b, "BACKGROUND", COLOR.control)
	b.bg:SetAllPoints(b)
	b.hl = Tex(b, "ARTWORK", {1, 1, 1}, 0.08)
	b.hl:SetAllPoints(b)
	b.hl:Hide()
	Border(b, COLOR.line, 0.12)
	b.text = Text(b, GameFontHighlightSmall)
	b.text:SetJustifyH("CENTER")
	b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	b.text:SetText(label or "")
	b.kind = kind
	if kind == "accent" then
		Solid(b.bg, COLOR.accent[1] * 0.55, COLOR.accent[2] * 0.55, COLOR.accent[3] * 0.55, 1)
	end
	b:SetScript("OnEnter", function(a1) local self = a1 or this
		self.hl:Show()
		if self.tipTitle or self.tipText then ShowTip(self, self.tipTitle, self.tipText) end
	end)
	b:SetScript("OnLeave", function(a1) local self = a1 or this
		self.hl:Hide()
		HideTip()
	end)
	return b
end

local function SetButtonEnabled(b, enabled)
	b.disabled = not enabled
	b:SetAlpha(enabled and 1 or 0.4)
end

-- Shared look for the plugin anchors (Plugins\WarningSign.lua builds its anchor with these).
C.COLOR = COLOR
C.Tex = Tex
C.Text = Text
C.Border = Border
C.FlatButton = FlatButton
C.Solid = Solid

-- Flat panel look for every frame the addon shows (anchors, Proximity, Frost Blast, popups, tooltip):
-- dark background, 1px border, 2px accent line on top, title top left. frame:SetAccent(r, g, b)
-- recolors the accent line (Proximity uses it for its green/red state). frame.k5panel lists the panel
-- textures (background, the four border lines, accent line); the Oldskool skin hides them.
function C.Panel(f, title)
	local bg = Tex(f, "BACKGROUND", COLOR.bg)
	bg:SetAllPoints(f)
	local b1, b2, b3, b4 = Border(f, COLOR.line, 0.12)
	local line = Tex(f, "ARTWORK", COLOR.accent, 1)
	line:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
	line:SetHeight(2)
	f.k5panel = {bg, b1, b2, b3, b4, line}
	f.k5accent = line
	f.SetAccent = function(self, r, g, b) Solid(self.k5accent, r, g, b, 1) end
	local fs = Text(f, GameFontNormal)
	fs:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -9)
	fs:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3])
	if title then fs:SetText(title) end
	return fs
end

----------------------------------------------------------------
--      Oldskool skin
----------------------------------------------------------------
-- Core profile key oldskool (nil = off; the "Oldskool skin" toggle on the Bars & colors page). While it is on, the
-- timer bars, the anchor boxes, the warning sign, the Proximity panel with its Frost Blast rows and the Loatheb
-- consumable icons are drawn as the original BigWigs-Kronos drew them. The saved look settings (bar style and
-- texture, sign style and size) are not changed, so the K5 look comes back as it was when the skin is switched off.
-- Bars, WarningSign, Proximity, FrostBlast and RaidTargets each have an ApplySkin method that puts their frames in the
-- current look.

function C.Oldskool()
	local db = BigWigs and BigWigs.db and BigWigs.db.profile
	return db and db.oldskool and true or false
end

do
	-- The original anchor box (BigWigs-Kronos Plugins\Bars.lua SetupFrames, the same box in Messages.lua and
	-- WarningSign.lua): dialog background with a tooltip border, a grey gradient strip behind a yellow centred
	-- title, and two red panel buttons. It was 175 x 75. Here it is drawn in the K5 box (200 x 68), because bars
	-- and messages hang off the box bottom edge and positions are saved by its top left corner. The buttons sit
	-- 12 under the centre instead of 15, so their 32 high art keeps the original distance to the bottom border.
	local BACKDROP = {
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", tile = true, tileSize = 16,
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	}
	local boxes = {}

	-- Red panel button of the original box: 40 x 25, the normal art 50 x 32 around its centre, the pushed and
	-- highlight art over the button. The original handed these textures to SetNormalTexture, SetPushedTexture and
	-- SetHighlightTexture; here the mouse scripts switch them, which works the same on 1.12.1 and 1.14.2.
	local function PanelButton(parent, label, onClick)
		local b = CreateFrame("Button", nil, parent)
		b:SetWidth(40)
		b:SetHeight(25)
		b.up = b:CreateTexture(nil, "ARTWORK")
		b.up:SetWidth(50)
		b.up:SetHeight(32)
		b.up:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.up:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up")
		b.up:SetTexCoord(0, 0.625, 0, 0.6875)
		b.down = b:CreateTexture(nil, "BACKGROUND")
		b.down:SetAllPoints(b)
		b.down:SetTexture("Interface\\Buttons\\UI-Panel-Button-Down")
		b.down:SetTexCoord(0, 0.625, 0, 0.6875)
		b.down:Hide()
		b.hl = b:CreateTexture(nil, "OVERLAY")
		b.hl:SetAllPoints(b)
		b.hl:SetTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
		b.hl:SetTexCoord(0, 0.625, 0, 0.6875)
		b.hl:SetBlendMode("ADD")
		b.hl:Hide()
		b.text = b:CreateFontString(nil, "OVERLAY")
		b.text:SetFontObject(GameFontHighlight)
		b.text:SetText(label)
		b.text:SetAllPoints(b)
		b:SetScript("OnEnter", function(a1) local self = a1 or this self.hl:Show() end)
		b:SetScript("OnLeave", function(a1) local self = a1 or this self.hl:Hide() end)
		b:SetScript("OnMouseDown", function(a1) local self = a1 or this self.up:Hide() self.down:Show() end)
		b:SetScript("OnMouseUp", function(a1) local self = a1 or this self.down:Hide() self.up:Show() end)
		-- A click that hides the box (Close) may leave no OnMouseUp or OnLeave behind.
		b:SetScript("OnHide", function(a1) local self = a1 or this self.hl:Hide() self.down:Hide() self.up:Show() end)
		b:SetScript("OnClick", onClick)
		return b
	end

	-- The old parts sit on a child frame over the box, so one Show or Hide switches them. 1.12.1 frames have
	-- SetBackdrop themselves; on 1.14.2 a frame needs the BackdropTemplate (sharedxml\backdrop.xml:5), and
	-- BackdropTemplateMixin is nil on 1.12.1, so no template is passed there.
	local function Build(f, b)
		local o = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
		o:SetAllPoints(f)
		o:SetBackdrop(BACKDROP)
		o:SetBackdropBorderColor(.5, .5, .5)
		o:SetBackdropColor(0, 0, 0)
		local fade = o:CreateTexture(nil, "BORDER")
		fade:SetWidth(194) -- 3 inside each edge, as 169 was in the 175 wide box
		fade:SetHeight(25)
		fade:SetPoint("TOP", o, "TOP", 0, -4)
		fade:SetBlendMode("ADD")
		Gradient(fade, "VERTICAL", .1, .1, .1, 0, .25, .25, .25, 1)
		o.header = o:CreateFontString(nil, "OVERLAY")
		o.header:SetFont(GameFontNormal:GetFont(), 14)
		o.header:SetWidth(150)
		o.header:SetTextColor(1, .8, 0)
		o.header:SetPoint("TOP", o, "TOP", 0, -10)
		o.test = PanelButton(o, b.test, b.onTest)
		o.test:SetPoint("RIGHT", o, "CENTER", -10, -12)
		o.close = PanelButton(o, b.close, b.onClose)
		o.close:SetPoint("LEFT", o, "CENTER", 10, -12)
		return o
	end

	-- Puts one box in the current look. The old parts are built the first time the skin is on; a box that never
	-- saw it stays exactly as it was built.
	local function Skin(f)
		local b = f.k5box
		local on = C.Oldskool()
		if on and not b.old then b.old = Build(f, b) end
		if not b.old then return end
		for i = 1, table.getn(b.k5) do
			if on then b.k5[i]:Hide() else b.k5[i]:Show() end
		end
		if on then
			b.old.header:SetText(b.title:GetText())
			b.old:Show()
		else
			b.old:Hide()
		end
		if b.badge then
			b.badge.old = on or nil
			b.badge:Refresh()
		end
	end

	-- Gives an anchor box the Oldskool look while the skin is on. k5: every K5 part of the box (textures, font
	-- strings and child frames), hidden while the old look shows. title: the K5 title, whose text the old title
	-- takes. test, close: the button labels. badge: the scale badge of the box (C.ScaleWheel) or nil.
	function C.OldBox(f, k5, title, test, close, onTest, onClose, badge)
		f.k5box = {k5 = k5, title = title, test = test, close = close, onTest = onTest, onClose = onClose, badge = badge}
		table.insert(boxes, f)
		Skin(f)
	end

	-- Puts every frame in the current look: the anchor boxes here, the rest in their plugins.
	function C.ApplyAllSkins()
		for i = 1, table.getn(boxes) do Skin(boxes[i]) end
		local list = {BigWigsBars, BigWigsWarningSign, BigWigsProximity, BigWigsFrostBlast, BigWigsRaidTargets}
		for i = 1, 5 do
			local p = list[i]
			if p and p.db and p.ApplySkin then p:ApplySkin() end
		end
	end
end

function C.SetOldskool(v)
	BigWigs.db.profile.oldskool = v and true or nil
	C.ApplyAllSkins()
end

----------------------------------------------------------------
--      Scale: one scale per section plus one global scale
----------------------------------------------------------------
-- Every section (bars, emphasized bars, messages, warning sign, proximity panel) keeps its own
-- scale in its plugin profile. The global scale (core profile key globalScale) multiplies all of them.
-- Each of those plugins has an ApplyScale method that sets section scale x global scale on its frames.

C.SCALE_MIN, C.SCALE_MAX, C.SCALE_STEP = 0.5, 2, 0.05

function C.GlobalScale()
	local db = BigWigs and BigWigs.db and BigWigs.db.profile
	local v = db and db.globalScale
	if type(v) ~= "number" then return 1 end
	return v
end

local scaleRows = {}

function C.RefreshScaleRows()
	for i = 1, table.getn(scaleRows) do scaleRows[i]:Refresh() end
end

function C.ApplyAllScales()
	-- The Frost Blast list is a section of the Proximity panel and scales with it.
	local list = {BigWigsBars, BigWigsMessages, BigWigsWarningSign, BigWigsProximity, BigWigsThreat, BigWigsRes, BigWigsRaidTargets}
	for i = 1, 7 do
		local p = list[i]
		if p and p.db and p.ApplyScale then p:ApplyScale() end
	end
	C.RefreshScaleRows()
end

function C.SetGlobalScale(v)
	BigWigs.db.profile.globalScale = v
	C.ApplyAllScales()
end

local function ConfigModeOn()
	return BigWigsK5Demo and BigWigsK5Demo:IsRunning()
end

-- The Proximity panel (with its Frost Blast section) stays on screen in a raid, so its wheel scaling and badge only work in
-- config mode (Gui/Demo.lua calls this); otherwise the panel would take the mouse wheel from the camera.
function C.ShowConfigRows(on)
	for i = 1, table.getn(scaleRows) do
		local r = scaleRows[i]
		if r.configOnly then
			r.owner:EnableMouseWheel(on and true or false)
			r.configShown = on and true or nil
			r:Sync()
		end
	end
end

-- Keeps the top left corner of a frame where it is on screen while its scale changes.
function C.SetScaleKeepTopLeft(f, scale)
	local left, top = f:GetLeft(), f:GetTop()
	local old = f:GetEffectiveScale()
	f:SetScale(scale)
	if left and top then
		local new = f:GetEffectiveScale()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / new, top * old / new)
	end
end

-- Mouse wheel over an anchor or panel: wheel up/down scales its section by 5 percent, with Shift by
-- 1 percent, from 50 to 200 percent. With Ctrl held the wheel sets the opacity of the section's frames
-- instead (alphaGet/alphaSet): 5 percent a step, from 20 to 100 percent. A small badge in the title bar
-- shows the section scale; it lights up in the accent color while scrolling or hovering and fades back
-- after. After a Ctrl wheel step it shows the opacity, with a small swatch drawn at that opacity, for
-- ALPHA_SHOW seconds, then the scale again.
-- The wheel delta is arg1 on 1.12.1 (FrameXML UIPanelTemplates.xml:208-209) and the second handler
-- argument on 1.14.2 (framexml floatingchatframe.lua:124), the same "a2 or arg1" this window uses.
-- IsControlKeyDown exists on both clients (1.12.1 Blizzard_AuctionUI.lua:1096, 1.14.2 framexml chatframe.lua:962).
-- Frame alpha passes down to every child frame and region on both clients (1.12.1 FrameXML ComboFrame.lua:14
-- fades ComboFrame, whose combo points are child frames, ComboFrame.xml:63-64), so each plugin sets its opacity
-- on its top frame and its own fades and flashes keep working on the children.
-- The badge is its own frame on UIParent that follows its owner (shown, scale, strata, level): the Proximity and
-- Threat panels are both the anchor and the frame that gets the opacity, and a badge inside them would fade too.
-- It takes no mouse, so the wheel and hover still reach the owner under it.
local BADGE_FADE = 0.8
local ALPHA_SHOW = 1.5
C.ALPHA_MIN, C.ALPHA_MAX, C.ALPHA_STEP = 0.2, 1, 0.05
function C.ScaleWheel(f, get, set, rightInset, configOnly, alphaGet, alphaSet)
	local badge = CreateFrame("Frame", nil, UIParent)
	badge:Hide()
	badge:SetWidth(46)
	badge:SetHeight(16)
	badge:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(rightInset or 8), -8)
	badge.bg = Tex(badge, "BACKGROUND", COLOR.control)
	badge.bg:SetAllPoints(badge)
	badge.text = Text(badge, GameFontHighlightSmall)
	badge.text:SetPoint("CENTER", badge, "CENTER", 0, 0)
	-- Opacity swatch: a muted frame with an accent fill drawn at the section opacity.
	badge.swatch = Tex(badge, "BORDER", COLOR.muted)
	badge.swatch:SetWidth(7)
	badge.swatch:SetHeight(7)
	badge.swatch:SetPoint("LEFT", badge, "LEFT", 5, 0)
	badge.fill = Tex(badge, "ARTWORK", COLOR.accent)
	badge.fill:SetWidth(5)
	badge.fill:SetHeight(5)
	badge.fill:SetPoint("CENTER", badge.swatch, "CENTER", 0, 0)
	badge.owner = f
	badge.configOnly = configOnly
	badge.configShown = ConfigModeOn() and true or nil
	badge.glow = 0
	local function Paint()
		local g = badge.glow
		-- Oldskool skin (badge.old, set by the skin code of the owner): white text, no flat background.
		if badge.old then
			local v = 0.75 + 0.25 * g
			badge.text:SetTextColor(v, v, v)
			Solid(badge.bg, COLOR.control[1], COLOR.control[2], COLOR.control[3], 0)
			return
		end
		local m, a = COLOR.muted, COLOR.accent
		badge.text:SetTextColor(m[1] + (a[1] - m[1]) * g, m[2] + (a[2] - m[2]) * g, m[3] + (a[3] - m[3]) * g)
		Solid(badge.bg, COLOR.control[1], COLOR.control[2], COLOR.control[3], 0.6 + 0.4 * g)
	end
	-- Shown only while the owner is visible (and, for a config only badge, in config mode), at the owner's
	-- scale and one step above its frame level.
	badge.Sync = function(self)
		if f:IsVisible() and (not configOnly or self.configShown) then
			self:SetFrameStrata(f:GetFrameStrata())
			self:SetFrameLevel(f:GetFrameLevel() + 10)
			self:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale())
			self:Show()
		else
			self:Hide()
		end
	end
	badge.Refresh = function(self)
		if self.alphaLeft and alphaGet then
			local v = alphaGet() or 1
			self.text:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
			self.text:SetPoint("CENTER", self, "CENTER", 5, 0)
			if self.old then
				Solid(self.fill, 1, 1, 1, v)
			else
				Solid(self.fill, COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], v)
			end
			self.swatch:Show()
			self.fill:Show()
		else
			local v = get() or 1
			self.text:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
			self.text:SetPoint("CENTER", self, "CENTER", 0, 0)
			self.swatch:Hide()
			self.fill:Hide()
		end
		if self:IsShown() then self:SetScale(f:GetEffectiveScale() / UIParent:GetEffectiveScale()) end
		Paint()
	end
	badge:SetScript("OnUpdate", function(a1, a2)
		local elapsed = a2 or arg1 or 0
		if badge.alphaLeft then
			badge.alphaLeft = badge.alphaLeft - elapsed
			if badge.alphaLeft <= 0 then
				badge.alphaLeft = nil
				badge:Refresh()
			end
		end
		if badge.hover or badge.glow <= 0 then return end
		badge.glow = badge.glow - elapsed / BADGE_FADE
		if badge.glow < 0 then badge.glow = 0 end
		Paint()
	end)
	f:EnableMouseWheel((not configOnly or ConfigModeOn()) and true or false)
	f:SetScript("OnMouseWheel", function(a1, a2)
		local delta = a2 or arg1
		if not delta or delta == 0 then return end
		if alphaSet and IsControlKeyDown() then
			local v = alphaGet() or 1
			local n = math.floor((v + (delta > 0 and C.ALPHA_STEP or -C.ALPHA_STEP)) * 100 + 0.5) / 100
			if n < C.ALPHA_MIN then n = math.min(v, C.ALPHA_MIN) end
			if n > C.ALPHA_MAX then n = math.max(v, C.ALPHA_MAX) end
			alphaSet(n)
			badge.alphaLeft = ALPHA_SHOW
		else
			local step = IsShiftKeyDown() and 0.01 or C.SCALE_STEP
			local v = get() or 1
			local n = math.floor((v + (delta > 0 and step or -step)) * 100 + 0.5) / 100
			if n < C.SCALE_MIN then n = math.min(v, C.SCALE_MIN) end
			if n > C.SCALE_MAX then n = math.max(v, C.SCALE_MAX) end
			set(n)
			badge.alphaLeft = nil
		end
		badge.glow = 1
		badge:Refresh()
	end)
	-- Hover lights the badge so it is clear the frame reacts to the wheel. HookScript does not exist on
	-- 1.12.1, so any OnEnter/OnLeave/OnShow/OnHide the frame already has is called from here.
	local oldEnter, oldLeave = f:GetScript("OnEnter"), f:GetScript("OnLeave")
	local oldShow, oldHide = f:GetScript("OnShow"), f:GetScript("OnHide")
	f:SetScript("OnEnter", function(a1)
		if oldEnter then oldEnter(a1) end
		badge.hover = true
		badge.glow = 1
		Paint()
	end)
	f:SetScript("OnLeave", function(a1)
		if oldLeave then oldLeave(a1) end
		badge.hover = nil
	end)
	f:SetScript("OnShow", function(a1)
		if oldShow then oldShow(a1) end
		badge:Sync()
	end)
	f:SetScript("OnHide", function(a1)
		if oldHide then oldHide(a1) end
		badge.hover = nil
		badge:Hide()
	end)
	badge:Refresh()
	badge:Sync()
	table.insert(scaleRows, badge)
	return badge
end

-- Drag grip: six small dots (2 x 3) that mark a frame as draggable, the usual "grip" sign instead of a
-- "Drag to move" text. Muted by default, accent color while the mouse is over the frame. Returns the
-- grip frame; the caller places it.
function C.DragGrip(f)
	local g = CreateFrame("Frame", nil, f)
	g:SetWidth(6)
	g:SetHeight(10)
	g.dots = {}
	for row = 0, 2 do
		for col = 0, 1 do
			local d = Tex(g, "OVERLAY", COLOR.muted)
			d:SetWidth(2)
			d:SetHeight(2)
			d:SetPoint("TOPLEFT", g, "TOPLEFT", col * 4, -row * 4)
			table.insert(g.dots, d)
		end
	end
	local function Paint(c)
		for i = 1, table.getn(g.dots) do Solid(g.dots[i], c[1], c[2], c[3], 1) end
	end
	-- HookScript does not exist on 1.12.1, so any OnEnter/OnLeave the frame already has is called from here.
	local oldEnter, oldLeave = f:GetScript("OnEnter"), f:GetScript("OnLeave")
	f:SetScript("OnEnter", function(a1)
		if oldEnter then oldEnter(a1) end
		Paint(COLOR.accent)
	end)
	f:SetScript("OnLeave", function(a1)
		if oldLeave then oldLeave(a1) end
		Paint(COLOR.muted)
	end)
	return g
end

-- Movable anchor box: panel, drag grip, title and the flat Test and Close buttons. With scaleGet and scaleSet the
-- mouse wheel over the box scales its section (C.ScaleWheel) and a badge in the title bar shows the
-- scale; with alphaGet and alphaSet, Ctrl and the wheel set the section opacity.
-- Returns the title, the Test button, the Close button and the badge.
function C.AnchorBox(f, title, onTest, onClose, scaleGet, scaleSet, alphaGet, alphaSet)
	f:SetWidth(200)
	f:SetHeight(68)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	local fs = C.Panel(f, title)
	local grip = C.DragGrip(f)
	grip:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -12)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -9)
	local badge
	if scaleGet then badge = C.ScaleWheel(f, scaleGet, scaleSet, nil, nil, alphaGet, alphaSet) end
	local test = FlatButton(f, 86, 22, "Test", "accent")
	test:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
	test:SetScript("OnClick", onTest)
	local close = FlatButton(f, 86, 22, "Close")
	close:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
	close:SetScript("OnClick", onClose)
	-- Oldskool skin: the original box instead of these parts (C.OldBox).
	local k5 = {fs, grip, test, close}
	for i = 1, table.getn(f.k5panel) do table.insert(k5, f.k5panel[i]) end
	C.OldBox(f, k5, fs, "Test", "Close", onTest, onClose, badge)
	return fs, test, close, badge
end

-- Small flat "X" close button in the top right corner of a panel.
function C.CloseButton(f, onClick)
	local b = FlatButton(f, 18, 18, "X")
	b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -6)
	b:SetScript("OnClick", onClick)
	return b
end

-- Flat look for a UIPanelScrollFrameTemplate scroll bar. Part names are the same on both clients:
-- $parentScrollBar with $parentScrollUpButton, $parentScrollDownButton and $parentThumbTexture
-- (1.12.1 FrameXML\UIPanelTemplates.xml UIPanelScrollBarTemplate, 1.14.2
-- sharedxml\secureuipaneltemplates.xml UIPanelScrollBarTemplate). The arrows are hidden; the
-- mouse wheel and the thumb still scroll.
function C.FlatScrollBar(scrollName)
	local bar = getglobal(scrollName .. "ScrollBar")
	if not bar or bar.k5flat then return end
	bar.k5flat = true
	local up = getglobal(scrollName .. "ScrollBarScrollUpButton")
	local down = getglobal(scrollName .. "ScrollBarScrollDownButton")
	if up then up:SetAlpha(0) up:EnableMouse(false) end
	if down then down:SetAlpha(0) down:EnableMouse(false) end
	local track = Tex(bar, "BACKGROUND", COLOR.control)
	track:SetPoint("TOP", bar, "TOP", 0, 0)
	track:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
	track:SetWidth(6)
	local thumb = getglobal(scrollName .. "ScrollBarThumbTexture")
	if thumb then
		Solid(thumb, COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.8)
		thumb:SetWidth(6)
		thumb:SetHeight(28)
	end
end

-- Flat tooltip of the addon (minimap icon). Lines are single-line font strings sized with
-- GetStringWidth (FuBarPlugin-2.0.lua:506 uses it on 1.12.1). A line with a click function becomes
-- a button; the tooltip stays open while the mouse is on the owner or on the tooltip.
local tip
local function TipLine(i)
	local b = tip.lines[i]
	if b then return b end
	b = CreateFrame("Button", nil, tip)
	b:SetHeight(16)
	b.hl = Tex(b, "BACKGROUND", {1, 1, 1}, 0.07)
	b.hl:SetAllPoints(b)
	b.hl:Hide()
	b.text = Text(b, GameFontHighlightSmall)
	b.text:SetPoint("LEFT", b, "LEFT", 0, 0)
	b:SetScript("OnEnter", function(a1) local self = a1 or this
		tip.inside = true
		if self.func then self.hl:Show() end
	end)
	b:SetScript("OnLeave", function(a1) local self = a1 or this
		tip.inside = false
		self.hl:Hide()
	end)
	b:SetScript("OnClick", function(a1) local self = a1 or this
		if self.func then self.func(self.arg) end
	end)
	tip.lines[i] = b
	return b
end

function C.TipShow(owner, title, lines, hint, side)
	if not tip then
		tip = CreateFrame("Frame", "BigWigsK5Tooltip", UIParent)
		tip:SetFrameStrata("TOOLTIP")
		tip:SetClampedToScreen(true)
		tip:EnableMouse(true)
		tip.title = C.Panel(tip)
		tip.hint = Text(tip, GameFontHighlightSmall)
		tip.hint:SetTextColor(COLOR.muted[1], COLOR.muted[2], COLOR.muted[3])
		tip.lines = {}
		tip:SetScript("OnEnter", function() tip.inside = true end)
		tip:SetScript("OnLeave", function() tip.inside = false end)
		-- OnUpdate elapsed time: argument on 1.14.2, global arg1 on 1.12.1.
		tip:SetScript("OnUpdate", function(a1, a2)
			local elapsed = a2 or arg1 or 0.02
			if tip.inside or (tip.owner and tip.owner.k5hover) then
				tip.away = 0
			else
				tip.away = (tip.away or 0) + elapsed
				if tip.away > 0.25 then tip:Hide() end
			end
		end)
	end
	tip.owner = owner
	tip.away = 0
	tip.title:SetText(title or "")
	local w = tip.title:GetStringWidth()
	local y = -28
	local n = table.getn(lines)
	local i
	for i = 1, n do
		local b = TipLine(i)
		local l = lines[i]
		b.text:SetText(l.text)
		if l.color then b.text:SetTextColor(l.color[1], l.color[2], l.color[3]) else b.text:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3]) end
		b.func = l.func
		b.arg = l.arg
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y)
		b:SetPoint("RIGHT", tip, "RIGHT", -10, 0)
		b:Show()
		if b.text:GetStringWidth() > w then w = b.text:GetStringWidth() end
		y = y - 16
	end
	for i = n + 1, table.getn(tip.lines) do tip.lines[i]:Hide() end
	tip.hint:SetText(hint or "")
	tip.hint:ClearAllPoints()
	tip.hint:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y - 6)
	if hint and tip.hint:GetStringWidth() > w then w = tip.hint:GetStringWidth() end
	tip:SetWidth(w + 20)
	tip:SetHeight(-y + (hint and 26 or 8))
	tip:ClearAllPoints()
	if side == "right" then
		tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
	else
		tip:SetPoint("TOPRIGHT", owner, "BOTTOMLEFT", 0, 0)
	end
	tip:Show()
end

function C.TipHide()
	if tip then tip:Hide() end
end

-- Flat message popup with an optional copyable line (replaces Blizzard StaticPopup dialogs).
local popup
function C.Popup(text, copy)
	if not popup then
		popup = CreateFrame("Frame", "BigWigsK5Popup", UIParent)
		popup:SetFrameStrata("DIALOG")
		popup:SetWidth(360)
		popup:SetPoint("TOP", UIParent, "TOP", 0, -160)
		popup:EnableMouse(true)
		popup:SetClampedToScreen(true)
		C.Panel(popup, "Big Wigs")
		popup.text = Text(popup, GameFontHighlight)
		popup.text:SetPoint("TOPLEFT", popup, "TOPLEFT", 12, -32)
		popup.text:SetPoint("RIGHT", popup, "RIGHT", -12, 0)
		popup.text:SetJustifyH("CENTER")
		popup.edit = CreateFrame("EditBox", "BigWigsK5PopupEdit", popup, "BigWigsK5EditBoxTemplate")
		popup.edit:SetWidth(300)
		popup.edit:SetTextInsets(6, 6, 0, 0)
		local ebg = Tex(popup.edit, "BACKGROUND", COLOR.control)
		ebg:SetAllPoints(popup.edit)
		Border(popup.edit, COLOR.line, 0.12)
		popup.edit:SetScript("OnEscapePressed", function() popup:Hide() end)
		popup.edit:SetScript("OnEditFocusGained", function() popup.edit:HighlightText() end)
		popup.edit:SetScript("OnTextChanged", function()
			if popup.copy and popup.edit:GetText() ~= popup.copy then popup.edit:SetText(popup.copy) popup.edit:HighlightText() end
		end)
		popup.close = FlatButton(popup, 100, 22, "Close", "accent")
		popup.close:SetPoint("BOTTOM", popup, "BOTTOM", 0, 12)
		popup.close:SetScript("OnClick", function() popup:Hide() end)
	end
	popup.text:SetText(text or "")
	popup.copy = copy
	local h = 32 + 16 * 3 + 12
	if copy then
		popup.edit:ClearAllPoints()
		popup.edit:SetPoint("TOP", popup, "TOP", 0, -(32 + 16 * 3))
		popup.edit:SetText(copy)
		popup.edit:Show()
		h = h + 30
	else
		popup.edit:Hide()
	end
	popup:SetHeight(h + 34)
	popup:Show()
	if copy then popup.edit:SetFocus() popup.edit:HighlightText() end
end

----------------------------------------------------------------
--      Ace2 options table reading
----------------------------------------------------------------
-- Same rules as the old dropdown (Libs\Dewdrop-2.0\Dewdrop-2.0.lua:986-1060): handler is inherited,
-- hidden/disabled may be a value, a function or a handler method name, order defaults to 100 and
-- negative orders sort after positive ones. A child without its own get/set under a group with
-- pass = true uses the group's get/set with its key as first argument (Plugins\WarningSign.lua:87).

local function Eval(value, handler)
	if type(value) == "function" then return value() end
	if type(value) == "string" then
		if handler and type(handler[value]) == "function" then return handler[value](handler) end
		return nil
	end
	return value
end

local function MakeNode(opt, key, parent)
	local node = {opt = opt, key = key, parent = parent}
	node.handler = opt.handler or (parent and parent.handler)
	node.path = (parent and parent.path or "") .. "/" .. tostring(key)
	return node
end

local function NodeName(node)
	return node.opt.guiName or node.opt.name or tostring(node.key)
end

local function IsHidden(node)
	return Eval(node.opt.guiHidden, node.handler) or Eval(node.opt.hidden, node.handler)
end

local function IsDisabled(node)
	local n = node
	while n do
		if Eval(n.opt.disabled, n.handler) then return true end
		n = n.parent
	end
	return false
end

-- Returns the function or method name for field, the pass key (or nil) and the handler.
local function Resolve(node, field)
	local f = node.opt[field]
	if f ~= nil then return f, nil, node.handler end
	local p = node.parent
	if p and p.opt.pass then return p.opt[field], node.key, p.handler end
	return nil, nil, nil
end

local function NodeGet(node)
	local f, pass, h = Resolve(node, "get")
	if type(f) == "function" then
		if pass ~= nil then return f(pass) end
		return f()
	elseif type(f) == "string" and h and type(h[f]) == "function" then
		if pass ~= nil then return h[f](h, pass) end
		return h[f](h)
	end
	return nil
end

local function NodeSet(node, v)
	local f, pass, h = Resolve(node, "set")
	if type(f) == "function" then
		if pass ~= nil then f(pass, v) else f(v) end
	elseif type(f) == "string" and h and type(h[f]) == "function" then
		if pass ~= nil then h[f](h, pass, v) else h[f](h, v) end
	end
end

local function NodeSetColor(node, r, g, b, a)
	local f, pass, h = Resolve(node, "set")
	if type(f) == "function" then
		if pass ~= nil then
			if a then f(pass, r, g, b, a) else f(pass, r, g, b) end
		else
			if a then f(r, g, b, a) else f(r, g, b) end
		end
	elseif type(f) == "string" and h and type(h[f]) == "function" then
		if pass ~= nil then
			if a then h[f](h, pass, r, g, b, a) else h[f](h, pass, r, g, b) end
		else
			if a then h[f](h, r, g, b, a) else h[f](h, r, g, b) end
		end
	end
end

local function NodeExec(node)
	local f, h = node.opt.func, node.handler
	if type(f) == "function" then
		f()
	elseif type(f) == "string" and h and type(h[f]) == "function" then
		h[f](h)
	end
end

-- Bosses page order: raids in progression order, bosses in encounter order, trash and other
-- entries after the bosses of their raid. Keyed by the untranslated boss name each module
-- passes to ModuleDeclaration (module.bossSync, Core.lua), so it works with any locale.
-- The open-world bosses share the "Outdoor Raid Bosses" group (Core.lua ModuleDeclaration),
-- which comes last.
local BOSS_ORDER = {
	{ -- Molten Core
		"Lucifron", "Magmadar", "Gehennas", "Garr", "Shazzrah", "Baron Geddon", "Sulfuron Harbinger",
		"Golemagg the Incinerator", "Majordomo Executus", "Ragnaros",
	},
	{ -- Onyxia's Lair
		"Onyxia",
	},
	{ -- Blackwing Lair
		"Razorgore the Untamed", "Vaelastrasz the Corrupt", "Broodlord Lashlayer", "Firemaw", "Ebonroc",
		"Flamegor", "Chromaggus", "Nefarian",
		"Death Talon Wyrmguard",
	},
	{ -- Zul'Gurub
		"High Priest Venoxis", "High Priestess Jeklik", "High Priestess Mar'li", "Bloodlord Mandokir",
		"Gri'lek", "Hazza'rah", "Renataki", "Wushoolay", "Gahz'ranka", "High Priest Thekal",
		"High Priestess Arlokk", "Jin'do the Hexxer", "Hakkar",
	},
	{ -- Ruins of Ahn'Qiraj
		"Kurinnaxx", "General Rajaxx", "Moam", "Buru the Gorger", "Ayamiss the Hunter", "Ossirian the Unscarred",
		"Anubisath Guardian", "Flesh Hunter",
	},
	{ -- Ahn'Qiraj
		"The Prophet Skeram", "The Bug Family", "Battleguard Sartura", "Fankriss the Unyielding", "Viscidus",
		"Princess Huhuran", "The Twin Emperors", "Ouro", "C'Thun",
		"Anubisath Defender", "Anubisath Sentinel", "Anubisath Warder", "Qiraji Champion", "Qiraji Mindslayer",
	},
	{ -- Naxxramas: Arachnid, Plague, Military, Construct, Frostwyrm Lair
		"Anub'Rekhan", "Grand Widow Faerlina", "Maexxna",
		"Noth the Plaguebringer", "Heigan the Unclean", "Loatheb",
		"Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen",
		"Patchwerk", "Grobbulus", "Gluth", "Thaddius",
		"Sapphiron", "Kel'Thuzad",
		"Living Monstrosity", "Venom Stalker", "Deathknight Captain",
	},
	{ -- Upper Blackrock Spire
		"General Drakkisath",
	},
	{ -- Dire Maul
		"Captain Kromcrush", "King Gordok",
	},
	{ -- Outdoor Raid Bosses group: open-world bosses
		"Azuregos", "Lord Kazzak", "Emeriss", "Lethon", "Taerar", "Ysondre",
	},
}
local bossRankByEnglish = {}
for r = 1, table.getn(BOSS_ORDER) do
	for i = 1, table.getn(BOSS_ORDER[r]) do
		bossRankByEnglish[BOSS_ORDER[r][i]] = r * 100 + i
	end
end

-- Raid number * 100 + place in the raid, nil for a boss that is in no list. name: module.bossSync
function C.BossRank(name) return bossRankByEnglish[name] end

-- Rank of each boss option group, keyed by its display name (the module name, which is the
-- translated boss name: Core.lua ModuleDeclaration and RegisterModule).
local function BossRanksByName()
	local byName = {}
	for name, module in BigWigs:IterateModules() do
		if module.bossSync and module.translatedName then
			byName[module.translatedName] = bossRankByEnglish[module.bossSync]
		end
	end
	return byName
end

-- A boss group ranks by its boss; a raid group ranks by its first ranked boss, rounded to the raid.
local function OptionRank(opt, byName)
	if type(opt) ~= "table" or opt.type ~= "group" then return nil end
	if type(opt.name) == "string" and byName[opt.name] then return byName[opt.name] end
	if type(opt.args) ~= "table" then return nil end
	local best
	for _, v in pairs(opt.args) do
		if type(v) == "table" and v.type == "group" and type(v.name) == "string" then
			local r = byName[v.name]
			if r and (not best or r < best) then best = r end
		end
	end
	if best then return math.floor(best / 100) * 100 end
	return nil
end

local sortArgs
local sortRank
local function SortKeys(a, b)
	local ra, rb = sortRank[a], sortRank[b]
	if ra or rb then
		if ra and rb then
			if ra ~= rb then return ra < rb end
		elseif ra then
			return true
		else
			return false
		end
	end
	local A, B = sortArgs[a], sortArgs[b]
	local ao, bo = A.order or 100, B.order or 100
	if ao ~= bo then
		if ao < 0 and bo >= 0 then return false end
		if bo < 0 and ao >= 0 then return true end
		return ao < bo
	end
	local an = string.upper(tostring(A.guiName or A.name or a))
	local bn = string.upper(tostring(B.guiName or B.name or b))
	if an ~= bn then return an < bn end
	return tostring(a) < tostring(b)
end

-- guiArgs: a function that makes the rows of this window, for a page whose rows change (Plugins\AddMarks.lua).
local function Children(node)
	local list = {}
	local args = node.opt.guiArgs and node.opt.guiArgs() or node.opt.args
	if type(args) ~= "table" then return list end
	local keys = {}
	for k, v in pairs(args) do
		if type(v) == "table" then table.insert(keys, k) end
	end
	local byName = BossRanksByName()
	sortRank = {}
	for i = 1, table.getn(keys) do
		sortRank[keys[i]] = OptionRank(args[keys[i]], byName)
	end
	sortArgs = args
	table.sort(keys, SortKeys)
	sortArgs = nil
	sortRank = nil
	for i = 1, table.getn(keys) do
		local child = MakeNode(args[keys[i]], keys[i], node)
		if not IsHidden(child) then table.insert(list, child) end
	end
	return list
end

local function HasGroupChildren(node)
	local args = node.opt.args
	if type(args) ~= "table" then return false end
	for _, v in pairs(args) do
		if type(v) == "table" and v.type == "group" then return true end
	end
	return false
end

-- "text" options with a validate table are a choice list. The table is either a list
-- {"a", "b"} (value = label) or a map {key = label}. Returns an ordered list of {value, label}.
local function Choices(validate)
	local out = {}
	if type(validate) ~= "table" then return out end
	if validate[1] ~= nil then
		for i = 1, table.getn(validate) do
			table.insert(out, {validate[i], tostring(validate[i])})
		end
	else
		for k, v in pairs(validate) do
			table.insert(out, {k, tostring(v)})
		end
		table.sort(out, function(x, y) return string.upper(x[2]) < string.upper(y[2]) end)
	end
	return out
end

local function ChoiceLabel(validate, value)
	if type(validate) ~= "table" then return tostring(value or "") end
	if validate[1] ~= nil then return tostring(value or "") end
	if value ~= nil and validate[value] ~= nil then return tostring(validate[value]) end
	return tostring(value or "")
end

local function FormatRange(opt, v)
	if type(v) ~= "number" then return "" end
	if opt.isPercent then return string.format("%d%%", math.floor(v * 100 + 0.5)) end
	local step = opt.step or 0
	if step >= 1 and math.floor(v) == v then return string.format("%d", v) .. (opt.suffix or "") end
	if step >= 0.1 then return string.format("%.1f", v) end
	return string.format("%.2f", v)
end

----------------------------------------------------------------
--      Window state
----------------------------------------------------------------

local frame            -- the window
local navSlots = {}    -- nav row widgets
local rowSlots = {}    -- content row widgets, two for each line: left (or full width) and right
local navEntries = {}  -- current nav list
local rows = {}        -- current content rows (nodes)
local navOffset, rowOffset = 0, 0
local expanded = {}    -- nav path -> true
local selected         -- selected nav entry id (page name or node path)
local current          -- node shown in the content area (nil for a special page)
local special          -- "profiles" when a special page with its own layout is shown
local popup            -- choice list

local function Profile()
	if BigWigsOptions and BigWigsOptions.db and BigWigsOptions.db.profile then
		return BigWigsOptions.db.profile
	end
	return {}
end

----------------------------------------------------------------
--      Special pages built as option tables
----------------------------------------------------------------

local function RunningBossModules()
	local list = {}
	for name, module in BigWigs:IterateModules() do
		if module:IsBossModule() and BigWigs:IsModuleActive(module) then
			table.insert(list, name)
		end
	end
	return list
end

local function NoneRunning()
	return table.getn(RunningBossModules()) == 0
end

local function GeneralOptions()
	local running = RunningBossModules()
	table.sort(running)
	local runningText = "None running."
	if table.getn(running) > 0 then runningText = table.concat(running, ", ") end
	return {
		type = "group",
		name = "General",
		desc = "Big Wigs core settings and the running boss modules.",
		args = {
			active = {
				type = "toggle", order = 1,
				name = "Big Wigs enabled",
				desc = "Switch Big Wigs on or off.",
				get = function() return BigWigs:IsActive() end,
				set = function(v) BigWigs:ToggleActive(v) end,
			},
			minimap = {
				type = "toggle", order = 2,
				name = "Minimap icon",
				desc = "Show the Big Wigs icon on the minimap.",
				hidden = function() return IsAddOnLoaded("FuBar") end,
				get = function() return BigWigsOptions.minimapFrame and BigWigsOptions.minimapFrame:IsShown() or false end,
				set = function(v)
					if v then BigWigsOptions:Show() else BigWigsOptions:Hide() end
					C:FixMinimapButton()
				end,
			},
			header1 ={type = "header", order = 10, name = "Running boss modules"},
			running = {
				type = "description", order = 11,
				name = runningText,
			},
			reset = {
				type = "execute", order = 12,
				name = "Reset running modules",
				desc = "Reset every running boss module.",
				disabled = NoneRunning,
				func = function()
					local list = RunningBossModules()
					for i = 1, table.getn(list) do BigWigs:BigWigs_RebootModule(list[i]) end
					BigWigs:Print("All running modules have been reset.")
				end,
			},
			rebootall = {
				type = "execute", order = 13,
				name = "Reboot for the raid",
				desc = "Reboot every running boss module for all raid members. Requires assistant or raid leader.",
				disabled = function() return NoneRunning() or not BigWigsK5Compat:IsRaidLeaderOrOfficer() end,
				func = function()
					for name, module in BigWigs:IterateModules() do
						if module:IsBossModule() and BigWigs:IsModuleActive(module) then
							BigWigs:TriggerEvent("BigWigs_SendSync", "RebootModule " .. tostring(module))
						end
					end
					BigWigs:Print("All running modules have been rebooted for all raid members.")
				end,
			},
			disableall = {
				type = "execute", order = 14,
				name = "Disable running modules",
				desc = "Disable every running boss module.",
				danger = true,
				disabled = NoneRunning,
				func = function()
					for name, module in BigWigs:IterateModules() do
						if module:IsBossModule() and BigWigs:IsModuleActive(module) then
							BigWigs:ToggleModuleActive(module, false)
						end
					end
					BigWigs:Print("All running modules have been disabled.")
				end,
			},
		},
	}
end

local function TimerOptions()
	local opt = {
		type = "group",
		name = "Timer deviations",
		desc = "Warns you when a boss timer runs off its standard length, and lists what was recorded.",
		args = {},
	}
	local tc = BigWigsTimerCheck
	if tc and tc.consoleOptions and type(tc.consoleOptions.args) == "table" then
		opt.handler = tc.consoleOptions.handler
		opt.pass = tc.consoleOptions.pass
		opt.get = tc.consoleOptions.get
		opt.set = tc.consoleOptions.set
		for k, v in pairs(tc.consoleOptions.args) do opt.args[k] = v end
	end
	opt.args.zzlogheader = {type = "header", order = 500, name = "Bars per raid (newest first)", guiWide = true}
	local lines = tc and tc.GetLogLines and tc:GetLogLines(60) or {}
	if table.getn(lines) == 0 then
		opt.args.zzlog0 = {type = "description", order = 501, name = "Nothing recorded yet."}
	end
	for i = 1, table.getn(lines) do
		opt.args["zzlog" .. i] = {type = "description", order = 500 + i, name = lines[i]}
	end
	local attempts = tc and tc.GetAttemptLines and tc:GetAttemptLines() or {}
	opt.args.zzattheader = {type = "header", order = 800, name = "Logged boss attempts (timer logger)", guiWide = true}
	if table.getn(attempts) == 0 then
		opt.args.zzatt0 = {type = "description", order = 801, name = "No attempts logged yet."}
	end
	for i = 1, table.getn(attempts) do
		opt.args["zzatt" .. i] = {type = "description", order = 800 + i, name = attempts[i]}
	end
	return opt
end

----------------------------------------------------------------
--      Navigation
----------------------------------------------------------------

local function RootNode()
	return MakeNode(BigWigs.cmdtable, "", nil)
end

-- Plugin pages: the Plugins section is shown as a few merged pages instead of one page per plugin.
-- Each member is the global name of a plugin module (Plugins\*.lua) and the header shown above its
-- options. The page shows that plugin's own option table, so options added to a plugin appear by
-- themselves. A plugin in the Plugins section that is in no list here goes to the "Other" page.
-- top: options of this window itself, shown under their own header above the plugins of the page.
local PLUGIN_PAGES = {
	{id = "barscolors", label = "Bars & colors", desc = "The skin, the global scale, the timer bars and the colors of bars and messages.", top = {
		type = "group",
		name = "Skin & scale",
		args = {
			oldskool = {
				type = "toggle", order = 1,
				name = "Oldskool skin",
				desc = "Shows the timer bars, the anchors, the warning sign and the proximity panel in the look of the original Big Wigs. Your own look settings are kept and come back when you switch this off.",
				get = function() return C.Oldskool() end,
				set = function(v) C.SetOldskool(v) end,
			},
			globalscale = {
				type = "range", order = 2,
				name = "Global scale",
				desc = "Scales every Big Wigs frame at once: bars, emphasized bars, messages, warning sign and the proximity panel. Each anchor's own scale is multiplied by this.",
				min = C.SCALE_MIN, max = C.SCALE_MAX, step = C.SCALE_STEP, isPercent = true,
				get = function() return C.GlobalScale() end,
				set = function(v) C.SetGlobalScale(v) end,
			},
		},
	}, members = {
		{"BigWigsBars", "Bars"},
		{"BigWigsCustomBar", "Custom bars"},
		{"BigWigsColors", "Colors"},
	}},
	{id = "alerts", label = "Alerts", desc = "Messages, raid warnings, sounds, the warning sign and the chat filter.", members = {
		{"BigWigsMessages", "Messages"},
		{"BigWigsRaidWarn", "Raid warning"},
		{"BigWigsSound", "Sounds"},
		{"BigWigsWarningSign", "Warning sign"},
		{"BigWigsBossBlock", "Chat filter"},
	}},
	{id = "raidmarks", label = "Raid marks", desc = "Raid icons on players, the raid target bar and the automarker for boss adds and trash.", members = {
		{"BigWigsRaidIcon", "Raid icons"},
		{"BigWigsRaidTargets", "Raid target bar"},
		{"BigWigsAddMarks", "Automarker"},
	}},
	{id = "panels", label = "Panels", desc = "The proximity panel with its Frost Blast list, and the res panel.", members = {
		{"BigWigsProximity", "Proximity"},
		{"BigWigsRes", "Res panel"},
	}},
	{id = "raidtimers", label = "Raid timers", desc = "Bars and messages for the pull, cooldowns, crowd control, Bombard Slime and world buffs.", members = {
		{"BigWigsPulltimer", "Pull timer"},
		{"BigWigsCommonAuras", "Common auras"},
		{"BigWigsCcMonitor", "Crowd control monitor"},
		{"BigWigsTranq", "Tranquilizing Shot"},
		{"BigWigsIgnite", "Ignite"},
		{"BigWigsSewageSlime", "Bombard Slime (Grobbulus)"},
		{"BigWigsWorldBuffs", "World buffs"},
	}},
	{id = "groupchecks", label = "Group checks", desc = "Version check, sync test and the heal sender.", members = {
		{"BigWigsVersionQuery", "Version check"},
		{"BigWigsTest", "Sync test"},
		{"BigWigsHealSender", "Heal sender"},
	}},
	{id = "threat", label = "Threat", desc = "The threat meter, its warnings, the master target and the KTM threat reset.", members = {
		{"BigWigsThreat", "Threat meter"},
		{"BigWigsKtm", "KTM threat reset"},
	}},
	{id = "combatlog", label = "Combat log & records", desc = "Combat log range and boss kill records.", members = {
		{"BigWigsRange", "Combat log range"},
		{"BigWigsBossRecords", "Boss records"},
	}},
	{id = "pvp", label = "Battlegrounds", desc = "Timer bars for the battle start, Warsong Gulch, Arathi Basin and Alterac Valley.", members = {
		{"BigWigsBattlegrounds", "Battlegrounds"},
	}},
}
local OTHER_PAGE = {id = "other", label = "Other", desc = "Plugins that have no page of their own yet."}

-- The Plugins and Extras section nodes of the root table (Core.lua: cmdtable.args[L["plugin"]] and
-- cmdtable.args[L["extra"]]). Both are shown together as the merged plugin pages.
local function PluginSections()
	local BL = AceLibrary("AceLocale-2.2"):new("BigWigs")
	local list = {}
	local root = RootNode()
	local keys = {BL["plugin"], BL["extra"]}
	for i = 1, 2 do
		local opt = BigWigs.cmdtable.args[keys[i]]
		if type(opt) == "table" then table.insert(list, MakeNode(opt, keys[i], root)) end
	end
	return list
end

-- Plugin nodes of one page, in member order, each with its header label in node.pageLabel.
local function PageMembers(page, secs)
	local G = getfenv(0) -- same global lookup as Libs\AceConsole-2.0\AceConsole-2.0.lua:112
	local kids = {}
	for s = 1, table.getn(secs) do
		local k = Children(secs[s])
		for i = 1, table.getn(k) do table.insert(kids, k[i]) end
	end
	local list = {}
	if page.id == "other" then
		local known = {}
		-- has its own page: Timer deviations (TimerOptions)
		if BigWigsTimerCheck and BigWigsTimerCheck.consoleOptions then known[BigWigsTimerCheck.consoleOptions] = true end
		for i = 1, table.getn(PLUGIN_PAGES) do
			local m = PLUGIN_PAGES[i].members
			for j = 1, table.getn(m) do
				local mod = G[m[j][1]]
				if type(mod) == "table" and mod.consoleOptions then known[mod.consoleOptions] = true end
			end
		end
		for i = 1, table.getn(kids) do
			if kids[i].opt.type == "group" and not known[kids[i].opt] then
				kids[i].pageLabel = NodeName(kids[i])
				table.insert(list, kids[i])
			end
		end
		return list
	end
	for j = 1, table.getn(page.members) do
		local mod = G[page.members[j][1]]
		if type(mod) == "table" and mod.consoleOptions then
			for i = 1, table.getn(kids) do
				if kids[i].opt == mod.consoleOptions then
					kids[i].pageLabel = page.members[j][2]
					table.insert(list, kids[i])
				end
			end
		end
	end
	return list
end

local function FindPluginPage(id)
	if id == "other" then return OTHER_PAGE end
	for i = 1, table.getn(PLUGIN_PAGES) do
		if PLUGIN_PAGES[i].id == id then return PLUGIN_PAGES[i] end
	end
	return nil
end

-- A merged page node. Its rows are built by PageRows from the plugin nodes, which keep their real
-- parent chain, so handler, pass get/set and disabled work as on the plugin's own page.
local function PluginPageNode(id)
	local page = FindPluginPage(id)
	if not page then return nil end
	local node = MakeNode({type = "group", name = page.label, desc = page.desc, args = {}}, "pluginpage-" .. id, nil)
	node.pluginPage = id
	return node
end

-- Drops header rows without a title and header rows with nothing under them.
local function CleanHeaders(list)
	local out = {}
	local n = table.getn(list)
	for i = 1, n do
		local opt = list[i].opt
		local keep = true
		if opt.type == "header" then
			if not opt.name or string.find(opt.name, "^%s*$") then keep = false end
		end
		if keep then
			local last = out[table.getn(out)]
			if opt.type == "header" and last and last.opt.type == "header" then table.remove(out) end
			table.insert(out, list[i])
		end
	end
	local last = out[table.getn(out)]
	if last and last.opt.type == "header" then table.remove(out) end
	return out
end

-- Root options that the General page leaves out, by their key. "standby" (AceAddon-2.0) is the "Big Wigs enabled"
-- switch, "hide" (FuBarPlugin-2.0) is the "Minimap icon" switch. "debug" and "about" stay in chat: /bw debug, /bw about.
local ROOT_SKIP = {standby = true, hide = true, debug = true, about = true}

-- Rows of a page. The General page also gets the options that sit directly in the root table
-- (the minimap icon and tooltip options FuBarPlugin-2.0 adds, Options.lua:97-104), above its first header, so they
-- stand under the "Minimap icon" switch.
-- A sub group with guiInline is shown on the page itself, under a header with its name.
local function PageRows(node)
	if node.pluginPage then
		local list = {}
		local page = FindPluginPage(node.pluginPage)
		if page.top then
			local top = MakeNode(page.top, "top", node)
			table.insert(list, MakeNode({type = "header", name = NodeName(top)}, "header-top", node))
			local kids = Children(top)
			for i = 1, table.getn(kids) do table.insert(list, kids[i]) end
		end
		local members = PageMembers(page, PluginSections())
		local G = getfenv(0)
		local skip = {}
		-- Local test does what config mode does; only Sync test stays (Plugins\Test.lua).
		if type(G.BigWigsTest) == "table" and G.BigWigsTest.consoleOptions then
			local localTest = G.BigWigsTest.consoleOptions.args[AceLibrary("AceLocale-2.2"):new("BigWigsTest")["local"]]
			if localTest then skip[localTest] = true end
		end
		for i = 1, table.getn(members) do
			local m = members[i]
			table.insert(list, MakeNode({type = "header", name = m.pageLabel}, "header-" .. tostring(m.key), m))
			local kids = Children(m)
			for j = 1, table.getn(kids) do
				if not skip[kids[j].opt] then
					kids[j].fromPage = node.pluginPage
					table.insert(list, kids[j])
				end
			end
		end
		return CleanHeaders(list)
	end
	local list = {}
	local own = Children(node)
	for i = 1, table.getn(own) do
		if own[i].opt.type == "group" and own[i].opt.guiInline then
			table.insert(list, MakeNode({type = "header", name = NodeName(own[i])}, "header-" .. tostring(own[i].key), node))
			local kids = Children(own[i])
			for j = 1, table.getn(kids) do table.insert(list, kids[j]) end
		else
			table.insert(list, own[i])
		end
	end
	if node.isSpecial == "general" then
		local extra = Children(RootNode())
		local at = 1
		while list[at] and list[at].opt.type ~= "header" do at = at + 1 end
		for i = 1, table.getn(extra) do
			local skip = ROOT_SKIP[extra[i].key]
			if extra[i].key == "hide" and IsAddOnLoaded("FuBar") then skip = false end -- there is no "Minimap icon" switch then
			if extra[i].opt.type ~= "group" and not skip then
				table.insert(list, at, extra[i])
				at = at + 1
			end
		end
	end
	return CleanHeaders(list)
end

-- Shown names and tooltips of the AceDB-2.0 profile options, whose own names are "Choose" and "Other".
local PROFILE_TEXT = {
	choose = {"Profile in use", "The settings profile this character uses."},
	other = {"New profile", "Type a name and press Enter. The new profile starts with the default settings."},
}

-- Rows at the top of the Profiles page: the AceDB-2.0 profile options of the root table.
local function ProfileRows()
	local list = {}
	local root = Children(RootNode())
	for i = 1, table.getn(root) do
		if root[i].key == "profile" then
			table.insert(list, MakeNode({type = "header", name = "Settings profile"}, "profileheader", nil))
			local kids = Children(root[i])
			for j = 1, table.getn(kids) do
				local text = PROFILE_TEXT[kids[j].key]
				if text then kids[j].opt.guiName, kids[j].opt.desc = text[1], text[2] end
				table.insert(list, kids[j])
			end
			table.insert(list, MakeNode({type = "header", name = "Export and import"}, "exportheader", nil))
		end
	end
	return list
end

local function BuildNav()
	navEntries = {}
	table.insert(navEntries, {kind = "page", id = "general", label = "General"})
	table.insert(navEntries, {kind = "page", id = "profiles", label = "Profiles"})
	table.insert(navEntries, {kind = "page", id = "timers", label = "Timer deviations"})
	local root = RootNode()
	local sections = Children(root)
	local secs = PluginSections()
	local pluginOpt = {}
	for i = 1, table.getn(secs) do pluginOpt[secs[i].opt] = true end
	-- Plugins and Extras together: one section of merged pages, above the bosses
	if table.getn(secs) > 0 then
		local head = {kind = "section", id = "pluginsection", label = "Plugins"}
		table.insert(navEntries, head)
		for j = 1, table.getn(PLUGIN_PAGES) do
			if table.getn(PageMembers(PLUGIN_PAGES[j], secs)) > 0 then
				if not head.page then head.page = PLUGIN_PAGES[j].id end
				table.insert(navEntries, {kind = "pluginpage", id = "pluginpage-" .. PLUGIN_PAGES[j].id, page = PLUGIN_PAGES[j].id, label = PLUGIN_PAGES[j].label, depth = 1})
			end
		end
		if table.getn(PageMembers(OTHER_PAGE, secs)) > 0 then
			table.insert(navEntries, {kind = "pluginpage", id = "pluginpage-other", page = "other", label = OTHER_PAGE.label, depth = 1})
		end
	end
	for i = 1, table.getn(sections) do
		local sec = sections[i]
		-- the "profile" options are on the Profiles page
		if sec.opt.type == "group" and not pluginOpt[sec.opt] and sec.key ~= "profile" then
			table.insert(navEntries, {kind = "section", id = sec.path, label = NodeName(sec), node = sec})
			local kids = Children(sec)
			for j = 1, table.getn(kids) do
				local kid = kids[j]
				if kid.opt.type == "group" then
					local canExpand = HasGroupChildren(kid)
					table.insert(navEntries, {kind = "node", id = kid.path, label = NodeName(kid), node = kid, depth = 1, canExpand = canExpand})
					if canExpand and expanded[kid.path] then
						local sub = Children(kid)
						for n = 1, table.getn(sub) do
							if sub[n].opt.type == "group" then
								table.insert(navEntries, {kind = "node", id = sub[n].path, label = NodeName(sub[n]), node = sub[n], depth = 2})
							end
						end
					end
				end
			end
		end
	end
end

----------------------------------------------------------------
--      Content rows
----------------------------------------------------------------

local function VisibleRows()
	return math.floor((HEIGHT - HEADER_H - BOTTOM_PAD - 70) / ROW_H)
end

local function VisibleNav()
	return math.floor((HEIGHT - HEADER_H - 1 - 16) / NAV_ROW_H)
end

local function ClosePopup()
	if popup then popup:Hide() end
end

local OpenColorPicker, OpenChoices

local function RowClick(row)
	local node = row.node
	if not node or row.disabled then return end
	local t = node.opt.type
	if t == "toggle" then
		NodeSet(node, not NodeGet(node))
		C:Refresh()
	elseif t == "group" then
		if not node.fromPage and current then node.fromPage = current.fromPage end
		C:ShowNode(node)
	end
end

-- The raid icons in a row, first to last (a "text" option with icons = the function that reads its value). A click
-- turns an icon off (faded) or on. Dragging one moves it: it changes places as soon as the mouse is over another.
local ICON_CELL = CONTROL_W / 8
local function CreateIconStrip(row)
	local strip = CreateFrame("Frame", nil, row)
	strip:SetWidth(CONTROL_W) strip:SetHeight(24)
	strip:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	strip.cells = {}

	strip.Paint = function()
		strip.list = row.node.opt.icons(NodeGet(row.node))
		for k = 1, 8 do
			local c = strip.cells[k]
			local icon = strip.list[k][1]
			local col = math.floor((icon - 1) / 4)
			local x = icon - 1 - col * 4
			c.icon:SetTexCoord(x / 4, (x + 1) / 4, col / 4, (col + 1) / 4)
			c.icon:SetAlpha(strip.list[k][2] and 1 or 0.2)
			if strip.from == k then c.hl:Show() elseif strip.from then c.hl:Hide() end
		end
	end

	local function Save()
		local text = ""
		for k = 1, 8 do
			text = text .. (strip.list[k][2] and "" or "-") .. strip.list[k][1]
		end
		NodeSet(row.node, text)
		strip.Paint()
	end

	local function Drag()
		local x = GetCursorPosition() / strip:GetEffectiveScale() - strip:GetLeft()
		local to = math.floor(x / ICON_CELL) + 1
		if to < 1 then to = 1 elseif to > 8 then to = 8 end
		if to == strip.from then return end
		local item = table.remove(strip.list, strip.from)
		table.insert(strip.list, to, item)
		strip.from = to
		strip.moved = true
		Save()
	end

	local function Stop()
		if not strip.from then return end
		strip.from = nil
		strip:SetScript("OnUpdate", nil)
		for k = 1, 8 do strip.cells[k].hl:Hide() end
	end
	strip:SetScript("OnHide", Stop)

	for n = 1, 8 do
		local k = n
		local c = CreateFrame("Button", nil, strip)
		strip.cells[k] = c
		c:SetWidth(ICON_CELL) c:SetHeight(24)
		c:SetPoint("LEFT", strip, "LEFT", (k - 1) * ICON_CELL, 0)
		c.hl = Tex(c, "BACKGROUND", COLOR.accent, 0.25)
		c.hl:SetAllPoints(c)
		c.hl:Hide()
		c.icon = c:CreateTexture(nil, "ARTWORK")
		c.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
		c.icon:SetWidth(18) c.icon:SetHeight(18)
		c.icon:SetPoint("CENTER", c, "CENTER", 0, 0)
		c:SetScript("OnMouseDown", function(a1, a2)
			if (a2 or arg1) ~= "LeftButton" or row.disabled then return end
			strip.from = k
			strip.moved = nil
			strip:SetScript("OnUpdate", Drag)
		end)
		c:SetScript("OnMouseUp", Stop)
		c:SetScript("OnClick", function()
			if strip.moved or row.disabled then return end
			strip.list[k][2] = not strip.list[k][2]
			Save()
		end)
		c:SetScript("OnEnter", function()
			if not strip.from then c.hl:Show() end
			ShowTip(row, row.tipTitle, row.tipText)
		end)
		c:SetScript("OnLeave", function()
			if not strip.from then c.hl:Hide() end
			HideTip()
		end)
	end
	return strip
end

local function CreateRow(parent, i)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_H)
	row:EnableMouseWheel(true)
	row.hl = Tex(row, "BACKGROUND", COLOR.hover)
	row.hl:SetAllPoints(row)
	row.hl:Hide()

	row.label = Text(row, GameFontHighlight)
	row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
	row.label:SetHeight(ROW_H)

	row.line = Tex(row, "ARTWORK", COLOR.line, 0.12)
	row.line:SetHeight(1)

	-- switch
	local sw = CreateFrame("Button", nil, row)
	sw:SetWidth(38) sw:SetHeight(18)
	sw:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	sw.track = Tex(sw, "BACKGROUND", COLOR.off)
	sw.track:SetAllPoints(sw)
	sw.knob = Tex(sw, "ARTWORK", {1, 1, 1})
	sw.knob:SetWidth(14) sw.knob:SetHeight(14)
	sw:SetScript("OnClick", function() RowClick(row) end)
	row.switch = sw

	-- execute button
	row.button = FlatButton(row, 80, 22, "", "accent")
	row.button:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		NodeExec(row.node)
		C:Refresh()
	end)

	-- slider
	local sl = CreateFrame("Slider", nil, row)
	sl:SetOrientation("HORIZONTAL")
	sl:SetHeight(16)
	sl:SetPoint("RIGHT", row, "RIGHT", -54, 0)
	sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	sl:EnableMouse(true)
	sl.track = Tex(sl, "BACKGROUND", COLOR.off)
	sl.track:SetHeight(4)
	sl.track:SetPoint("LEFT", sl, "LEFT", 0, 0)
	sl.track:SetPoint("RIGHT", sl, "RIGHT", 0, 0)
	sl.fill = Tex(sl, "BORDER", COLOR.accent)
	sl.fill:SetHeight(4)
	sl.fill:SetPoint("LEFT", sl, "LEFT", 0, 0)
	sl.value = Text(row, GameFontHighlightSmall)
	sl.value:SetPoint("LEFT", sl, "RIGHT", 8, 0)
	sl.value:SetWidth(42)
	sl:SetScript("OnValueChanged", function()
		if row.updating or not row.node then return end
		local opt = row.node.opt
		local min, max = opt.min or 0, opt.max or 1
		local step = opt.step or 0
		local v = sl:GetValue()
		if step > 0 then
			v = math.floor((v - min) / step + 0.5) * step + min
		end
		if v > max then v = max elseif v < min then v = min end
		if row.disabled then return end
		if opt.snap then v = opt.snap(v) end -- only values that can be set now
		if v ~= row.lastValue then
			row.lastValue = v
			NodeSet(row.node, v)
		end
		sl.value:SetText(FormatRange(opt, v))
		C:UpdateSliderFill(row, v)
	end)
	sl:SetScript("OnEnter", function() ShowTip(row, row.tipTitle, row.tipText) end)
	sl:SetScript("OnLeave", HideTip)
	-- a snapped value: the thumb moves onto it when the mouse is released
	sl:SetScript("OnMouseUp", function()
		if row.node and row.node.opt.snap then C:Refresh() end
	end)
	row.slider = sl

	-- color swatch
	local cs = CreateFrame("Button", nil, row)
	cs:SetWidth(38) cs:SetHeight(18)
	cs:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	cs.border = Tex(cs, "BACKGROUND", {1, 1, 1}, 0.35)
	cs.border:SetAllPoints(cs)
	cs.fill = Tex(cs, "ARTWORK", {1, 1, 1})
	cs.fill:SetPoint("TOPLEFT", cs, "TOPLEFT", 2, -2)
	cs.fill:SetPoint("BOTTOMRIGHT", cs, "BOTTOMRIGHT", -2, 2)
	cs:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		OpenColorPicker(row.node)
	end)
	row.swatch = cs

	-- choice list button
	local dd = FlatButton(row, CONTROL_W, 22, "")
	dd:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	dd.text:SetJustifyH("LEFT")
	dd.arrow = Text(dd, GameFontHighlightSmall)
	dd.arrow:SetPoint("RIGHT", dd, "RIGHT", -8, 0)
	dd.arrow:SetText("v")
	SetColor(dd.arrow, COLOR.accent)
	dd.text:SetPoint("RIGHT", dd, "RIGHT", -22, 0)
	dd:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		OpenChoices(row.node, dd)
	end)
	row.choice = dd

	-- input box
	local eb = CreateFrame("EditBox", "BigWigsK5ConfigEdit" .. i, row, "BigWigsK5EditBoxTemplate")
	eb:SetWidth(CONTROL_W) eb:SetHeight(22)
	eb:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	eb.bg = Tex(eb, "BACKGROUND", COLOR.control)
	eb.bg:SetAllPoints(eb)
	Border(eb, COLOR.line, 0.15)
	eb:SetScript("OnEnterPressed", function()
		eb:ClearFocus()
		if row.disabled or not row.node then return end
		NodeSet(row.node, eb:GetText())
		C:Refresh()
	end)
	eb:SetScript("OnEscapePressed", function()
		eb:ClearFocus()
		C:Refresh()
	end)
	row.edit = eb
	row.icons = CreateIconStrip(row)

	-- arrow for sub groups
	row.arrow = Text(row, GameFontNormal)
	row.arrow:SetPoint("RIGHT", row, "RIGHT", -14, 0)
	row.arrow:SetText(">")
	SetColor(row.arrow, COLOR.accent)

	row:SetScript("OnClick", function() RowClick(row) end)
	row:SetScript("OnEnter", function()
		if row.node and row.node.opt.type ~= "header" and row.node.opt.type ~= "description" then row.hl:Show() end
		ShowTip(row, row.tipTitle, row.tipText)
	end)
	row:SetScript("OnLeave", function() row.hl:Hide() HideTip() end)
	row:SetScript("OnMouseWheel", function(a1, a2) C:ScrollRows(a2 or arg1) end)
	return row
end

function C:UpdateSliderFill(row, v)
	local opt = row.node.opt
	local min, max = opt.min or 0, opt.max or 1
	local p = 0
	if max > min then p = (v - min) / (max - min) end
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	local w = row.slider:GetWidth() * p
	if w < 1 then w = 1 end
	row.slider.fill:SetWidth(w)
end

local function HideControls(row)
	row.switch:Hide() row.button:Hide() row.slider:Hide() row.slider.value:Hide()
	row.swatch:Hide() row.choice:Hide() row.edit:Hide() row.arrow:Hide() row.line:Hide() row.icons:Hide()
	row.label:SetFontObject(GameFontHighlight)
	SetColor(row.label, COLOR.text)
	row:SetAlpha(1)
end

-- The width of the control on the right side of a row. The label gets the rest.
local function ControlWidth(row, opt)
	local t = opt.type
	if t == "header" or t == "description" then return -10 end
	if t == "toggle" or t == "color" then return 38 end
	if t == "group" then return 10 end
	if t == "execute" then return opt.button and 80 or 0 end
	if opt.icons or row.wide then return CONTROL_W end
	return COL_CONTROL_W
end

local function RenderRow(row, node, wide)
	row.node = node
	HideControls(row)
	if not node then row:Hide() return end
	row:Show()
	row.wide = wide
	row:SetWidth(wide and LIST_W or COL_W)
	local w = ControlWidth(row, node.opt)
	row.label:SetPoint("RIGHT", row, "RIGHT", -(w + 20), 0)
	if node.opt.type == "range" then
		row.slider:SetWidth(w - 42)
	elseif node.opt.type == "text" then
		row.choice:SetWidth(w)
		row.edit:SetWidth(w)
	end
	local opt = node.opt
	local t = opt.type
	local name = NodeName(node)
	row.disabled = IsDisabled(node)
	row.tipTitle = name
	row.tipText = opt.desc
	if opt.usage then row.tipText = (opt.desc or "") .. "\n" .. opt.usage end
	row.label:SetText(name)

	if t == "header" then
		row.tipTitle, row.tipText = nil, nil
		row.label:SetFontObject(GameFontNormalSmall)
		SetColor(row.label, COLOR.accent)
		row.line:ClearAllPoints()
		if name ~= "" and opt.name then
			row.label:SetText(string.upper(name))
			row.line:SetPoint("LEFT", row, "LEFT", 10, -10)
			row.line:SetPoint("RIGHT", row, "RIGHT", -10, -10)
		else
			row.label:SetText("")
			row.line:SetPoint("LEFT", row, "LEFT", 10, 0)
			row.line:SetPoint("RIGHT", row, "RIGHT", -10, 0)
		end
		row.line:Show()
		return
	elseif t == "description" then
		row.tipTitle, row.tipText = nil, nil
		row.label:SetFontObject(GameFontHighlightSmall)
		SetColor(row.label, COLOR.muted, 1)
		if opt.color then row.label:SetTextColor(opt.color[1], opt.color[2], opt.color[3]) end
		return
	end

	if row.disabled then row:SetAlpha(0.4) end

	if t == "toggle" then
		local on = NodeGet(node) and true or false
		row.switch:Show()
		row.switch.knob:ClearAllPoints()
		if on then
			Solid(row.switch.track, COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 1)
			row.switch.knob:SetPoint("RIGHT", row.switch, "RIGHT", -2, 0)
		else
			Solid(row.switch.track, COLOR.off[1], COLOR.off[2], COLOR.off[3], 1)
			row.switch.knob:SetPoint("LEFT", row.switch, "LEFT", 2, 0)
		end
	elseif t == "execute" then
		row.button:ClearAllPoints()
		if opt.button then -- a name with a small button on the right, for example a list entry with "Remove"
			row.button:SetWidth(80)
			row.button:SetPoint("RIGHT", row, "RIGHT", -12, 0)
		else
			row.label:SetText("")
			row.button:SetWidth(COL_W - 22)
			row.button:SetPoint("LEFT", row, "LEFT", 10, 0)
		end
		row.button.text:SetText(opt.button or name)
		row.button.tipTitle, row.button.tipText = name, opt.desc
		if opt.danger then -- resets, deletes or switches off
			Solid(row.button.bg, COLOR.danger[1], COLOR.danger[2], COLOR.danger[3], 1)
		else
			Solid(row.button.bg, COLOR.accent[1] * 0.55, COLOR.accent[2] * 0.55, COLOR.accent[3] * 0.55, 1)
		end
		row.button:Show()
	elseif t == "range" then
		local v = NodeGet(node)
		v = tonumber(v) -- GetCVar returns text (Plugins\Range.lua)
		local min, max = opt.min or 0, opt.max or 1
		if not v then v = min end
		row.updating = true
		row.slider:SetMinMaxValues(min, max)
		row.slider:SetValueStep(opt.step and opt.step > 0 and opt.step or (max - min) / 100)
		row.slider:SetValue(v)
		row.updating = false
		row.lastValue = v
		row.slider.value:SetText(FormatRange(opt, v))
		C:UpdateSliderFill(row, v)
		row.slider:Show()
		row.slider.value:Show()
	elseif t == "color" then
		local r, g, b = NodeGet(node)
		Solid(row.swatch.fill, r or 1, g or 1, b or 1, 1)
		row.swatch:Show()
	elseif t == "text" then
		if opt.icons then
			row.icons.Paint()
			row.icons:Show()
		elseif type(opt.validate) == "table" then
			row.choice.text:SetText(ChoiceLabel(opt.validate, NodeGet(node)))
			row.choice:Show()
		else
			local v = NodeGet(node)
			row.edit:SetText(v ~= nil and tostring(v) or "")
			row.edit:Show()
		end
	elseif t == "group" then
		SetColor(row.label, COLOR.text)
		row.arrow:Show()
		if opt.desc then row.tipText = opt.desc end
	end
end

----------------------------------------------------------------
--      Color picker and choice list
----------------------------------------------------------------

-- ColorPickerFrame fields are the same on both clients: func, opacityFunc, cancelFunc, previousValues,
-- hasOpacity, opacity (1.12.1 FrameXML\ColorPickerFrame.xml:71-181, 1.14.2 framexml\colorpickerframe.xml:63-167).
OpenColorPicker = function(node)
	local r, g, b, a = NodeGet(node)
	local hasAlpha = node.opt.hasAlpha and true or false
	local function apply()
		local nr, ng, nb = ColorPickerFrame:GetColorRGB()
		if hasAlpha then
			NodeSetColor(node, nr, ng, nb, 1 - OpacitySliderFrame:GetValue())
		else
			NodeSetColor(node, nr, ng, nb, nil)
		end
		C:Refresh()
	end
	ColorPickerFrame.func = apply
	ColorPickerFrame.opacityFunc = hasAlpha and apply or nil
	ColorPickerFrame.hasOpacity = hasAlpha
	ColorPickerFrame.opacity = 1 - (a or 1)
	ColorPickerFrame.previousValues = {r or 1, g or 1, b or 1, a or 1}
	ColorPickerFrame.cancelFunc = function(prev)
		if type(prev) ~= "table" then prev = ColorPickerFrame.previousValues end
		if hasAlpha then
			NodeSetColor(node, prev[1], prev[2], prev[3], prev[4])
		else
			NodeSetColor(node, prev[1], prev[2], prev[3], nil)
		end
		C:Refresh()
	end
	ColorPickerFrame:SetColorRGB(r or 1, g or 1, b or 1)
	-- On 1.12.1 ColorPickerFrame has no frameStrata, so it would open under this window.
	ColorPickerFrame:SetFrameStrata("DIALOG")
	ShowUIPanel(ColorPickerFrame)
end

local POPUP_ROWS = 12
local POPUP_ROW_H = 20

local function RenderPopup()
	local list = popup.list
	local n = table.getn(list)
	if popup.offset > n - POPUP_ROWS then popup.offset = n - POPUP_ROWS end
	if popup.offset < 0 then popup.offset = 0 end
	for i = 1, POPUP_ROWS do
		local b = popup.buttons[i]
		local item = list[i + popup.offset]
		if item then
			b.item = item
			b.text:SetText(item[2])
			if item[1] == popup.value then SetColor(b.text, COLOR.accent) else SetColor(b.text, COLOR.text) end
			b:Show()
		else
			b.item = nil
			b:Hide()
		end
	end
	local shown = n
	if shown > POPUP_ROWS then shown = POPUP_ROWS end
	popup:SetHeight(shown * POPUP_ROW_H + 8)
end

local function CreatePopup()
	popup = CreateFrame("Frame", "BigWigsK5ConfigPopup", UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:EnableMouse(true)
	popup:EnableMouseWheel(true)
	popup.bg = Tex(popup, "BACKGROUND", {0.08, 0.085, 0.11}, 0.98)
	popup.bg:SetAllPoints(popup)
	Border(popup, COLOR.accent, 0.6)
	popup.buttons = {}
	for i = 1, POPUP_ROWS do
		local b = CreateFrame("Button", nil, popup)
		b:SetHeight(POPUP_ROW_H)
		b:SetPoint("TOPLEFT", popup, "TOPLEFT", 4, -4 - (i - 1) * POPUP_ROW_H)
		b:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -4, -4 - (i - 1) * POPUP_ROW_H)
		b.hl = Tex(b, "BACKGROUND", COLOR.accent, 0.25)
		b.hl:SetAllPoints(b)
		b.hl:Hide()
		b.text = Text(b, GameFontHighlightSmall)
		b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
		b.text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
		b:EnableMouseWheel(true)
		b:SetScript("OnEnter", function() b.hl:Show() end)
		b:SetScript("OnLeave", function() b.hl:Hide() end)
		b:SetScript("OnMouseWheel", function(a1, a2)
			local d = a2 or arg1
			popup.offset = popup.offset - (d or 0)
			RenderPopup()
		end)
		b:SetScript("OnClick", function()
			if b.item and popup.node then
				NodeSet(popup.node, b.item[1])
			end
			ClosePopup()
			C:Refresh()
		end)
		popup.buttons[i] = b
	end
	popup:SetScript("OnMouseWheel", function(a1, a2)
		local d = a2 or arg1
		popup.offset = popup.offset - (d or 0)
		RenderPopup()
	end)
	popup:Hide()
	table.insert(UISpecialFrames, "BigWigsK5ConfigPopup")
end

OpenChoices = function(node, anchor)
	if not popup then CreatePopup() end
	if popup:IsShown() and popup.anchor == anchor then
		ClosePopup()
		return
	end
	popup.node = node
	popup.anchor = anchor
	popup.list = Choices(node.opt.validate)
	popup.value = NodeGet(node)
	popup.offset = 0
	for i = 1, table.getn(popup.list) do
		if popup.list[i][1] == popup.value and i > POPUP_ROWS then popup.offset = i - POPUP_ROWS end
	end
	popup:ClearAllPoints()
	popup:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	popup:SetWidth(CONTROL_W)
	RenderPopup()
	popup:Show()
end

----------------------------------------------------------------
--      Navigation rows
----------------------------------------------------------------

local function CreateNavRow(parent, i)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(NAV_ROW_H)
	b:EnableMouseWheel(true)
	b.sel = Tex(b, "BACKGROUND", COLOR.accent, 0.16)
	b.sel:SetAllPoints(b)
	b.bar = Tex(b, "ARTWORK", COLOR.accent)
	b.bar:SetWidth(3)
	b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.hl = Tex(b, "BACKGROUND", COLOR.hover)
	b.hl:SetAllPoints(b)
	b.hl:Hide()
	b.text = Text(b, GameFontHighlightSmall)
	b.text:SetPoint("RIGHT", b, "RIGHT", -18, 0)
	b.mark = Text(b, GameFontHighlightSmall)
	b.mark:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	b:SetScript("OnEnter", function() b.hl:Show() end)
	b:SetScript("OnLeave", function() b.hl:Hide() end)
	b:SetScript("OnMouseWheel", function(a1, a2) C:ScrollNav(a2 or arg1) end)
	b:SetScript("OnClick", function()
		local e = b.entry
		if not e then return end
		if e.kind == "page" then
			C:ShowPage(e.id)
		elseif e.kind == "pluginpage" or e.page then
			C:ShowPluginPage(e.page)
		elseif e.node then
			if e.canExpand then
				if expanded[e.id] and selected == e.id then expanded[e.id] = nil else expanded[e.id] = true end
			end
			selected = e.id
			C:ShowNode(e.node, true)
		end
	end)
	return b
end

local function RenderNav()
	local visible = table.getn(navSlots)
	local n = table.getn(navEntries)
	if navOffset > n - visible then navOffset = n - visible end
	if navOffset < 0 then navOffset = 0 end
	for i = 1, visible do
		local b = navSlots[i]
		local e = navEntries[i + navOffset]
		b.entry = e
		if not e then
			b:Hide()
		else
			b:Show()
			b.text:ClearAllPoints()
			b.text:SetPoint("RIGHT", b, "RIGHT", -18, 0)
			b.mark:SetText("")
			if e.kind == "section" then
				b.text:SetFontObject(GameFontNormalSmall)
				b.text:SetPoint("LEFT", b, "LEFT", 12, -4)
				b.text:SetText(string.upper(e.label))
				SetColor(b.text, COLOR.muted)
			else
				b.text:SetFontObject(GameFontHighlight)
				local indent = 14 + (e.depth or 0) * 12
				b.text:SetPoint("LEFT", b, "LEFT", indent, 0)
				b.text:SetText(e.label)
				SetColor(b.text, COLOR.text)
				if e.canExpand then
					b.mark:SetText(expanded[e.id] and "-" or "+")
					SetColor(b.mark, COLOR.accent)
				end
			end
			if e.id == selected then
				b.sel:Show() b.bar:Show()
				if e.kind ~= "section" then SetColor(b.text, {1, 1, 1}) end
			else
				b.sel:Hide() b.bar:Hide()
			end
		end
	end
	-- scroll indicator
	local track = frame.navTrack
	if n > visible then
		local h = track:GetHeight()
		local th = h * visible / n
		if th < 16 then th = 16 end
		local y = (h - th) * navOffset / (n - visible)
		frame.navThumb:SetHeight(th)
		frame.navThumb:ClearAllPoints()
		frame.navThumb:SetPoint("TOP", track, "TOP", 0, -y)
		frame.navThumb:Show()
	else
		frame.navThumb:Hide()
	end
end

-- Puts the rows on lines: lines[i] = {left row, right row, wide}. The page reads down the left column and then down
-- the right one. A new column starts at a section title where that makes the columns most even, and in the middle when
-- there is no title or the column would not fit. A section with guiWide or a long text line has the full width.
local function LayoutRows()
	local lines = {}
	local run = {}

	local function Flush()
		local n = table.getn(run)
		if n == 0 then return end
		local split, height
		for i = 2, n do
			if run[i].opt.type == "header" then
				local h = math.max(i - 1, n - i + 1)
				if not height or h < height then split, height = i - 1, h end
			end
		end
		if not height or height > VisibleRows() then
			split = math.ceil(n / 2)
			if split > 1 and run[split].opt.type == "header" then split = split - 1 end
		end
		local start = table.getn(lines)
		for i = 1, math.max(split, n - split) do
			lines[start + i] = {i <= split and run[i] or nil, run[split + i]}
		end
		run = {}
	end

	local n = table.getn(rows)
	local i = 1
	while i <= n do
		local last = i -- the section is rows i to last
		while last < n and rows[last + 1].opt.type ~= "header" do last = last + 1 end
		local wide = special == "profiles" or rows[i].opt.guiWide
		for j = i, last do
			if rows[j].opt.type == "description" and string.len(NodeName(rows[j])) > WIDE_TEXT then wide = true end
		end
		if wide then Flush() end
		for j = i, last do
			if wide then table.insert(lines, {rows[j], nil, true}) else table.insert(run, rows[j]) end
		end
		i = last + 1
	end
	Flush()
	return lines
end

local function RenderRows()
	local lines = LayoutRows()
	local visible = VisibleRows()
	local n = table.getn(lines)
	if rowOffset > n - visible then rowOffset = n - visible end
	if rowOffset < 0 then rowOffset = 0 end
	for i = 1, visible do
		local line = lines[i + rowOffset] or {}
		RenderRow(rowSlots[2 * i - 1], line[1], line[3])
		RenderRow(rowSlots[2 * i], line[2])
	end
	local track = frame.rowTrack
	if n > visible then
		local h = track:GetHeight()
		local th = h * visible / n
		if th < 16 then th = 16 end
		local y = (h - th) * rowOffset / (n - visible)
		frame.rowThumb:SetHeight(th)
		frame.rowThumb:ClearAllPoints()
		frame.rowThumb:SetPoint("TOP", track, "TOP", 0, -y)
		frame.rowThumb:Show()
	else
		frame.rowThumb:Hide()
	end
end

function C:ScrollRows(delta)
	if not delta then return end
	rowOffset = rowOffset - delta * 3
	ClosePopup()
	RenderRows()
end

function C:ScrollNav(delta)
	if not delta then return end
	navOffset = navOffset - delta * 3
	RenderNav()
end

----------------------------------------------------------------
--      Pages
----------------------------------------------------------------

local function Breadcrumb(node)
	local parts = {}
	local n = node
	while n and n.parent do
		table.insert(parts, 1, NodeName(n))
		n = n.parent
	end
	-- a sub-page opened from a merged plugin page names that page instead of "Plugins"
	local page = node.fromPage and FindPluginPage(node.fromPage)
	if page and parts[1] then parts[1] = page.label end
	return table.concat(parts, "  >  ")
end

local function SetPageTitle(title, sub)
	frame.pageTitle:SetText(title or "")
	frame.pageSub:SetText(sub or "")
end

local function ShowList(show)
	for i = 1, table.getn(rowSlots) do
		if not show then rowSlots[i]:Hide() end
	end
	if show then frame.rowTrack:Show() else frame.rowTrack:Hide() frame.rowThumb:Hide() end
	if frame.profilePanel then
		if show then frame.profilePanel:Hide() else frame.profilePanel:Show() end
	end
end

function C:ShowNode(node, fromNav, keepOffset)
	ClosePopup()
	special = nil
	if current ~= node and not keepOffset then rowOffset = 0 end
	current = node
	BuildNav()
	rows = PageRows(node)
	ShowList(true)
	local sub = node.opt.desc or ""
	if node.parent and node.parent.parent then sub = Breadcrumb(node) end
	SetPageTitle(NodeName(node), sub)
	if node.parent and node.parent.parent and node.path ~= selected then
		frame.back:Show()
	else
		frame.back:Hide()
	end
	RenderNav()
	RenderRows()
end

-- The nav offset that puts nav row i on screen, with "visible" rows on screen from row offset + 1 on. The offset
-- stays as it is when the row is on screen already.
function C.NavOffsetFor(i, offset, visible)
	if i <= offset then return i - 1 end
	if i > offset + visible then return i - visible end
	return offset
end

-- Shows a merged plugin page (PLUGIN_PAGES) and selects its nav row. The page can be opened from outside the nav
-- (right-click on the threat panel, the Back button), so the nav scrolls until that row is on screen.
function C:ShowPluginPage(id)
	local node = PluginPageNode(id)
	if not node then return end
	selected = "pluginpage-" .. id
	C:ShowNode(node, true)
	for i = 1, table.getn(navEntries) do
		if navEntries[i].id == selected then
			local offset = C.NavOffsetFor(i, navOffset, table.getn(navSlots))
			if offset ~= navOffset then
				navOffset = offset
				RenderNav()
			end
			break
		end
	end
end

function C:ShowPage(id)
	ClosePopup()
	selected = id
	rowOffset = 0
	if id == "profiles" then
		special = "profiles"
		current = nil
		BuildNav()
		ShowList(false)
		frame.back:Hide()
		SetPageTitle("Profiles", "Choose a settings profile, or share your settings as text.")
		rows = ProfileRows()
		RenderRows()
		frame.profilePanel:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -48 - table.getn(rows) * ROW_H)
		if BigWigsK5Profiles then BigWigsK5Profiles:Attach(frame.profilePanel) end
		RenderNav()
		return
	end
	local opt
	if id == "timers" then opt = TimerOptions() else opt = GeneralOptions() end
	local node = MakeNode(opt, id, nil)
	node.isSpecial = id
	C:ShowNode(node, true)
	frame.back:Hide()
end

function C:Refresh()
	if not frame or not frame:IsShown() then return end
	if special == "profiles" then
		rows = ProfileRows()
		RenderRows()
		BuildNav()
		RenderNav()
		return
	end
	if current and current.isSpecial then
		local keep = rowOffset
		local id = current.isSpecial
		local opt
		if id == "timers" then opt = TimerOptions() else opt = GeneralOptions() end
		local node = MakeNode(opt, id, nil)
		node.isSpecial = id
		current = node
		rows = PageRows(node)
		rowOffset = keep
		BuildNav()
		RenderNav()
		RenderRows()
		C:UpdateDemoButton()
		return
	end
	if current then
		rows = PageRows(current)
		BuildNav()
		RenderNav()
		RenderRows()
	end
	C:UpdateDemoButton()
end

----------------------------------------------------------------
--      Window
----------------------------------------------------------------

local function SavePosition()
	local p = Profile()
	p.configX = frame:GetLeft()
	p.configY = frame:GetTop()
end

local function RestorePosition()
	local p = Profile()
	frame:ClearAllPoints()
	if p.configX and p.configY then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.configX, p.configY)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

function C:UpdateDemoButton()
	if not frame then return end
	local on = BigWigsK5Demo and BigWigsK5Demo:IsRunning()
	local b = frame.demo
	if on then
		Solid(b.bg, COLOR.accent2[1] * 0.75, COLOR.accent2[2] * 0.75, COLOR.accent2[3] * 0.75, 1)
		b.text:SetText("CONFIG MODE: ON")
		b.glow:Show()
	else
		Solid(b.bg, COLOR.control[1], COLOR.control[2], COLOR.control[3], 1)
		b.text:SetText("CONFIG MODE: OFF")
		b.glow:Hide()
	end
end

local function CreateWindow()
	frame = CreateFrame("Frame", "BigWigsK5ConfigFrame", UIParent)
	frame:SetWidth(WIDTH)
	frame:SetHeight(HEIGHT)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function() end)
	frame:Hide()

	-- shadow and body
	local shadow = Tex(frame, "BACKGROUND", {0, 0, 0}, 0.45)
	shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6)
	shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
	local body = Tex(frame, "BACKGROUND", COLOR.bg)
	body:SetAllPoints(frame)
	Border(frame, COLOR.accent, 0.35)

	-- header
	local header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
	header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
	header:SetHeight(HEADER_H)
	header:EnableMouse(true)
	-- Manual drag: the window follows the cursor 1:1 from the first pixel (no drag threshold,
	-- no StartMoving, no clamping to the screen edges). Only a strip of the header is kept on
	-- screen so the window can always be grabbed again. 1.12 passes the button in arg1,
	-- 1.14.2 as the second handler argument.
	-- The drag starts from any empty part of the window (header, body, nav, content).
	-- Clickable rows (option rows, nav rows) start it only after the cursor moves DRAG_SLOP
	-- pixels, and a row that was dragged does not fire its click. Buttons, switches, sliders
	-- and edit boxes inside the rows keep their own mouse handling and never drag.
	local DRAG_SLOP = 4
	local dragX, dragY, dragCX, dragCY, dragWait, dragMoved
	local function DragUpdate()
		local s = frame:GetEffectiveScale()
		local cx, cy = GetCursorPosition()
		if dragWait then
			if math.abs(cx - dragCX) / s < DRAG_SLOP and math.abs(cy - dragCY) / s < DRAG_SLOP then return end
			dragWait = nil
			dragMoved = true
		end
		local left, top = cx / s + dragX, cy / s + dragY
		local us = UIParent:GetEffectiveScale() / s
		local sw, sh = UIParent:GetWidth() * us, UIParent:GetHeight() * us
		if left < 60 - WIDTH then left = 60 - WIDTH end
		if left > sw - 60 then left = sw - 60 end
		if top > sh then top = sh end
		if top < HEADER_H then top = HEADER_H end
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
	local function DragStart(slop)
		local s = frame:GetEffectiveScale()
		local cx, cy = GetCursorPosition()
		dragX, dragY = frame:GetLeft() - cx / s, frame:GetTop() - cy / s
		dragCX, dragCY = cx, cy
		dragWait = slop
		dragMoved = nil
		header:SetScript("OnUpdate", DragUpdate)
	end
	-- dragMoved stays set until the next press, so a dragged row skips its click whether
	-- the client fires OnClick before or after OnMouseUp.
	local function DragStop()
		if not dragX then return end
		header:SetScript("OnUpdate", nil)
		local moved = not dragWait
		dragX, dragY, dragWait = nil, nil, nil
		if moved then SavePosition() end
	end
	local function HookDrag(f, slop)
		f:SetScript("OnMouseDown", function(a1, a2)
			if (a2 or arg1) ~= "LeftButton" then return end
			DragStart(slop)
		end)
		f:SetScript("OnMouseUp", DragStop)
		if slop then
			local click = f:GetScript("OnClick")
			f:SetScript("OnClick", function(a1, a2, a3)
				if dragMoved then return end
				if click then click(a1, a2, a3) end
			end)
		end
	end
	HookDrag(frame)
	HookDrag(header)
	header:SetScript("OnHide", DragStop)
	local hbg = header:CreateTexture(nil, "BACKGROUND")
	hbg:SetAllPoints(header)
	Gradient(hbg, "HORIZONTAL", COLOR.accent[1] * 0.28, COLOR.accent[2] * 0.28, COLOR.accent[3] * 0.28, 1, COLOR.accent2[1] * 0.22, COLOR.accent2[2] * 0.22, COLOR.accent2[3] * 0.22, 1)
	local glowLine = header:CreateTexture(nil, "ARTWORK")
	glowLine:SetHeight(2)
	glowLine:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
	glowLine:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
	Gradient(glowLine, "HORIZONTAL", COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 1, COLOR.accent2[1], COLOR.accent2[2], COLOR.accent2[3], 1)

	local icon = header:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ICON)
	icon:SetWidth(34) icon:SetHeight(34)
	icon:SetPoint("LEFT", header, "LEFT", 14, 0)

	local title = Text(header, GameFontNormalLarge)
	title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	title:SetText("BIG WIGS |cff4daeffK5|r")
	SetColor(title, {1, 1, 1})
	-- version number from the .toc file, and whether it is outdated (C:UpdateVersion)
	frame.version = Text(header, GameFontHighlightSmall)
	frame.version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
	SetColor(frame.version, COLOR.muted)

	local close = FlatButton(header, 28, 28, "X")
	close:SetPoint("RIGHT", header, "RIGHT", -12, 0)
	close.tipTitle = "Close"
	close:SetScript("OnClick", function() frame:Hide() end)

	local demo = FlatButton(header, 150, 28, "CONFIG MODE: OFF")
	demo:SetPoint("RIGHT", close, "LEFT", -10, 0)
	demo.tipTitle = "Config mode"
	demo.tipText = "Shows every anchor and keeps every test bar on screen, with test messages, the warning sign, the proximity frame and sounds in a loop. Drag the anchors to move them and scroll the mouse wheel over an anchor to scale that section (Shift for 1 percent steps, Ctrl for its opacity); positions, scales and opacities are saved. Nothing is sent to the raid."
	demo.glow = demo:CreateTexture(nil, "BORDER")
	demo.glow:SetPoint("TOPLEFT", demo, "TOPLEFT", -3, 3)
	demo.glow:SetPoint("BOTTOMRIGHT", demo, "BOTTOMRIGHT", 3, -3)
	Solid(demo.glow, COLOR.accent2[1], COLOR.accent2[2], COLOR.accent2[3], 0.35)
	demo.glow:Hide()
	demo.clock = 0
	demo:SetScript("OnUpdate", function(a1, a2)
		local elapsed = a2 or arg1 or 0
		if not demo.glow:IsShown() then return end
		demo.clock = demo.clock + elapsed
		demo.glow:SetAlpha(0.45 + 0.4 * math.sin(demo.clock * 4))
	end)
	demo:SetScript("OnClick", function()
		if BigWigsK5Demo then BigWigsK5Demo:Toggle(not BigWigsK5Demo:IsRunning()) end
		C:Refresh()
	end)
	frame.demo = demo

	-- navigation panel
	local nav = CreateFrame("Frame", nil, frame)
	nav:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
	nav:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
	nav:SetWidth(NAV_W)
	nav:EnableMouseWheel(true)
	nav:SetScript("OnMouseWheel", function(a1, a2) C:ScrollNav(a2 or arg1) end)
	HookDrag(nav)
	local navbg = Tex(nav, "BACKGROUND", COLOR.nav)
	navbg:SetAllPoints(nav)
	local navline = Tex(nav, "BORDER", COLOR.line, 0.08)
	navline:SetWidth(1)
	navline:SetPoint("TOPRIGHT", nav, "TOPRIGHT", 0, 0)
	navline:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, 0)
	for i = 1, VisibleNav() do
		local b = CreateNavRow(nav, i)
		b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, -8 - (i - 1) * NAV_ROW_H)
		b:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -6, -8 - (i - 1) * NAV_ROW_H)
		HookDrag(b, DRAG_SLOP)
		navSlots[i] = b
	end
	frame.navTrack = Tex(nav, "BORDER", COLOR.line, 0.04)
	frame.navTrack:SetWidth(3)
	frame.navTrack:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -2, -8)
	frame.navTrack:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", -2, 8)
	frame.navThumb = Tex(nav, "ARTWORK", COLOR.accent, 0.7)
	frame.navThumb:SetWidth(3)

	-- content
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT", nav, "TOPRIGHT", PAD, -10)
	content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, BOTTOM_PAD)
	content:EnableMouseWheel(true)
	content:SetScript("OnMouseWheel", function(a1, a2) C:ScrollRows(a2 or arg1) end)
	HookDrag(content)
	frame.content = content

	frame.pageTitle = Text(content, GameFontNormalLarge)
	frame.pageTitle:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -4)
	SetColor(frame.pageTitle, {1, 1, 1})
	frame.pageSub = Text(content, GameFontHighlightSmall)
	frame.pageSub:SetPoint("TOPLEFT", frame.pageTitle, "BOTTOMLEFT", 0, -4)
	frame.pageSub:SetPoint("RIGHT", content, "RIGHT", -90, 0)
	frame.pageSub:SetHeight(14)
	SetColor(frame.pageSub, COLOR.muted)

	local back = FlatButton(content, 70, 22, "< Back")
	back:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -4)
	back:SetScript("OnClick", function()
		if current and current.fromPage and current.parent and not current.parent.fromPage then
			C:ShowPluginPage(current.fromPage)
		elseif current and current.parent and current.parent.parent then
			C:ShowNode(current.parent)
		end
	end)
	back:Hide()
	frame.back = back

	local list = CreateFrame("Frame", nil, content)
	list:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -48)
	list:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -8, 4)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(a1, a2) C:ScrollRows(a2 or arg1) end)
	HookDrag(list)
	for i = 1, 2 * VisibleRows() do
		local row = CreateRow(list, i)
		local line = math.floor((i - 1) / 2)
		local right = i - 1 - 2 * line -- 0: left column, 1: right column
		row:SetPoint("TOPLEFT", list, "TOPLEFT", right * (COL_W + COL_GAP), -line * ROW_H)
		HookDrag(row, DRAG_SLOP)
		rowSlots[i] = row
	end
	frame.rowTrack = Tex(content, "BORDER", COLOR.line, 0.04)
	frame.rowTrack:SetWidth(3)
	frame.rowTrack:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -48)
	frame.rowTrack:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 4)
	frame.rowThumb = Tex(content, "ARTWORK", COLOR.accent, 0.7)
	frame.rowThumb:SetWidth(3)

	-- profiles panel (filled by Gui\Profiles.lua)
	local pp = CreateFrame("Frame", nil, content)
	pp:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -48)
	pp:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 4)
	pp:Hide()
	HookDrag(pp)
	frame.profilePanel = pp

	frame:SetScript("OnHide", function()
		ClosePopup()
		HideTip()
	end)

	table.insert(UISpecialFrames, "BigWigsK5ConfigFrame")
	RestorePosition()
end

-- "v3.0.8" and what the other players' versions say about it (Plugins\Version.lua GetVersionState)
function C:UpdateVersion()
	if not frame then return end
	local version, newer = BigWigsVersionQuery:GetVersionState()
	local text = version and "v" .. version or ""
	if newer then
		text = "|cffff2020" .. text .. "   Outdated, " .. newer .. " is out. Update now!|r"
	elseif newer == false then
		text = text .. "   |cff40d060Up to date|r"
	end
	frame.version:SetText(text)
end

function C:Open()
	if not frame then CreateWindow() end
	C:UpdateVersion()
	BigWigsVersionQuery:AskVersion()
	BigWigsK5Compat:CheckExactTargeting()
	C:FixMinimapButton()
	frame:Show()
	if special == "profiles" then
		C:ShowPage("profiles")
	elseif current and current.isSpecial then
		C:ShowPage(current.isSpecial)
	elseif current then
		C:ShowNode(current, true, true)
	else
		C:ShowPage("general")
	end
	C:UpdateDemoButton()
end

function C:Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		C:Open()
	end
end

-- FuBarPlugin-2.0.lua:1269 puts the minimap button in the BACKGROUND layer, which is under the minimap
-- (MinimapCluster frameStrata="LOW": 1.12.1 FrameXML\Minimap.xml:56, 1.14.2 interface_vanilla\framexml\minimap.xml:56).
function C:FixMinimapButton()
	if BigWigsOptions and BigWigsOptions.minimapFrame then
		local frame = BigWigsOptions.minimapFrame
		frame:SetFrameStrata("MEDIUM")
		-- The minimap icon shows the flat tooltip (C.TipShow) instead of the Tablet-2.0 tooltip.
		-- Tablet's OnEnter wrapper only opens for registered frames (Tablet-2.0.lua Register,
		-- "if self.registry[parent]"), so unregistering the minimap frame switches Tablet off there.
		if not frame.k5tip then
			frame.k5tip = true
			local tablet = AceLibrary("Tablet-2.0")
			if tablet:IsRegistered(frame) then tablet:Unregister(frame) end
			local onEnter = frame:GetScript("OnEnter")
			local onLeave = frame:GetScript("OnLeave")
			frame:SetScript("OnEnter", function(a1, a2, a3, a4)
				if onEnter then onEnter(a1, a2, a3, a4) end
				frame.k5hover = true
				BigWigsOptions:K5ShowTip(frame)
			end)
			frame:SetScript("OnLeave", function(a1, a2, a3, a4)
				if onLeave then onLeave(a1, a2, a3, a4) end
				frame.k5hover = false
			end)
		end
	end
end

----------------------------------------------------------------
--      /bw without arguments opens the window
----------------------------------------------------------------
-- Core.lua registers /bw under the fixed name BIGWIGSKFIVE (AceConsole-2.0.lua:1731 SlashCmdList[name]).

do
	local original = SlashCmdList and SlashCmdList["BIGWIGSKFIVE"]
	if original then
		SlashCmdList["BIGWIGSKFIVE"] = function(msg)
			if msg == nil or string.find(msg, "^%s*$") then
				C:Toggle()
			elseif string.find(string.lower(msg), "^%s*banan%s*$") then
				DEFAULT_CHAT_FRAME:AddMessage("An egg is not a baloon.")
			else
				original(msg)
			end
		end
	end
end

-- Another BigWigs (for example BigWigs Elysium on 1.12) registers /bw too under a random SlashCmdList name.
-- The client picks the first SlashCmdList entry whose SLASH_<name><n> matches, in table order, so which addon
-- answered /bw depended on the client. After every addon has loaded, take /bw and /bigwigs away from all other
-- entries so /bw always opens this window on 1.12.1 and 1.14.2.
local function ClaimSlash()
	local mine = {}
	local i = 1
	while getglobal("SLASH_BIGWIGSKFIVE" .. i) do
		mine[string.lower(getglobal("SLASH_BIGWIGSKFIVE" .. i))] = true
		i = i + 1
	end
	if not SlashCmdList or not SlashCmdList["BIGWIGSKFIVE"] then return end
	for name in pairs(SlashCmdList) do
		if name ~= "BIGWIGSKFIVE" then
			local n = 1
			while getglobal("SLASH_" .. name .. n) do
				local word = getglobal("SLASH_" .. name .. n)
				if type(word) == "string" and mine[string.lower(word)] then
					setglobal("SLASH_" .. name .. n, "/k5disabled" .. name .. n)
				end
				n = n + 1
			end
		end
	end
	-- 1.14.2 caches commands: ChatFrame_ImportListToHash (FrameXML\ChatFrame.lua) copies every SLASH_ word into
	-- hash_SlashCmdList and moves the entry out of SlashCmdList, so an entry cached before this ran is missed by
	-- the loop above and its old /bw stays in the cache. Point the cached words at this addon. 1.12 has no cache.
	if hash_SlashCmdList then
		local word
		for word in pairs(mine) do hash_SlashCmdList[string.upper(word)] = SlashCmdList["BIGWIGSKFIVE"] end
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
	C:FixMinimapButton()
	ClaimSlash()
end)
