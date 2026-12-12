-- Bigwigs-k5 settings import and export (Profiles page of the options window).
-- Export: every setting of the current profile that differs from its default, for the core and every
-- plugin and boss module (AceDB-2.0 namespaces of BigWigsK5DB), written as one text string.
-- Import: a pasted string is read by the parser below. It only builds plain tables of booleans, numbers
-- and strings and never runs code. The settings are written into the profile, then the UI reloads so
-- AceDB fills in the defaults again (AceDB-2.0.lua:402-405 inheritDefaults on load).
-- Lua 5.0 syntax only.

BigWigsK5Profiles = {}
local P = BigWigsK5Profiles

local HEADER = "BWK5!1!"
local MAX_DEPTH = 20

----------------------------------------------------------------
--      Settings difference
----------------------------------------------------------------

-- Copy of t without the values equal to defaults (same rules as AceDB-2.0.lua:890 cleanDefaults).
local function Diff(t, defaults)
	if type(t) ~= "table" then return nil end
	local out = {}
	local any = false
	local star = defaults and defaults["*"]
	for k, v in pairs(t) do
		local kt = type(k)
		if kt == "string" or kt == "number" or kt == "boolean" then
			local d = defaults and defaults[k]
			if d == nil then d = star end
			local vt = type(v)
			if vt == "table" then
				local sub = Diff(v, type(d) == "table" and d or nil)
				if sub then out[k] = sub any = true end
			elseif vt == "string" or vt == "number" or vt == "boolean" then
				if v ~= d then out[k] = v any = true end
			end
		end
	end
	if any then return out end
	return nil
end

local function Defaults(db)
	local d = rawget(db, "defaults")
	return type(d) == "table" and d.profile or nil
end

----------------------------------------------------------------
--      Text format
----------------------------------------------------------------
-- T = true, F = false, N<number>; = number, S<text>; = string, { key value ... } = table.
-- Strings keep only letters, digits, _ . and -; every other byte is written as ~XX (hex), so the
-- result has no spaces, line breaks, pipes or ! and survives copy and paste.

local function Escape(s)
	return (string.gsub(s, "([^%w_%.%-])", function(ch) return string.format("~%02X", string.byte(ch)) end))
end

local function Unescape(s)
	return (string.gsub(s, "~(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function Write(v, out, depth)
	local t = type(v)
	if t == "boolean" then
		table.insert(out, v and "T" or "F")
	elseif t == "number" then
		table.insert(out, "N" .. tostring(v) .. ";")
	elseif t == "string" then
		table.insert(out, "S" .. Escape(v) .. ";")
	elseif t == "table" and depth < MAX_DEPTH then
		table.insert(out, "{")
		for k, val in pairs(v) do
			local kt, vt = type(k), type(val)
			if (kt == "string" or kt == "number" or kt == "boolean") and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
				Write(k, out, depth + 1)
				Write(val, out, depth + 1)
			end
		end
		table.insert(out, "}")
	else
		table.insert(out, "F")
	end
end

local function Parse(s, pos, depth)
	if depth > MAX_DEPTH then return nil, nil end
	local c = string.sub(s, pos, pos)
	if c == "T" then return true, pos + 1 end
	if c == "F" then return false, pos + 1 end
	if c == "N" or c == "S" then
		local e = string.find(s, ";", pos + 1, true)
		if not e then return nil, nil end
		local body = string.sub(s, pos + 1, e - 1)
		if c == "N" then
			local n = tonumber(body)
			if n == nil then return nil, nil end
			return n, e + 1
		end
		return Unescape(body), e + 1
	end
	if c == "{" then
		local t = {}
		pos = pos + 1
		while true do
			if pos > string.len(s) then return nil, nil end
			if string.sub(s, pos, pos) == "}" then return t, pos + 1 end
			local k, v
			k, pos = Parse(s, pos, depth + 1)
			if pos == nil or k == nil then return nil, nil end
			v, pos = Parse(s, pos, depth + 1)
			if pos == nil or v == nil then return nil, nil end
			t[k] = v
		end
	end
	return nil, nil
end

-- Adler-32 style checksum, without the % operator (not in Lua 5.0).
local function Checksum(s)
	local a, b = 1, 0
	for i = 1, string.len(s) do
		a = a + string.byte(s, i)
		if a >= 65521 then a = a - 65521 end
		b = b + a
		while b >= 65521 do b = b - 65521 end
	end
	return string.format("%04x%04x", b, a)
end

----------------------------------------------------------------
--      Export and import
----------------------------------------------------------------

function P:Export()
	local data = {mods = {}}
	local count = 0
	if BigWigs.db and BigWigs.db.profile then
		data.core = Diff(BigWigs.db.profile, Defaults(BigWigs.db))
	end
	for name, module in BigWigs:IterateModules() do
		if type(module.db) == "table" and module.db.profile then
			local d = Diff(module.db.profile, Defaults(module.db))
			if d then
				data.mods[name] = d
				count = count + 1
			end
		end
	end
	local out = {}
	Write(data, out, 0)
	local payload = table.concat(out)
	return HEADER .. payload .. "!" .. Checksum(payload), count
end

-- Returns the data table, or nil and a reason.
function P:Decode(text)
	if type(text) ~= "string" then return nil, "Nothing to import." end
	text = string.gsub(text, "%s", "")
	if string.sub(text, 1, string.len(HEADER)) ~= HEADER then
		return nil, "This is not a Bigwigs-k5 settings string."
	end
	local body = string.sub(text, string.len(HEADER) + 1)
	local _, _, payload, sum = string.find(body, "^(.*)!(%x%x%x%x%x%x%x%x)$")
	if not payload then return nil, "The string is incomplete." end
	if Checksum(payload) ~= sum then return nil, "The string is damaged (checksum does not match). Copy it again." end
	local data, pos = Parse(payload, 1, 0)
	if type(data) ~= "table" or pos ~= string.len(payload) + 1 then
		return nil, "The string could not be read."
	end
	return data
end

local function Replace(target, values)
	for k in pairs(target) do target[k] = nil end
	if type(values) == "table" then
		for k, v in pairs(values) do target[k] = v end
	end
end

-- Writes the settings and reloads the UI. Returns nil and a reason when the string is not valid.
function P:Import(text)
	local data, err = self:Decode(text)
	if not data then return nil, err end
	if BigWigsK5Demo and BigWigsK5Demo:IsRunning() then BigWigsK5Demo:Stop() end
	if BigWigs.db and BigWigs.db.profile then
		Replace(BigWigs.db.profile, data.core)
	end
	local mods = type(data.mods) == "table" and data.mods or {}
	for name, module in BigWigs:IterateModules() do
		if type(module.db) == "table" and module.db.profile then
			Replace(module.db.profile, mods[name])
		end
	end
	ReloadUI()
	return true
end

----------------------------------------------------------------
--      Profiles page
----------------------------------------------------------------

local panel, status

local function SetStatus(text, good)
	status:SetText(text or "")
	if good then
		status:SetTextColor(0.45, 0.9, 0.55)
	else
		status:SetTextColor(1, 0.45, 0.45)
	end
end

local function Button(parent, w, label, accent)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w)
	b:SetHeight(26)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(b)
	if bg.SetColorTexture then
		if accent then bg:SetColorTexture(0.17, 0.37, 0.55, 1) else bg:SetColorTexture(0.11, 0.12, 0.15, 1) end
	else
		if accent then bg:SetTexture(0.17, 0.37, 0.55, 1) else bg:SetTexture(0.11, 0.12, 0.15, 1) end
	end
	local hl = b:CreateTexture(nil, "ARTWORK")
	hl:SetAllPoints(b)
	if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.08) else hl:SetTexture(1, 1, 1, 0.08) end
	hl:Hide()
	local t = b:CreateFontString(nil, "OVERLAY")
	t:SetFontObject(GameFontHighlightSmall)
	t:SetAllPoints(b)
	t:SetText(label)
	b:SetScript("OnEnter", function() hl:Show() end)
	b:SetScript("OnLeave", function() hl:Hide() end)
	return b
end

function P:Attach(parent)
	if panel then return end
	panel = parent
	local scroll = BigWigsK5ProfileScroll
	local edit = BigWigsK5ProfileEditBox

	local info = panel:CreateFontString(nil, "OVERLAY")
	info:SetFontObject(GameFontHighlightSmall)
	info:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -2)
	info:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
	info:SetJustifyH("LEFT")
	info:SetText("Export: press Export, then Ctrl+C to copy the selected text.\nImport: click the box, paste with Ctrl+V, then press Import and reload.")
	info:SetTextColor(0.62, 0.65, 0.72)

	local export = Button(panel, 120, "Export", true)
	export:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -40)
	local import = Button(panel, 150, "Import and reload", true)
	import:SetPoint("LEFT", export, "RIGHT", 10, 0)
	local clear = Button(panel, 80, "Clear")
	clear:SetPoint("LEFT", import, "RIGHT", 10, 0)

	status = panel:CreateFontString(nil, "OVERLAY")
	status:SetFontObject(GameFontHighlightSmall)
	status:SetPoint("TOPLEFT", export, "BOTTOMLEFT", 0, -8)
	status:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
	status:SetJustifyH("LEFT")

	local box = CreateFrame("Frame", nil, panel)
	box:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -100)
	box:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 4)
	local bbg = box:CreateTexture(nil, "BACKGROUND")
	bbg:SetAllPoints(box)
	if bbg.SetColorTexture then bbg:SetColorTexture(0.03, 0.035, 0.05, 1) else bbg:SetTexture(0.03, 0.035, 0.05, 1) end

	scroll:SetParent(box)
	scroll:ClearAllPoints()
	scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -28, 8)
	scroll:Show()
	BigWigsK5Config.FlatScrollBar("BigWigsK5ProfileScroll")
	-- Fixed width: the content area is 800 - 220 - 2 * 16 wide (Gui\ConfigWindow.lua WIDTH, NAV_W, PAD).
	edit:SetWidth(500)
	edit:SetScript("OnEscapePressed", function() edit:ClearFocus() end)
	edit:SetScript("OnTextChanged", function()
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
	end)
	box:EnableMouse(true)
	box:SetScript("OnMouseUp", function() edit:SetFocus() end)

	export:SetScript("OnClick", function()
		local text, count = P:Export()
		edit:SetText(text)
		if string.len(edit:GetText()) ~= string.len(text) then
			SetStatus("The text box could not hold the whole string (" .. string.len(text) .. " characters).", false)
			return
		end
		edit:SetFocus()
		edit:HighlightText()
		SetStatus("Exported the core settings and " .. count .. " plugins and boss modules (" .. string.len(text) .. " characters). Press Ctrl+C to copy.", true)
	end)
	import:SetScript("OnClick", function()
		local ok, err = P:Import(edit:GetText())
		if not ok then SetStatus(err, false) end
	end)
	clear:SetScript("OnClick", function()
		edit:SetText("")
		SetStatus("", true)
	end)
end
