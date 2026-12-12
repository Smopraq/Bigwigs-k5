-- Bigwigs-k5 shared 1.12.1 / 1.14.2 support.
-- Patterns taken from Necrolooticon Compatibility.lua. Never replaces Blizzard globals.
BigWigsK5Compat = {}
local Compat = BigWigsK5Compat
local clientVersion = type(GetBuildInfo) == "function" and GetBuildInfo() or "unknown"
Compat.clientVersion = clientVersion
Compat.isVanilla = string.find(clientVersion, "^1%.12%.") ~= nil
Compat.hasCombatLog = type(CombatLogGetCurrentEventInfo) == "function"

local function asBoolean(value)
	return value == true or value == 1
end

function Compat:IsInRaid()
	if self.isVanilla then
		return type(GetNumRaidMembers) == "function" and GetNumRaidMembers() > 0 or false
	end
	return type(IsInRaid) == "function" and asBoolean(IsInRaid()) or false
end

-- Replaces GetNumRaidMembers(): number of raid members, 0 when not in a raid.
function Compat:GetRaidCount()
	if self.isVanilla then
		return type(GetNumRaidMembers) == "function" and GetNumRaidMembers() or 0
	end
	if not self:IsInRaid() then return 0 end
	return type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
end

-- Replaces GetNumPartyMembers(): number of other party members.
function Compat:GetPartyCount()
	if self.isVanilla then
		return type(GetNumPartyMembers) == "function" and GetNumPartyMembers() or 0
	end
	return type(GetNumSubgroupMembers) == "function" and GetNumSubgroupMembers() or 0
end

function Compat:SendAddonMessage(prefix, payload, channel, target)
	if self.isVanilla then
		-- 1.12.1 has no whispered addon messages.
		if channel == "WHISPER" then return nil end
		if type(SendAddonMessage) == "function" then
			-- 1.12 chat parser treats a bare pipe as a chat escape.
			local escapedPayload = type(payload) == "string" and string.gsub(payload, "|", "||") or payload
			return SendAddonMessage(prefix, escapedPayload, channel, target)
		end
		return nil
	end
	if C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
		return C_ChatInfo.SendAddonMessage(prefix, payload, channel, target)
	end
	return nil
end

function Compat:RegisterAddonPrefix(prefix)
	if self.isVanilla then return end
	if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
		return C_ChatInfo.RegisterAddonMessagePrefix(prefix)
	end
end

-- Replaces (IsRaidLeader() or IsRaidOfficer()). 1.14.2 has no IsRaidLeader/IsRaidOfficer;
-- it uses UnitIsGroupLeader/UnitIsGroupAssistant (1.14.2 chatframe.lua:2213).
function Compat:IsRaidLeaderOrOfficer()
	if self.isVanilla then
		return IsRaidLeader() or IsRaidOfficer()
	end
	return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

-- Replaces TargetByName(name, true). Does nothing on 1.14.2: the game blocks addon targeting there
-- (in-game checks 2026-12-09), and L decided no bar click action on 1.14.2 (2026-12-09).
function Compat:TargetByName(name)
	if self.isVanilla then
		return TargetByName(name, true)
	end
end

-- Replaces PlaySound("RaidWarning"). 1.14.2 plays by sound kit: raidwarning.lua:121 PlaySound(SOUNDKIT.RAID_WARNING),
-- constant in interface_vanilla\sharedxml\soundkitconstants.lua:90 (RAID_WARNING = 8959).
function Compat:PlayRaidWarningSound()
	if self.isVanilla then
		return PlaySound("RaidWarning")
	end
	return PlaySound(SOUNDKIT.RAID_WARNING)
end

-- Aura icon on both clients. 1.12 UnitBuff/UnitDebuff return texture, count (BuffFrame.lua:279);
-- 1.14.2 returns name, icon, count (interface_vanilla\framexml\targetframe.lua:440). Returns icon, count.
function Compat:AuraIcon(unit, index, harmful)
	if self.isVanilla then
		if harmful then return UnitDebuff(unit, index) end
		return UnitBuff(unit, index)
	end
	local name, icon, count
	if harmful then
		name, icon, count = UnitDebuff(unit, index)
	else
		name, icon, count = UnitBuff(unit, index)
	end
	return icon, count
end

-- True when an aura icon (from AuraIcon) is the icon file at path. 1.12: plain comparison as before.
-- 1.14.2 returns the aura icon as a file ID number, and a texture set from a path reports its file ID
-- (in-game check 2026-12-09: UnitBuff icon 135991; INV_Misc_QuestionMark path gave GetTextureFileID 134400).
-- So both values go through one texture (buffframe.lua:203 passes the aura icon to SetTexture)
-- and are compared by file ID (Texture:GetTextureFileID, sharedxml\textureutil.lua:12).
local iconTexture
function Compat:SameIcon(icon, path)
	if icon == nil or path == nil then return false end
	if icon == path then return true end
	if self.isVanilla then return false end
	if type(icon) == "string" and type(path) == "string" then
		return string.lower(icon) == string.lower(path)
	end
	if not iconTexture then iconTexture = UIParent:CreateTexture(nil, "BACKGROUND") end
	iconTexture:SetTexture(icon)
	local idA, pathA = iconTexture:GetTextureFileID(), iconTexture:GetTextureFilePath()
	iconTexture:SetTexture(path)
	local idB, pathB = iconTexture:GetTextureFileID(), iconTexture:GetTextureFilePath()
	iconTexture:SetTexture(nil)
	if idA and idB then return idA == idB end
	if pathA and pathB then return string.lower(pathA) == string.lower(pathB) end
	return false
end

-- 1.14.2 only receives addon messages for registered prefixes.
Compat:RegisterAddonPrefix("BigWigs")
