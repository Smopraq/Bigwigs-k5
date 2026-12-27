-- Bigwigs-k5 options window.
-- Shows every option of BigWigs.cmdtable (the Ace2 options table that /bw and the old Dewdrop menu
-- used), so boss modules and plugins need no changes. Adds the General, Profiles and Timer deviations
-- pages. Opened by /bw without arguments and by the minimap icon (Options.lua).
-- Works on 1.12.1 and 1.14.2. Lua 5.0 syntax only.

BigWigsK5Config = {}
local C = BigWigsK5Config

local WIDTH, HEIGHT = 800, 540
local HEADER_H = 58
local NAV_W = 220
local PAD = 16
local CONTENT_W, CONTENT_H = 546, 472
local CONTROL_W = 200
local TITLE_H = 50              -- page title
local STAGE_H = 104             -- sample bars on the Bars & colors page
local TAB_H = 30
local ROW_MAX, ROW_MIN = 34, 23 -- rows share the free height; a page that would need lower rows gets page buttons
local MAX_ROWS = math.floor((CONTENT_H - TITLE_H) / ROW_MIN)
local PAGED_ROW_H, PAGER_H = 24, 34
local PROFILE_ROW_H = 30
local SIDE_W, SIDE_GAP = 150, 14 -- list beside the rows: the bosses of a raid, or the sections of a long tab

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
	dangerfill = {0.137, 0.082, 0.102},
	dangertext = {1.00, 0.62, 0.62},
	control = {0.11, 0.12, 0.15},
	button = {0.19, 0.42, 0.62},
	choice = {0.16, 0.29, 0.41},
	config = {0.42, 0.23, 0.57},   -- config mode button while it is on
	white = {1, 1, 1},
	nav_text = {0.76, 0.78, 0.83},
	tab_text = {0.64, 0.67, 0.74},
}

local ICON = "Interface\\AddOns\\Bigwigs-k5\\Icons\\core-enabled"
local FLAT = "Interface\\ChatFrame\\ChatFrameBackground"
local TEXTURES = "Interface\\AddOns\\Bigwigs-k5\\Textures\\"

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

-- Font size of a text in this window. Same font file as the game text, so other languages keep their letters.
local function Size(fs, size)
	fs:SetFont(GameFontNormal:GetFont(), size)
end

-- The K5 bar texture in one color: filled switches, sliders, choice lists and buttons.
local function Sheen(parent, layer, c)
	local t = parent:CreateTexture(nil, layer)
	t:SetTexture(TEXTURES .. "k5sheen")
	t:SetVertexColor(c[1], c[2], c[3], 1)
	return t
end

-- Small triangle, for example "k5down".
local function Triangle(parent, file, w, h)
	local t = parent:CreateTexture(nil, "OVERLAY")
	t:SetTexture(TEXTURES .. file)
	t:SetVertexColor(COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 1)
	t:SetWidth(w) t:SetHeight(h)
	return t
end

-- Black edge with a light rim around it, under the fill of a switch, slider or color.
local function Well(f, rim)
	local outer = Tex(f, "BACKGROUND", COLOR.white, rim or 0.12)
	outer:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
	outer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
	local edge = Tex(f, "BORDER", {0, 0, 0})
	edge:SetAllPoints(f)
end

local function Inset(t, f)
	t:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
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

-- Button of this window, as wide as its label unless w is given. kind: "accent", "danger", "on" (config mode
-- runs) or nil.
local function PaintEdge(b, c, a)
	for i = 1, 4 do Solid(b.edge[i], c[1], c[2], c[3], a) end
end

local function PaintButton(b, kind)
	b.kind = kind
	local bg, text = COLOR.control, COLOR.white
	if kind == "danger" then bg, text = COLOR.dangerfill, COLOR.dangertext elseif kind == "on" then bg = COLOR.config end
	Solid(b.bg, bg[1], bg[2], bg[3], 1)
	if kind == "accent" then b.sheen:Show() else b.sheen:Hide() end
	SetColor(b.text, text)
	if kind == "accent" then PaintEdge(b, COLOR.accent, 1)
	elseif kind == "danger" then PaintEdge(b, COLOR.danger, 1)
	else PaintEdge(b, COLOR.white, 0.18) end
end

local function SetButtonLabel(b, label)
	b.text:SetText(label)
	b:SetWidth(math.ceil(b.text:GetStringWidth()) + 28)
end

local function WindowButton(parent, w, h, label, kind)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(h)
	b.bg = Tex(b, "BACKGROUND", COLOR.control)
	b.bg:SetAllPoints(b)
	b.sheen = Sheen(b, "BORDER", COLOR.button)
	b.sheen:SetAllPoints(b)
	b.edge = {Border(b, COLOR.white, 0.18)}
	for i = 1, 4 do b.edge[i]:SetDrawLayer("ARTWORK") end -- over the sheen
	b.text = Text(b, GameFontHighlightSmall)
	Size(b.text, 11)
	b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
	SetButtonLabel(b, label or "")
	if w then b:SetWidth(w) end
	PaintButton(b, kind)
	b:SetScript("OnEnter", function(a1) local self = a1 or this
		PaintEdge(self, COLOR.white, 1)
		if self.tipTitle or self.tipText then ShowTip(self, self.tipTitle, self.tipText) end
	end)
	b:SetScript("OnLeave", function(a1) local self = a1 or this
		PaintButton(self, self.kind)
		HideTip()
	end)
	return b
end
C.WindowButton = WindowButton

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
	return node.label or node.opt.guiName or node.opt.name or tostring(node.key)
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

local function ChoiceLabel(opt, value)
	local validate = opt.validate
	if opt.guiChoices then
		for i = 1, table.getn(opt.guiChoices) do
			local column = opt.guiChoices[i]
			for j = 1, table.getn(column) do
				if column[j][2] and column[j][1] == value then return column[j][2] end
			end
		end
	end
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
local rowSlots = {}    -- content row widgets
local navEntries = {}  -- current nav list
local rows = {}        -- current content rows (nodes)
-- What the content area shows: tabs = the tabs of this page, tab = the open one, acts = the buttons in the stage,
-- stage = sample bars on or off, rowH and perPage = the row layout, no and count = the page numbers of a list that is
-- longer than the page, foot = the buttons under such a list.
local page = {tabs = {}, acts = {}, foot = {}, side = {}, x = 0, rowH = ROW_MAX, perPage = MAX_ROWS, no = 1, count = 1}
local openTab = {}     -- page id -> number of the tab that was open last
local openSide = {}    -- tab id -> number of the section, raid path -> key of the boss that was open last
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
	local runningText = "None running. A module starts by itself when you meet the boss."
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

-- The "Skin and scale" tab of the Bars & colors page.
local LOOK = {
	type = "group",
	name = "Skin and scale",
	args = {
		globalscale = {
			type = "range", order = 1,
			name = "Global scale",
			desc = "Scales every Big Wigs frame at once: bars, emphasized bars, messages, warning sign and the proximity panel. Each anchor's own scale is multiplied by this.",
			min = C.SCALE_MIN, max = C.SCALE_MAX, step = C.SCALE_STEP, isPercent = true,
			get = function() return C.GlobalScale() end,
			set = function(v) C.SetGlobalScale(v) end,
		},
		oldskool = {
			type = "toggle", order = 2,
			name = "Oldskool skin",
			desc = "Shows the timer bars, the anchors, the warning sign and the proximity panel in the look of the original Big Wigs. Your own look settings are kept and come back when you switch this off.",
			get = function() return C.Oldskool() end,
			set = function(v) C.SetOldskool(v) end,
		},
	},
}

-- Tables on the Timer deviations page. A column: left edge, width, side of the text and color.
local LOG_COLUMNS = {
	{10, 44, "LEFT", COLOR.muted}, {54, 128, "LEFT", COLOR.text}, {190, 124, "LEFT", COLOR.white},
	{316, 58, "RIGHT", COLOR.text}, {376, 46, "RIGHT", COLOR.text},
	{424, 56, "RIGHT", COLOR.dangertext}, {482, 54, "RIGHT", COLOR.dangertext},
}
local ATTEMPT_COLUMNS = {{10, 260, "LEFT", COLOR.text}, {280, 80, "RIGHT", COLOR.text}, {370, 80, "RIGHT", COLOR.text}}
local MONTHS = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}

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
		-- the "Clear" button goes under the log it clears
		local clear = opt.args.clear
		opt.args.header2 = nil
		opt.args.clear = {type = clear.type, order = 700, name = clear.name, desc = clear.desc, danger = clear.danger, func = clear.func}
	end
	opt.args.zzlogheader = {type = "header", order = 500, name = "Deviation log"}
	local lines = tc and tc.GetLogLines and tc:GetLogLines(60) or {}
	if table.getn(lines) == 0 then
		opt.args.zzlog0 = {type = "description", order = 501, name = "Nothing recorded yet."}
	else
		opt.args.zzlog0 = {type = "description", order = 500.5, head = true, columns = LOG_COLUMNS, name = "", cells = {"Date", "Boss", "Bar", "Expected", "On time", "Early", "Late"}}
	end
	for i = 1, table.getn(lines) do
		local e = lines[i].entry
		local _, _, month, day = string.find(e.date, "^%d+%-(%d+)%-(%d+)")
		opt.args["zzlog" .. i] = {
			type = "description", order = 500 + i, columns = LOG_COLUMNS, name = e.bar, desc = lines[i].text,
			cells = {
				month and tonumber(day) .. " " .. MONTHS[tonumber(month)] or e.date, e.boss, e.bar, e.expected,
				(e.casts - e.early - e.late) .. "/" .. e.casts,
				e.early > 0 and string.format("%d (%.1fs)", e.early, -e.worstEarly) or "-",
				e.late > 0 and string.format("%d (%.1fs)", e.late, e.worstLate) or "-",
			},
		}
	end
	local attempts = tc and tc.GetAttemptLines and tc:GetAttemptLines() or {}
	opt.args.zzattheader = {type = "header", order = 800, name = "Logged attempts"}
	if table.getn(attempts) == 0 then
		opt.args.zzatt0 = {type = "description", order = 801, name = "No attempts logged yet."}
	else
		opt.args.zzatt0 = {type = "description", order = 800.5, head = true, columns = ATTEMPT_COLUMNS, name = "", cells = {"Boss", "Attempts", "Kills"}}
	end
	for i = 1, table.getn(attempts) do
		opt.args["zzatt" .. i] = {type = "description", order = 800 + i, columns = ATTEMPT_COLUMNS, name = attempts[i][1], cells = attempts[i]}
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
-- options. A page with many rows shows each header as a tab. A third value puts members together on one tab with that
-- name, without headers; the switches "Bars" and "Messages" then get the fourth value (or the header) in front of
-- their name. The page shows that plugin's own option table, so options added to a plugin appear by
-- themselves. A plugin in the Plugins section that is in no list here goes to the "Other" page.
local PLUGIN_PAGES = {
	{id = "barscolors", label = "Bars & colors", desc = "Timer bars and the colors of bars and messages.", members = {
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
		{"BigWigsPulltimer", "Pull timer", "Timers"},
		{"BigWigsCommonAuras", "Common auras"},
		{"BigWigsCcMonitor", "Crowd control monitor", "Timers", "Crowd control"},
		{"BigWigsTranq", "Tranquilizing Shot", "Timers"},
		{"BigWigsIgnite", "Ignite", "Timers"},
		{"BigWigsSewageSlime", "Bombard Slime (Grobbulus)", "Timers", "Bombard Slime"},
		{"BigWigsWorldBuffs", "World buffs", "Timers", "World buff"},
	}},
	{id = "groupchecks", label = "Group checks", desc = "Version check, sync test and the heal sender.", members = {
		{"BigWigsVersionQuery", "Version check"},
		{"BigWigsTest", "Sync test"},
		{"BigWigsHealSender", "Heal sender"},
	}},
	{id = "threat", label = "Threat", desc = "The threat meter, its warnings, the master target and the KTM threat reset.", members = {
		{"BigWigsThreat", "Threat meter"},
		{"BigWigsKtm", "KTM threat reset", "Panel"},
	}},
	{id = "combatlog", label = "Combat log & records", desc = "Combat log range and boss kill records.", members = {
		{"BigWigsRange", "Combat log range"},
		{"BigWigsBossRecords", "Boss records"},
	}},
	{id = "pvp", label = "Battlegrounds", desc = "Battleground timer bars: battle start, Warsong Gulch and Arathi Basin.", members = {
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
					kids[i].pageTab = page.members[j][3]
					kids[i].pagePrefix = page.members[j][4] or page.members[j][2]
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

-- Drops header rows without a title and header rows with nothing under them. A header with sub = true is a section
-- inside the tab of the header above it.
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
			if opt.type == "header" and last and last.opt.type == "header" and (last.sub or not list[i].sub) then table.remove(out) end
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
-- (the minimap icon and tooltip options FuBarPlugin-2.0 adds, Options.lua:97-104).
-- A sub group is shown on the page itself, under a header with its name, so no option needs a page of its own. On a
-- plugin page that header becomes a tab, after the plugin's own rows.
local function AddKids(list, parent, skip, sub)
	local kids, groups = Children(parent), {}
	for i = 1, table.getn(kids) do
		if kids[i].opt.type == "group" then
			table.insert(groups, kids[i])
		elseif not skip or not skip[kids[i].opt] then
			kids[i].sub = sub
			table.insert(list, kids[i])
		end
	end
	return groups
end

local function AllRows(node)
	if node.pluginPage then
		local list = {}
		local members = PageMembers(FindPluginPage(node.pluginPage), PluginSections())
		local G = getfenv(0)
		local skip = {}
		-- Local test does what config mode does; only Sync test stays (Plugins\Test.lua).
		if type(G.BigWigsTest) == "table" and G.BigWigsTest.consoleOptions then
			local localTest = G.BigWigsTest.consoleOptions.args[AceLibrary("AceLocale-2.2"):new("BigWigsTest")["local"]]
			if localTest then skip[localTest] = true end
		end
		for i = 1, table.getn(members) do
			local m = members[i]
			local head = MakeNode({type = "header", name = m.pageLabel}, "header-" .. tostring(m.key), m)
			head.pageTab, head.pagePrefix = m.pageTab, m.pagePrefix
			table.insert(list, head)
			local groups = AddKids(list, m, skip)
			for j = 1, table.getn(groups) do
				local g = groups[j]
				table.insert(list, MakeNode({type = "header", name = NodeName(g)}, "header-" .. tostring(g.key), m))
				local inner = AddKids(list, g, nil, true)
				for k = 1, table.getn(inner) do
					local h = MakeNode({type = "header", name = NodeName(inner[k])}, "header-" .. tostring(inner[k].key), g)
					h.sub = true
					table.insert(list, h)
					AddKids(list, inner[k], nil, true)
				end
			end
		end
		if node.pluginPage == "barscolors" then
			table.insert(list, MakeNode({type = "header", name = LOOK.name}, "header-look", nil))
			local kids = Children(MakeNode(LOOK, "look", nil))
			for j = 1, table.getn(kids) do table.insert(list, kids[j]) end
		end
		return CleanHeaders(list)
	end
	local list = {}
	local groups = AddKids(list, node)
	for i = 1, table.getn(groups) do
		table.insert(list, MakeNode({type = "header", name = NodeName(groups[i])}, "header-" .. tostring(groups[i].key), node))
		AddKids(list, groups[i])
	end
	if node.isSpecial == "general" then
		local extra = Children(RootNode())
		local header = false
		for i = 1, table.getn(extra) do
			local skip = ROOT_SKIP[extra[i].key]
			if extra[i].key == "hide" and IsAddOnLoaded("FuBar") then skip = false end -- there is no "Minimap icon" switch then
			if extra[i].opt.type ~= "group" and not skip then
				if not header then
					table.insert(list, MakeNode({type = "header", name = "Icon and tooltip", order = 900}, "iconheader", node))
					header = true
				end
				table.insert(list, extra[i])
			end
		end
	end
	return CleanHeaders(list)
end

-- Buttons that belong side by side: every "execute" option without its own label (opt.button).
local function IsButton(node)
	return node.opt.type == "execute" and not node.opt.button
end

-- The rows as they are drawn. The dangerous buttons go to the end of their section (not on the General page), and
-- buttons that follow each other share one row.
local function PackRows(list, keepOrder)
	local out, last = {}, {}
	local function Add(node)
		local prev = out[table.getn(out)]
		if not IsButton(node) then
			table.insert(out, node)
		elseif prev and prev.buttons then
			table.insert(prev.buttons, node)
		else
			table.insert(out, {buttons = {node}, opt = {type = "buttons"}})
		end
	end
	local function AddLast()
		for i = 1, table.getn(last) do Add(last[i]) end
		last = {}
	end
	for i = 1, table.getn(list) do
		local node = list[i]
		if node.opt.type == "header" then AddLast() end
		if IsButton(node) and node.opt.danger and not keepOrder then
			table.insert(last, node)
		else
			Add(node)
		end
	end
	AddLast()
	return out
end

-- The tabs of a page: one per header, on a plugin page or the Timer deviations page with more than 13 rows, and on any
-- page with more than 16 rows and more than 3 headers.
-- Returns nil when the page needs no tabs.
local function MakeTabs(node, list)
	local n = table.getn(list)
	local heads = 0
	for i = 1, n do
		if list[i].opt.type == "header" then heads = heads + 1 end
	end
	local tabs = {}
	local wanted = heads > 3 and n > 16
	if table.getn(PackRows(list)) > 13 and (node.pluginPage or node.isSpecial == "timers") then wanted = true end
	if not wanted or heads == 0 then return nil end
	local tab, prefix
	for i = 1, n do
		local row = list[i]
		if row.opt.type == "header" and not row.sub then
			prefix = row.pageTab and row.pagePrefix
			local name = row.pageTab or NodeName(row)
			tab = nil
			for k = 1, table.getn(tabs) do
				if row.pageTab and tabs[k].name == name then tab = tabs[k] end
			end
			if not tab then
				tab = {name = name, rows = {}}
				table.insert(tabs, tab)
			end
		else
			if not tab then
				tab = {name = node.isSpecial == "timers" and "Timer check" or NodeName(node), rows = {}}
				table.insert(tabs, tab)
			end
			if prefix then
				local name = NodeName(row)
				if name == "Bars" or name == "Messages" then row.label = prefix .. " " .. string.lower(name) end
			end
			table.insert(tab.rows, row)
		end
	end
	return tabs
end

-- The bosses of a raid node, trash last, without the modules that have nothing to set. nil for any other node.
local function RaidBosses(node)
	if not node or node.pluginPage or node.isSpecial then return nil end
	local kids = Children(node)
	if table.getn(kids) == 0 then return nil end
	local trash, last = {}, {}
	for _, module in BigWigs:IterateModules() do
		if module.trashMod and module.translatedName then trash[module.translatedName] = true end
	end
	local list = {}
	for i = 1, table.getn(kids) do
		if kids[i].opt.type ~= "group" then return nil end
		if table.getn(Children(kids[i])) > 0 then table.insert(trash[kids[i].opt.name] and last or list, kids[i]) end
	end
	for i = 1, table.getn(last) do table.insert(list, last[i]) end
	return list[1] and list
end

local function PageId(node)
	return node.pluginPage or node.isSpecial or node.path
end

-- Builds the rows of a page and its layout (page). Every row is on screen: the rows share the height that the title,
-- the sample bars and the tabs leave. A tab that is too long for that gets a list of its sections beside the rows, and
-- any other long list (the deviation log) gets page buttons. The bosses of a raid are in such a list too.
local function PageRows(node)
	local list = AllRows(node)
	page.acts, page.foot, page.head = {}, {}, nil
	page.stage = node.pluginPage == "barscolors"
	page.side, page.x = {}, 0
	local bosses = RaidBosses(node.parent)
	if bosses and table.getn(bosses) > 1 then
		for i = 1, table.getn(bosses) do
			table.insert(page.side, {label = NodeName(bosses[i]), node = bosses[i], on = bosses[i].key == node.key})
		end
	end
	if node.pluginPage == "barscolors" then
		local keep = {}
		for i = 1, table.getn(list) do
			table.insert(list[i].opt.guiStage and list[i].opt.type == "execute" and page.acts or keep, list[i])
		end
		list = CleanHeaders(keep)
	end
	page.tabs = MakeTabs(node, list) or {}
	local n = table.getn(page.tabs)
	if n > 0 then
		page.tab = openTab[PageId(node)] or 1
		if page.tab > n then page.tab = 1 end
		list = page.tabs[page.tab].rows
	end
	page.top = TITLE_H
	if page.stage then page.top = page.top + STAGE_H + 8 end
	if n > 0 then page.top = page.top + TAB_H + 4 end
	local free = CONTENT_H - page.top
	local sections, one = {}, {}
	for i = 1, table.getn(list) do
		if list[i].opt.type == "header" then
			table.insert(sections, {label = NodeName(list[i]), rows = {}})
		else
			if table.getn(sections) == 0 then table.insert(sections, {label = "General", rows = {}}) end
			table.insert(sections[table.getn(sections)].rows, list[i])
			table.insert(one, list[i])
		end
	end
	if table.getn(sections) == 1 then
		list = one -- a single header says nothing that the title or the tab doesn't
	elseif node.pluginPage and table.getn(list) * ROW_MIN > free then
		page.sideId = PageId(node) .. "#" .. (page.tab or 1)
		local no = openSide[page.sideId] or 1
		if no > table.getn(sections) then no = 1 end
		for i = 1, table.getn(sections) do
			table.insert(page.side, {label = sections[i].label, no = i, on = i == no})
		end
		list = sections[no].rows
	end
	if table.getn(page.side) > 0 then page.x = SIDE_W + SIDE_GAP end
	list = PackRows(list, node.isSpecial == "general")
	n = table.getn(list)
	page.count = 1
	page.perPage = n
	page.rowH = ROW_MAX
	if n > 0 and math.floor(free / n) < ROW_MAX then page.rowH = math.floor(free / n) end
	if page.rowH < ROW_MIN then
		local keep = {}
		for i = 1, n do
			local buttons = list[i].buttons
			if buttons then
				for k = 1, table.getn(buttons) do table.insert(page.foot, buttons[k]) end
			else
				table.insert(keep, list[i])
			end
		end
		list = keep
		page.rowH = PAGED_ROW_H
		page.perPage = math.floor((free - PAGER_H) / PAGED_ROW_H)
		if keep[1].opt.head then -- the column names stay on top of every page
			page.head = table.remove(keep, 1)
			page.perPage = page.perPage - 1
		end
		page.count = math.ceil(table.getn(list) / page.perPage)
	end
	if page.no > page.count then page.no = page.count end
	page.newest = node.isSpecial == "timers"
	return list
end

-- Rows at the top of the Profiles page: the AceDB-2.0 profile options of the root table.
local function ProfileRows()
	local list = {}
	local root = Children(RootNode())
	for i = 1, table.getn(root) do
		if root[i].key == "profile" then
			table.insert(list, MakeNode({type = "header", name = "Settings profile"}, "profileheader", nil))
			local kids = Children(root[i])
			for j = 1, table.getn(kids) do table.insert(list, kids[j]) end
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
		table.insert(navEntries, {kind = "section", id = "pluginsection", label = "Plugins"})
		for j = 1, table.getn(PLUGIN_PAGES) do
			if table.getn(PageMembers(PLUGIN_PAGES[j], secs)) > 0 then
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
					table.insert(navEntries, {kind = "node", id = kid.path, label = NodeName(kid), node = kid, depth = 1})
				end
			end
		end
	end
end

----------------------------------------------------------------
--      Content rows
----------------------------------------------------------------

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
	end
end

-- The raid icons in a row, first to last (a "text" option with icons = the function that reads its value). A click
-- turns an icon off (faded) or on. Dragging one moves it: it changes places as soon as the mouse is over another.
local ICON_CELL = CONTROL_W / 8
local function CreateIconStrip(row)
	local strip = CreateFrame("Frame", nil, row)
	strip:SetWidth(CONTROL_W) strip:SetHeight(24)
	strip:SetPoint("RIGHT", row, "RIGHT", -10, 0)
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

-- Buttons side by side in a row, or at the left of the page numbers. owner.buttons keeps the made buttons.
local function ShowButtons(owner, nodes, h)
	if not owner.buttons then owner.buttons = {} end
	local x = 10
	for i = 1, math.max(table.getn(nodes), table.getn(owner.buttons)) do
		local b, node = owner.buttons[i], nodes[i]
		if node and not b then
			b = WindowButton(owner, nil, 24, "")
			b:SetScript("OnClick", function(a1) local self = a1 or this
				if self.disabled or not self.node then return end
				NodeExec(self.node)
				C:Refresh()
			end)
			owner.buttons[i] = b
		end
		if node then
			b.node = node
			b.tipTitle, b.tipText = NodeName(node), node.opt.desc
			SetButtonLabel(b, NodeName(node))
			SetButtonEnabled(b, not IsDisabled(node))
			PaintButton(b, node.opt.danger and "danger" or "accent")
			b:SetHeight(h)
			b:ClearAllPoints()
			b:SetPoint("LEFT", owner, "LEFT", x, 0)
			x = x + b:GetWidth() + 8
			b:Show()
		else
			b.node = nil
			b:Hide()
		end
	end
end

-- Slider: a filled bar with the value in it. It follows the mouse by the cursor position, as the icon strip does, so it
-- needs no thumb texture and works the same on 1.12.1 and 1.14.2.
local SLIDER_IN = CONTROL_W - 2
local function CreateSlider(row)
	local sl = CreateFrame("Button", nil, row)
	sl:SetWidth(CONTROL_W) sl:SetHeight(18)
	sl:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	Well(sl)
	sl.track = Tex(sl, "ARTWORK", COLOR.control)
	Inset(sl.track, sl)
	local top = CreateFrame("Frame", nil, sl)
	top:SetAllPoints(sl)
	sl.fill = Sheen(top, "ARTWORK", COLOR.accent)
	sl.fill:SetHeight(16)
	sl.fill:SetPoint("TOPLEFT", sl, "TOPLEFT", 1, -1)
	sl.mark = Tex(top, "OVERLAY", COLOR.white)
	sl.mark:SetWidth(3) sl.mark:SetHeight(22)
	sl.value = Text(top, GameFontHighlightSmall)
	Size(sl.value, 11)
	sl.value:SetPoint("RIGHT", sl, "RIGHT", -7, 0)

	local dragged -- path of the option that is being changed
	local function Stop()
		dragged = nil
		sl:SetScript("OnUpdate", nil)
	end
	local function Drag()
		local node = row.node
		if not node or node.path ~= dragged or row.disabled then Stop() return end
		local opt = node.opt
		local min, max = opt.min or 0, opt.max or 1
		local step = opt.step and opt.step > 0 and opt.step or (max - min) / 100
		local p = (GetCursorPosition() / sl:GetEffectiveScale() - sl:GetLeft() - 1) / SLIDER_IN
		local v = math.floor(p * (max - min) / step + 0.5) * step + min
		if v > max then v = max elseif v < min then v = min end
		if opt.snap then v = opt.snap(v) end -- only values that can be set now
		if v ~= row.lastValue then
			row.lastValue = v
			NodeSet(node, v)
			C:UpdateSlider(row, v)
			C:UpdateStage()
		end
	end
	sl:SetScript("OnMouseDown", function(a1, a2)
		if (a2 or arg1) ~= "LeftButton" or row.disabled or not row.node then return end
		ClosePopup()
		dragged = row.node.path
		sl:SetScript("OnUpdate", Drag)
		Drag()
	end)
	sl:SetScript("OnMouseUp", function()
		if not dragged then return end
		Stop()
		C:Refresh()
	end)
	sl:SetScript("OnHide", Stop)
	sl:SetScript("OnEnter", function() ShowTip(row, row.tipTitle, row.tipText) end)
	sl:SetScript("OnLeave", HideTip)
	return sl
end

local function CreateSwitch(row)
	local sw = CreateFrame("Button", nil, row)
	sw:SetWidth(44) sw:SetHeight(16)
	sw:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	Well(sw)
	sw.on = Sheen(sw, "ARTWORK", COLOR.accent)
	Inset(sw.on, sw)
	sw.off = Tex(sw, "ARTWORK", COLOR.off)
	Inset(sw.off, sw)
	sw.knobOn = Tex(sw, "OVERLAY", COLOR.white)
	sw.knobOn:SetWidth(10) sw.knobOn:SetHeight(14)
	sw.knobOn:SetPoint("RIGHT", sw, "RIGHT", -1, 0)
	sw.knobOff = Tex(sw, "OVERLAY", COLOR.muted)
	sw.knobOff:SetWidth(10) sw.knobOff:SetHeight(14)
	sw.knobOff:SetPoint("LEFT", sw, "LEFT", 1, 0)
	sw:SetScript("OnClick", function() RowClick(row) end)
	return sw
end

local function CreateSwatch(row)
	local cs = CreateFrame("Button", nil, row)
	cs:SetWidth(44) cs:SetHeight(16)
	cs:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	Well(cs, 0.35)
	cs.fill = Tex(cs, "ARTWORK", COLOR.white)
	Inset(cs.fill, cs)
	cs:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		OpenColorPicker(row.node)
	end)
	return cs
end

local function CreateChoice(row)
	local dd = CreateFrame("Button", nil, row)
	dd:SetWidth(CONTROL_W) dd:SetHeight(20)
	dd:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	local bg = Sheen(dd, "BACKGROUND", COLOR.choice)
	bg:SetAllPoints(dd)
	Border(dd, COLOR.white, 0.2)
	dd.arrow = Triangle(dd, "k5down", 9, 6)
	dd.arrow:SetPoint("RIGHT", dd, "RIGHT", -9, 0)
	dd.text = Text(dd, GameFontHighlightSmall)
	Size(dd.text, 12)
	dd.text:SetHeight(14)
	dd.text:SetPoint("LEFT", dd, "LEFT", 9, 0)
	dd.text:SetPoint("RIGHT", dd, "RIGHT", -24, 0)
	dd:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		OpenChoices(row.node, dd)
	end)
	dd:SetScript("OnEnter", function() ShowTip(row, row.tipTitle, row.tipText) end)
	dd:SetScript("OnLeave", HideTip)
	return dd
end

local function CreateEdit(row, i)
	local eb = CreateFrame("EditBox", "BigWigsK5ConfigEdit" .. i, row, "BigWigsK5EditBoxTemplate")
	eb:SetWidth(CONTROL_W) eb:SetHeight(20)
	eb:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	eb.bg = Tex(eb, "BACKGROUND", COLOR.control)
	eb.bg:SetAllPoints(eb)
	Border(eb, COLOR.white, 0.2)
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
	return eb
end

local function CreateRow(parent, i)
	local row = CreateFrame("Button", nil, parent)
	row:EnableMouseWheel(true)
	row.hl = Tex(row, "BACKGROUND", COLOR.hover)
	row.hl:SetAllPoints(row)
	row.hl:Hide()
	row.label = Text(row, GameFontHighlight)
	row.line = Tex(row, "ARTWORK", COLOR.white, 0.055)
	row.line:SetHeight(1)
	row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
	row.headline = Tex(row, "ARTWORK", COLOR.accent, 0.35)
	row.headline:SetHeight(1)
	row.headline:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.headline:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)

	row.switch = CreateSwitch(row)
	row.slider = CreateSlider(row)
	row.swatch = CreateSwatch(row)
	row.choice = CreateChoice(row)
	row.edit = CreateEdit(row, i)
	row.icons = CreateIconStrip(row)
	-- a small button at the right of a name, for example a list entry with "Remove"
	row.button = WindowButton(row, 80, 20, "")
	row.button:SetPoint("RIGHT", row, "RIGHT", -10, 0)
	row.button:SetScript("OnClick", function()
		if row.disabled or not row.node then return end
		NodeExec(row.node)
		C:Refresh()
	end)

	row:SetScript("OnClick", function() RowClick(row) end)
	row:SetScript("OnEnter", function()
		if row.hover then row.hl:Show() end
		ShowTip(row, row.tipTitle, row.tipText)
	end)
	row:SetScript("OnLeave", function() row.hl:Hide() HideTip() end)
	row:SetScript("OnMouseWheel", function(a1, a2) C:Wheel(a2 or arg1, true) end)
	return row
end

function C:UpdateSlider(row, v)
	local opt = row.node.opt
	local min, max = opt.min or 0, opt.max or 1
	local p = 0
	if max > min then p = (v - min) / (max - min) end
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	local sl = row.slider
	local w = SLIDER_IN * p
	sl.fill:SetWidth(w < 1 and 1 or w)
	sl.mark:SetPoint("CENTER", sl, "LEFT", 1 + w, 0)
	sl.value:SetText(FormatRange(opt, v))
end

local NONE = {}
local function HideControls(row)
	row.switch:Hide() row.button:Hide() row.slider:Hide() row.headline:Hide()
	row.swatch:Hide() row.choice:Hide() row.edit:Hide() row.icons:Hide()
	if row.buttons then ShowButtons(row, NONE, 24) end
	if row.cells then
		for i = 1, table.getn(row.cells) do row.cells[i]:Hide() end
	end
	row.line:Show()
	row:SetAlpha(1)
end

-- The name of a row: size, color and the room that its control needs at the right.
local function PlaceLabel(row, size, c, right)
	Size(row.label, size)
	SetColor(row.label, c)
	row.label:ClearAllPoints()
	row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
	row.label:SetPoint("RIGHT", row, "RIGHT", -right, 0)
	row.label:SetHeight(page.rowH)
end

-- A row of a table (opt.cells, opt.columns). Each text stays on one line; the tooltip has it in full.
local function ShowCells(row, opt)
	if not row.cells then row.cells = {} end
	for i = 1, table.getn(opt.cells) do
		local fs, col = row.cells[i], opt.columns[i]
		if not fs then
			fs = Text(row, GameFontHighlightSmall)
			Size(fs, 11)
			fs:SetHeight(13)
			row.cells[i] = fs
		end
		fs:SetWidth(col[2])
		fs:SetJustifyH(col[3])
		fs:SetPoint("LEFT", row, "LEFT", col[1], 0)
		fs:SetText(opt.cells[i])
		SetColor(fs, opt.head and COLOR.accent or opt.cells[i] == "-" and COLOR.muted or col[4])
		fs:Show()
	end
end

local function RenderRow(row, node)
	row.node = node
	HideControls(row)
	if not node then row:Hide() return end
	row:Show()
	row.tipTitle, row.tipText, row.hover, row.disabled = nil, nil, nil, nil
	if node.buttons then
		row.label:SetText("")
		local h = page.rowH - 2
		ShowButtons(row, node.buttons, h > 24 and 24 or h)
		return
	end
	local opt = node.opt
	local t = opt.type
	local name = NodeName(node)
	row.label:SetText(name)

	if t == "header" then
		PlaceLabel(row, 12, COLOR.accent, 10)
		row.label:ClearAllPoints()
		row.label:SetHeight(14)
		row.label:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 4)
		row.label:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 4)
		row.line:Hide()
		row.headline:Show()
		return
	elseif t == "description" then
		if opt.cells then
			row.label:SetText("")
			ShowCells(row, opt)
			if opt.head then
				row.line:Hide()
				row.headline:Show()
			elseif opt.desc then
				row.hover, row.tipTitle, row.tipText = true, name, opt.desc
			end
			return
		end
		PlaceLabel(row, 12, opt.color or COLOR.muted, 10)
		return
	end

	row.disabled = IsDisabled(node)
	row.hover = true
	row.tipTitle = name
	row.tipText = opt.desc
	if opt.usage then row.tipText = (opt.desc or "") .. "\n" .. opt.usage end
	if row.disabled then row:SetAlpha(0.4) end

	if t == "toggle" then
		PlaceLabel(row, 13, COLOR.text, 62)
		local sw = row.switch
		if NodeGet(node) then
			sw.on:Show() sw.knobOn:Show() sw.off:Hide() sw.knobOff:Hide()
		else
			sw.on:Hide() sw.knobOn:Hide() sw.off:Show() sw.knobOff:Show()
		end
		sw:Show()
	elseif t == "execute" then
		PlaceLabel(row, 13, COLOR.text, 98)
		row.button.text:SetText(opt.button)
		row.button.tipTitle, row.button.tipText = name, opt.desc
		PaintButton(row.button, opt.danger and "danger" or "accent")
		row.button:Show()
	elseif t == "range" then
		PlaceLabel(row, 13, COLOR.text, CONTROL_W + 18)
		local v = tonumber(NodeGet(node)) or opt.min or 0 -- GetCVar returns text (Plugins\Range.lua)
		row.lastValue = v
		C:UpdateSlider(row, v)
		row.slider:Show()
	elseif t == "color" then
		PlaceLabel(row, 13, COLOR.text, 62)
		local r, g, b = NodeGet(node)
		Solid(row.swatch.fill, r or 1, g or 1, b or 1, 1)
		row.swatch:Show()
	elseif t == "text" then
		PlaceLabel(row, 13, COLOR.text, CONTROL_W + 18)
		if opt.icons then
			row.icons.Paint()
			row.icons:Show()
		elseif type(opt.validate) == "table" then
			row.choice.text:SetText(ChoiceLabel(opt, NodeGet(node)))
			row.choice:Show()
		else
			local v = NodeGet(node)
			row.edit:SetText(v ~= nil and tostring(v) or "")
			row.edit:Show()
		end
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

-- The choice list shows every choice at once: in one column under its button, or above it when there is more room, and
-- in more columns when one is too long. An option with guiChoices has its own columns: lists of {value, name}, where an
-- entry without a name is a heading.
local CHOICE_H = 19

local function CreateChoiceButton()
	local b = CreateFrame("Button", nil, popup)
	b:SetHeight(CHOICE_H)
	b.hl = Tex(b, "BACKGROUND", COLOR.accent, 0.3)
	b.hl:SetAllPoints(b)
	b.text = Text(b, GameFontHighlightSmall)
	Size(b.text, 11)
	b.text:SetHeight(CHOICE_H)
	b.text:SetPoint("LEFT", b, "LEFT", 8, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
	b:SetScript("OnEnter", function() if not b.head then b.hl:Show() end end)
	b:SetScript("OnLeave", function() if not b.chosen then b.hl:Hide() end end)
	b:SetScript("OnClick", function()
		if b.head or not b.item or not popup.node then return end
		NodeSet(popup.node, b.item[1])
		ClosePopup()
		C:Refresh()
	end)
	return b
end

local function CreatePopup()
	popup = CreateFrame("Frame", "BigWigsK5ConfigPopup", UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:EnableMouse(true)
	popup:EnableMouseWheel(true)
	popup:SetScript("OnMouseWheel", function(a1, a2) C:Wheel(a2 or arg1) end)
	popup.bg = Tex(popup, "BACKGROUND", {0.09, 0.098, 0.133}, 1)
	popup.bg:SetAllPoints(popup)
	Border(popup, COLOR.accent, 1)
	popup.buttons = {}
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
	local value = NodeGet(node)
	local below = frame:GetTop() - anchor:GetBottom() + 2
	local above = frame:GetTop() - anchor:GetTop() - 2
	local columns = node.opt.guiChoices
	if not columns then
		local list = Choices(node.opt.validate)
		local n = table.getn(list)
		local fit = math.floor((HEIGHT - 8 - below) / CHOICE_H)
		if n > fit then fit = math.max(fit, math.floor((above - HEADER_H - 2) / CHOICE_H)) end
		local lines = math.ceil(n / math.ceil(n / fit))
		columns = {}
		for i = 1, n do
			local c = math.floor((i - 1) / lines) + 1
			if not columns[c] then columns[c] = {} end
			table.insert(columns[c], list[i])
		end
	end
	local count = table.getn(columns)
	local cell = count == 1 and CONTROL_W - 2 or math.min(CONTROL_W - 2, (CONTENT_W - 22) / count)
	local used, lines = 0, 0
	for c = 1, count do
		for i = 1, table.getn(columns[c]) do
			local item = columns[c][i]
			used = used + 1
			if i > lines then lines = i end
			local b = popup.buttons[used]
			if not b then
				b = CreateChoiceButton()
				popup.buttons[used] = b
			end
			b.item = item
			b.head = item[2] == nil
			b:SetWidth(cell)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", popup, "TOPLEFT", 1 + (c - 1) * cell, -1 - (i - 1) * CHOICE_H)
			b.text:SetText(item[2] or item[1])
			SetColor(b.text, b.head and COLOR.accent or COLOR.text)
			b.chosen = not b.head and item[1] == value
			if b.chosen then b.hl:Show() else b.hl:Hide() end
			b:Show()
		end
	end
	for i = used + 1, table.getn(popup.buttons) do popup.buttons[i]:Hide() end
	local h = lines * CHOICE_H + 2
	popup:SetWidth(count * cell + 2)
	popup:SetHeight(h)
	local y = below
	if y + h > HEIGHT - 6 then y = above - h end
	if y < 4 then y = 4 end
	popup:SetScale(frame:GetScale())
	popup:ClearAllPoints()
	popup:SetPoint("TOPRIGHT", frame, "TOPLEFT", anchor:GetRight() - frame:GetLeft(), -y)
	popup:Show()
end

----------------------------------------------------------------
--      Navigation rows
----------------------------------------------------------------

local NAV_TOP, NAV_SECTION_H, NAV_ROW_MAX = 7, 21, 24

local function CreateNavRow(parent)
	local b = CreateFrame("Button", nil, parent)
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints(b)
	Gradient(b.sel, "HORIZONTAL", COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.55, COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.06)
	b.bar = Tex(b, "ARTWORK", COLOR.accent)
	b.bar:SetWidth(3)
	b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.hl = Tex(b, "BACKGROUND", COLOR.hover)
	b.hl:SetAllPoints(b)
	b.hl:Hide()
	b.text = Text(b, GameFontHighlight)
	b:SetScript("OnEnter", function() if b.entry and b.entry.kind ~= "section" then b.hl:Show() end end)
	b:SetScript("OnLeave", function() b.hl:Hide() end)
	b:SetScript("OnClick", function()
		local e = b.entry
		if not e then return end
		if e.kind == "page" then
			C:ShowPage(e.id)
		elseif e.kind == "pluginpage" then
			C:ShowPluginPage(e.page)
		elseif e.kind == "node" then
			selected = e.id
			C:ShowNode(e.node)
		elseif e.kind == "side" then
			C:SetSide(e)
		end
	end)
	frame.hookDrag(b, true)
	return b
end

local function PaintNavRow(b, on)
	if on then
		SetColor(b.text, COLOR.white) b.sel:Show() b.bar:Show()
	else
		SetColor(b.text, COLOR.nav_text) b.sel:Hide() b.bar:Hide()
	end
end

-- Every entry is on screen: the rows share the height of the panel.
local function RenderNav()
	local n = table.getn(navEntries)
	local heads = 0
	for i = 1, n do
		if navEntries[i].kind == "section" then heads = heads + 1 end
	end
	local h = (HEIGHT - 2 - HEADER_H - NAV_TOP * 2 - heads * NAV_SECTION_H) / math.max(1, n - heads)
	if h > NAV_ROW_MAX then h = NAV_ROW_MAX end
	local y = NAV_TOP
	for i = 1, math.max(n, table.getn(navSlots)) do
		local b, e = navSlots[i], navEntries[i]
		if e and not b then
			b = CreateNavRow(frame.nav)
			navSlots[i] = b
		end
		b.entry = e
		if not e then
			b:Hide()
		else
			local section = e.kind == "section"
			local height = section and NAV_SECTION_H or h
			b:SetHeight(height)
			b:SetPoint("TOPLEFT", frame.nav, "TOPLEFT", 0, -y)
			b:SetPoint("TOPRIGHT", frame.nav, "TOPRIGHT", -1, -y)
			y = y + height
			b.text:ClearAllPoints()
			b.text:SetPoint("LEFT", b, "LEFT", section and 12 or 14 + (e.depth or 0) * 12, section and -1 or 0)
			b.text:SetText(e.label)
			Size(b.text, section and 11 or 12)
			PaintNavRow(b, e.id == selected)
			if section then SetColor(b.text, COLOR.muted) end
			b:Show()
		end
	end
end

----------------------------------------------------------------
--      Tabs, sample bars and page buttons
----------------------------------------------------------------

local function CreateTab(k)
	local b = CreateFrame("Button", nil, frame.content)
	b:SetHeight(TAB_H)
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints(b)
	-- VERTICAL: the first color is at the bottom
	Gradient(b.sel, "VERTICAL", COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.28, COLOR.accent[1], COLOR.accent[2], COLOR.accent[3], 0.05)
	b.bar = Tex(b, "ARTWORK", COLOR.accent)
	b.bar:SetHeight(2)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.bar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.text = Text(b, GameFontHighlight)
	b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
	b:SetScript("OnEnter", function() SetColor(b.text, COLOR.white) end)
	b:SetScript("OnLeave", function() if k ~= page.tab then SetColor(b.text, COLOR.tab_text) end end)
	b:SetScript("OnClick", function() C:SetTab(k) end)
	return b
end

local function RenderTabs()
	local n = table.getn(page.tabs)
	if n == 0 then frame.tabLine:Hide() else frame.tabLine:Show() end
	local y = TITLE_H + (page.stage and STAGE_H + 8 or 0)
	frame.tabLine:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -y - TAB_H + 1)
	frame.tabLine:SetPoint("TOPRIGHT", frame.content, "TOPRIGHT", 0, -y - TAB_H + 1)
	-- 14 beside each name, less when the tabs would be wider than the page
	local function Measure(size)
		local sum = 0
		for i = 1, n do
			local b = frame.tabs[i]
			Size(b.text, size)
			b.text:SetText(page.tabs[i].name)
			sum = sum + b.text:GetStringWidth()
		end
		return sum
	end
	for i = 1, n do
		if not frame.tabs[i] then frame.tabs[i] = CreateTab(i) end
	end
	local gap = 28
	local sum = Measure(12)
	if sum + n * gap > CONTENT_W then
		sum = Measure(11)
		gap = math.min(16, (CONTENT_W - sum) / n)
	end
	local x = 0
	for i = 1, math.max(n, table.getn(frame.tabs)) do
		local b = frame.tabs[i]
		if i <= n then
			local w = b.text:GetStringWidth() + gap
			b:SetWidth(w)
			b:SetPoint("TOPLEFT", frame.content, "TOPLEFT", x, -y)
			x = x + w
			if i == page.tab then
				b.sel:Show() b.bar:Show() SetColor(b.text, COLOR.white)
			else
				b.sel:Hide() b.bar:Hide() SetColor(b.text, COLOR.tab_text)
			end
			b:Show()
		else
			b:Hide()
		end
	end
end

function C:SetTab(k)
	ClosePopup()
	openTab[PageId(current)] = k
	page.no = 1
	C:Refresh()
end

-- Sample bars: name, time text, part that is left, time in seconds, and whether the bar is about to end (the last
-- color of the short bars).
local SAMPLES = {
	{"Long bar", "1:24", 0.80, 84},
	{"Short bar", "32.6", 0.55, 32.6},
	{"Short bar, almost done", "4.1", 0.14, 4.1, true},
}
local SAMPLE_W = 330

local function CreateSample(stage)
	local b = CreateFrame("Frame", nil, stage)
	b:SetWidth(SAMPLE_W)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(ICON)
	b.box = CreateFrame("Frame", nil, b)
	b.edge = Tex(b.box, "BACKGROUND", {0, 0, 0})
	b.edge:SetPoint("TOPLEFT", b.box, "TOPLEFT", -1, 1)
	b.edge:SetPoint("BOTTOMRIGHT", b.box, "BOTTOMRIGHT", 1, -1)
	b.bg = Tex(b.box, "BORDER", COLOR.bg)
	b.bg:SetAllPoints(b.box)
	b.fill = b.box:CreateTexture(nil, "ARTWORK")
	b.fill:SetPoint("TOPLEFT", b.box, "TOPLEFT", 0, 0)
	b.fill:SetPoint("BOTTOMLEFT", b.box, "BOTTOMLEFT", 0, 0)
	b.spark = Tex(b.box, "OVERLAY", COLOR.white, 0.8)
	b.spark:SetWidth(2)
	b.spark:SetPoint("TOPRIGHT", b.fill, "TOPRIGHT", 0, 0)
	b.spark:SetPoint("BOTTOMRIGHT", b.fill, "BOTTOMRIGHT", 0, 0)
	local top = CreateFrame("Frame", nil, b.box) -- the texts, above the fill
	top:SetAllPoints(b)
	b.name = Text(top, GameFontHighlight)
	b.time = Text(top, GameFontHighlight)
	return b
end

local function SampleFont(fs, look, size, r, g, b)
	if look.outline then fs:SetFont(look.font, size, look.outline) else fs:SetFont(look.font, size) end
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 1)
	fs:SetTextColor(r, g, b)
	fs:ClearAllPoints()
end

-- Draws the three sample bars with the current bar settings. The sizes stop where three bars fill the strip.
function C:UpdateStage()
	if not frame or not page.stage or not BigWigsBars then return end
	local paint = AceLibrary("PaintChips-2.0")
	local look = BigWigsBars:GetLook()
	local colors = BigWigsColors.db.profile
	local h = math.min(30, look.height)
	local gap = math.min(look.spacing, (STAGE_H - 6 - 3 * h) / 2)
	local size = math.min(18, look.fontSize)
	local _, tr, tg, tb = paint:GetRGBPercent(colors.txtc or "white")
	local _, br, bg, bb = paint:GetRGBPercent(colors.bgc or "")
	local y = (STAGE_H - 3 * h - 2 * gap) / 2
	for i = 1, 3 do
		local b, s = frame.stage.samples[i], SAMPLES[i]
		b:SetHeight(h)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", frame.stage, "TOPLEFT", 14, -y)
		y = y + h + gap
		local side = look.iconSide
		local left, right = 1, -1
		b.icon:ClearAllPoints()
		b.icon:SetWidth(h) b.icon:SetHeight(h)
		if side == "Hidden" then
			b.icon:Hide()
		else
			b.icon:Show()
			if side == "Right" then
				b.icon:SetPoint("RIGHT", b, "RIGHT", 0, 0)
				right = -h - 4
			else
				b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
				left = h + 4
			end
		end
		b.box:ClearAllPoints()
		b.box:SetPoint("TOPLEFT", b, "TOPLEFT", left, look.slim and look.slim - h or -1)
		b.box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", right, 1)
		if br then
			Solid(b.bg, br, bg, bb, colors.bga or 1)
		else
			Solid(b.bg, look.bg[1], look.bg[2], look.bg[3], look.bg[4])
		end
		local part = look.reverse and 1 - s[3] or s[3]
		b.fill:SetTexture(look.texture)
		b.fill:SetTexCoord(0, part, 0, 1)
		b.fill:SetWidth((SAMPLE_W - left + right) * part)
		local c1, c2, c3, c4 = BigWigsColors:BarColor(s[4])
		local _, r, g, bl = paint:GetRGBPercent(s[5] and (c4 or c3 or c2) or c1)
		b.fill:SetVertexColor(r or 1, g or 1, bl or 1, 1)
		if look.spark then b.spark:Show() else b.spark:Hide() end
		SampleFont(b.name, look, size, tr or 1, tg or 1, tb or 1)
		SampleFont(b.time, look, size, tr or 1, tg or 1, tb or 1)
		b.name:SetText(s[1])
		b.time:SetText(s[2])
		local up = look.slim and (look.slim + 1) / 2 or 0 -- Slim: the text stands above the bar
		b.name:SetPoint("LEFT", b, "LEFT", left + 6, up)
		if look.iconTime and side ~= "Hidden" then
			b.time:SetPoint("CENTER", b.icon, "CENTER", 0, 0)
		else
			b.time:SetPoint("RIGHT", b, "RIGHT", right - 6, up)
		end
	end
end

-- The buttons beside the sample bars, one under the other.
local function RenderStage()
	if not page.stage then frame.stage:Hide() return end
	frame.stage:Show()
	ShowButtons(frame.stage, page.acts, 24)
	local n = table.getn(page.acts)
	for i = 1, n do
		local b = frame.stage.buttons[i]
		b:SetWidth(158)
		b:ClearAllPoints()
		b:SetPoint("LEFT", frame.stage, "LEFT", 374, ((n + 1) / 2 - i) * 32)
	end
	C:UpdateStage()
end

-- The list beside the rows (page.side), in the look of the menu.
local function RenderSide()
	local n = table.getn(page.side)
	local slots = frame.side
	if n == 0 then frame.sideLine:Hide() else frame.sideLine:Show() end
	frame.sideLine:SetPoint("TOPLEFT", frame.content, "TOPLEFT", SIDE_W, -page.top)
	local h = n > 0 and math.min(NAV_ROW_MAX, (CONTENT_H - page.top) / n) or 0
	for i = 1, math.max(n, table.getn(slots)) do
		local b, e = slots[i], page.side[i]
		if e and not b then
			b = CreateNavRow(frame.content)
			b:SetWidth(SIDE_W)
			b.text:SetPoint("LEFT", b, "LEFT", 10, 0)
			b.text:SetWidth(SIDE_W - 14)
			b.text:SetHeight(14)
			Size(b.text, 12)
			slots[i] = b
		end
		b.entry = e
		if e then
			e.kind = "side"
			b:SetHeight(h)
			b:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -page.top - (i - 1) * h)
			b.text:SetText(e.label)
			PaintNavRow(b, e.on)
			b:Show()
		else
			b:Hide()
		end
	end
end

function C:SetSide(e)
	ClosePopup()
	page.no = 1
	if e.node then
		C:ShowNode(e.node)
	else
		openSide[page.sideId] = e.no
		C:Refresh()
	end
end

local function RenderPager()
	local f = frame.pager
	if page.count < 2 then f:Hide() return end
	f:Show()
	f:SetWidth(CONTENT_W - page.x)
	f:SetPoint("TOPLEFT", frame.content, "TOPLEFT", page.x, -page.top - (page.perPage + (page.head and 1 or 0)) * page.rowH)
	f.text:SetText("Page " .. page.no .. " of " .. page.count)
	f.prev.text:SetText(page.newest and "Newer" or "Previous")
	f.next.text:SetText(page.newest and "Older" or "Next")
	SetButtonEnabled(f.prev, page.no > 1)
	SetButtonEnabled(f.next, page.no < page.count)
	ShowButtons(f, page.foot, 24)
end

local function RenderRows()
	local first = (page.no - 1) * page.perPage
	local top = page.head and 1 or 0
	for i = 1, MAX_ROWS do
		local row = rowSlots[i]
		row:SetHeight(page.rowH)
		row:SetWidth(CONTENT_W - page.x)
		row:SetPoint("TOPLEFT", frame.content, "TOPLEFT", page.x, -page.top - (i - 1) * page.rowH)
		if i <= top then
			RenderRow(row, page.head)
		else
			RenderRow(row, i - top <= page.perPage and rows[first + i - top] or nil)
		end
	end
	RenderStage()
	RenderTabs()
	RenderSide()
	RenderPager()
end

-- Mouse wheel over the window: with Ctrl the window size, otherwise another page of a long list (scroll).
function C:Wheel(delta, scroll)
	if IsControlKeyDown() then
		C:Zoom(delta)
	elseif scroll then
		C:ScrollRows(delta)
	end
end

-- Mouse wheel or the page buttons: another page of a long list.
function C:ScrollRows(delta)
	if not delta then return end
	local no = page.no - delta
	if no < 1 or no > page.count or no == page.no then return end
	page.no = no
	ClosePopup()
	RenderRows()
end

----------------------------------------------------------------
--      Pages
----------------------------------------------------------------

-- Shows a page. A raid opens on the boss that was open last, or on its first boss.
function C:ShowNode(node)
	ClosePopup()
	special = nil
	local bosses = RaidBosses(node)
	if bosses then
		local open = bosses[1]
		for i = 1, table.getn(bosses) do
			if bosses[i].key == openSide[node.path] then open = bosses[i] end
		end
		node = open
	end
	if current ~= node then page.no = 1 end
	current = node
	BuildNav()
	rows = PageRows(node)
	frame.profilePanel:Hide()
	if page.side[1] and page.side[1].node then
		openSide[node.parent.path] = node.key
		frame.pageTitle:SetText(NodeName(node.parent))
	else
		frame.pageTitle:SetText(NodeName(node))
	end
	RenderNav()
	RenderRows()
end

-- Shows a merged plugin page (PLUGIN_PAGES) and selects its nav row. The page can also be opened from outside the nav
-- (right-click on the threat panel).
function C:ShowPluginPage(id)
	local node = PluginPageNode(id)
	if not node then return end
	selected = "pluginpage-" .. id
	C:ShowNode(node)
end

local function SpecialNode(id)
	local node = MakeNode(id == "timers" and TimerOptions() or GeneralOptions(), id, nil)
	node.isSpecial = id
	return node
end

local function RenderProfiles()
	rows = ProfileRows()
	local n = table.getn(rows)
	page.tabs, page.acts, page.foot, page.side, page.x, page.stage, page.head = {}, {}, {}, {}, 0, nil, nil
	page.top, page.rowH, page.perPage, page.no, page.count = TITLE_H, PROFILE_ROW_H, n, 1, 1
	RenderRows()
	frame.profilePanel:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -TITLE_H - n * PROFILE_ROW_H)
end

function C:ShowPage(id)
	selected = id
	page.no = 1
	if id == "profiles" then
		ClosePopup()
		special = "profiles"
		current = nil
		BuildNav()
		frame.pageTitle:SetText("Profiles")
		RenderProfiles()
		frame.profilePanel:Show()
		if BigWigsK5Profiles then BigWigsK5Profiles:Attach(frame.profilePanel) end
		RenderNav()
		return
	end
	C:ShowNode(SpecialNode(id))
end

function C:Refresh()
	if not frame or not frame:IsShown() then return end
	if special == "profiles" then
		RenderProfiles()
	elseif current then
		if current.isSpecial then current = SpecialNode(current.isSpecial) end
		rows = PageRows(current)
		RenderRows()
	end
	BuildNav()
	RenderNav()
	C:UpdateDemoButton()
end

----------------------------------------------------------------
--      Window
----------------------------------------------------------------

local function SavePosition()
	local p = Profile()
	p.configX = frame:GetLeft()
	p.configY = frame:GetTop()
	if p.configScale then p.configScale = frame:GetScale() end
end

-- The largest window scale that still fits on the screen.
local function MaxZoom()
	return math.min(C.SCALE_MAX, UIParent:GetWidth() / WIDTH, UIParent:GetHeight() / HEIGHT)
end

-- Puts the top left corner of the window at left, top (in the window's own scale), moved so the whole window is on screen.
local function PlaceInside(left, top)
	local s = frame:GetScale()
	left = math.max(0, math.min(left, UIParent:GetWidth() / s - WIDTH))
	top = math.min(UIParent:GetHeight() / s, math.max(top, HEIGHT))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

-- configX and configY are in the scale the window had when they were saved (configScale).
local function RestorePosition()
	local p = Profile()
	local saved = p.configScale or 1
	local scale = saved
	if p.configScale then scale = math.min(saved, MaxZoom()) end
	frame:SetScale(scale)
	if p.configX and p.configY and scale < saved - 0.001 then
		PlaceInside(p.configX * saved / scale, p.configY * saved / scale)
		return
	end
	frame:ClearAllPoints()
	if p.configX and p.configY then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.configX, p.configY)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

-- Ctrl + mouse wheel: 5 percent a step, from 50 percent up to 200 percent or the size of the screen. The spot under
-- the cursor stays under the cursor, so the wheel keeps reaching the window while it gets smaller.
function C:Zoom(delta)
	if not delta or delta == 0 or frame.dragging then return end
	local old = frame:GetScale()
	local new = math.floor((old + (delta > 0 and C.SCALE_STEP or -C.SCALE_STEP)) * 100 + 0.5) / 100
	new = math.min(math.max(new, C.SCALE_MIN), MaxZoom())
	if math.abs(new - old) < 0.001 then return end
	local cx, cy = GetCursorPosition()
	local us = UIParent:GetEffectiveScale()
	cx, cy = cx / us, cy / us
	local dx, dy = cx / old - frame:GetLeft(), cy / old - frame:GetTop()
	frame:SetScale(new)
	if popup then popup:SetScale(new) end
	PlaceInside(cx / new - dx, cy / new - dy)
	Profile().configScale = new
	SavePosition()
end

function C:UpdateDemoButton()
	if not frame then return end
	local on = BigWigsK5Demo and BigWigsK5Demo:IsRunning()
	local b = frame.demo
	if on then
		PaintButton(b, "on")
		b.text:SetText("Stop config mode")
		b.glow:Show()
	else
		PaintButton(b, nil)
		b.text:SetText("Start config mode")
		b.glow:Hide()
	end
end

-- The page at the right of the nav: title, sample bars, tabs, side list, rows, page buttons and the profiles panel.
local function CreateContent(nav)
	local content = CreateFrame("Frame", nil, frame)
	content:SetWidth(CONTENT_W) content:SetHeight(CONTENT_H)
	content:SetPoint("TOPLEFT", nav, "TOPRIGHT", PAD, 0)
	content:EnableMouseWheel(true)
	content:SetScript("OnMouseWheel", function(a1, a2) C:Wheel(a2 or arg1, true) end)
	frame.hookDrag(content)
	frame.content = content

	frame.pageTitle = Text(content, GameFontNormalLarge)
	Size(frame.pageTitle, 22)
	frame.pageTitle:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -14)
	SetColor(frame.pageTitle, COLOR.white)

	-- sample bars
	local stage = CreateFrame("Frame", nil, content)
	stage:SetHeight(STAGE_H)
	stage:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -TITLE_H)
	stage:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -TITLE_H)
	local bg = stage:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(stage)
	Gradient(bg, "HORIZONTAL", 0.063, 0.125, 0.169, 1, 0.110, 0.063, 0.153, 1)
	local top = Tex(stage, "BORDER", COLOR.white, 0.08)
	top:SetHeight(1)
	top:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
	top:SetPoint("TOPRIGHT", stage, "TOPRIGHT", 0, 0)
	local bottom = Tex(stage, "BORDER", COLOR.white, 0.08)
	bottom:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT", stage, "BOTTOMLEFT", 0, 0)
	bottom:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", 0, 0)
	stage.samples = {}
	for i = 1, 3 do stage.samples[i] = CreateSample(stage) end
	frame.stage = stage

	frame.tabs = {}
	frame.tabLine = Tex(content, "BORDER", COLOR.white, 0.14)
	frame.tabLine:SetHeight(1)
	frame.side = {}
	frame.sideLine = Tex(content, "BORDER", COLOR.white, 0.08)
	frame.sideLine:SetWidth(1)
	frame.sideLine:SetPoint("BOTTOM", content, "BOTTOM", 0, 0)

	for i = 1, MAX_ROWS do
		local row = CreateRow(content, i)
		row:SetWidth(CONTENT_W)
		frame.hookDrag(row, true)
		rowSlots[i] = row
	end

	-- page buttons under a list that is longer than the page
	local pager = CreateFrame("Frame", nil, content)
	pager:SetWidth(CONTENT_W) pager:SetHeight(PAGER_H)
	pager.next = WindowButton(pager, 70, 24, "")
	pager.next:SetPoint("RIGHT", pager, "RIGHT", 0, 0)
	pager.next:SetScript("OnClick", function() C:ScrollRows(-1) end)
	pager.prev = WindowButton(pager, 70, 24, "")
	pager.prev:SetPoint("RIGHT", pager.next, "LEFT", -8, 0)
	pager.prev:SetScript("OnClick", function() C:ScrollRows(1) end)
	pager.text = Text(pager, GameFontHighlightSmall)
	Size(pager.text, 11)
	pager.text:SetPoint("RIGHT", pager.prev, "LEFT", -10, 0)
	SetColor(pager.text, COLOR.muted)
	frame.pager = pager

	-- profiles panel (filled by Gui\Profiles.lua)
	local pp = CreateFrame("Frame", nil, content)
	pp:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -TITLE_H)
	pp:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)
	pp:Hide()
	frame.hookDrag(pp)
	frame.profilePanel = pp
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
	frame:SetScript("OnMouseWheel", function(a1, a2) C:Wheel(a2 or arg1) end)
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
		ClosePopup()
		local s = frame:GetEffectiveScale()
		local cx, cy = GetCursorPosition()
		dragX, dragY = frame:GetLeft() - cx / s, frame:GetTop() - cy / s
		dragCX, dragCY = cx, cy
		dragWait = slop
		dragMoved = nil
		frame.dragging = true
		header:SetScript("OnUpdate", DragUpdate)
	end
	-- dragMoved stays set until the next press, so a dragged row skips its click whether
	-- the client fires OnClick before or after OnMouseUp.
	local function DragStop()
		if not dragX then return end
		frame.dragging = nil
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
	icon:SetWidth(40) icon:SetHeight(40)
	icon:SetPoint("LEFT", header, "LEFT", 12, 1)

	local title = Text(header, GameFontNormalLarge)
	Size(title, 19)
	title:SetPoint("LEFT", icon, "RIGHT", 12, 0)
	title:SetText("BIG WIGS |cff4daeffK5|r")
	SetColor(title, COLOR.white)
	-- version number from the .toc file, and whether it is outdated (C:UpdateVersion)
	frame.version = Text(header, GameFontHighlightSmall)
	Size(frame.version, 11)
	frame.version:SetPoint("LEFT", title, "RIGHT", 12, -2)
	SetColor(frame.version, COLOR.muted)

	local close = WindowButton(header, 28, 28, "X")
	close:SetPoint("RIGHT", header, "RIGHT", -12, 1)
	close.tipTitle = "Close"
	close:SetScript("OnClick", function() frame:Hide() end)

	local demo = WindowButton(header, 140, 28, "Start config mode")
	demo:SetPoint("RIGHT", close, "LEFT", -10, 0)
	demo.tipTitle = "Config mode"
	demo.tipText = "Shows every anchor and keeps every test bar on screen, with test messages, the warning sign, the proximity frame and sounds in a loop. Drag the anchors to move them and scroll the mouse wheel over an anchor to scale that section (Shift for 1 percent steps, Ctrl for its opacity); positions, scales and opacities are saved. Nothing is sent to the raid."
	demo.glow = demo:CreateTexture(nil, "BACKGROUND")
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
	frame.hookDrag = function(f, clickable) HookDrag(f, clickable and DRAG_SLOP or nil) end
	local nav = CreateFrame("Frame", nil, frame)
	nav:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
	nav:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
	nav:SetWidth(NAV_W)
	HookDrag(nav)
	local navbg = Tex(nav, "BACKGROUND", COLOR.nav)
	navbg:SetAllPoints(nav)
	local navline = Tex(nav, "BORDER", COLOR.line, 0.08)
	navline:SetWidth(1)
	navline:SetPoint("TOPRIGHT", nav, "TOPRIGHT", 0, 0)
	navline:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, 0)
	frame.nav = nav

	CreateContent(nav)

	frame:SetScript("OnHide", function()
		ClosePopup()
		HideTip()
	end)

	table.insert(UISpecialFrames, "BigWigsK5ConfigFrame")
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
	elseif version then
		text = text .. "   Not compared yet"
	end
	frame.version:SetText(text)
end

function C:Open()
	if not frame then CreateWindow() end
	RestorePosition()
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
