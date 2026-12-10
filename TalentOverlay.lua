local ADDON, ns = ...

-- The talent build drawn on the game's own talent window: on each talent's
-- icon, the level(s) the build puts its next points there, and a highlight
-- on the next pick. Talents the build doesn't take get nothing; points
-- outside the build are marked "off".
--
-- Forever's talent window is its own layout, so its icons are found two
-- ways: the talent node a button says it shows (modern talent buttons), or
-- failing that the talent's icon artwork. /rb talents probe reports what
-- was found. Goes with the talent reminder (/rb talents).

local O = {}
ns.TalentOverlay = O
local T = ns.Talents

local marks = {}    -- button -> our overlay frame
O.last = {}         -- what the last refresh found (for the probe)

---------------------------------------------------------------------------
-- Finding the talent buttons
---------------------------------------------------------------------------

local function Num(v) return type(v) == "number" and v or nil end

-- The node a button shows, if it says.
local function NodeOf(b)
	local v = Num(rawget(b, "nodeID")) or Num(rawget(b, "talentNodeID"))
	if v then return v end
	local info = rawget(b, "nodeInfo")
	if type(info) == "table" and Num(info.ID) then return info.ID end
	if type(b.GetNodeID) == "function" then
		local ok, id = pcall(b.GetNodeID, b)
		if ok and Num(id) then return id end
	end
	return nil
end

-- The textures (file ids or paths) a button shows.
local function IconsOf(b)
	local out = {}
	local function add(t)
		if type(t) == "table" and type(t.GetTexture) == "function" then
			local ok, tex = pcall(t.GetTexture, t)
			if ok and (type(tex) == "number" or type(tex) == "string") then out[#out + 1] = tex end
		end
	end
	add(rawget(b, "Icon")); add(rawget(b, "icon"))
	if type(b.GetRegions) == "function" then
		local ok, regions = pcall(function() return { b:GetRegions() } end)
		if ok then for _, r in ipairs(regions) do add(r) end end
	end
	return out
end

-- Every visible frame under the talent window (a few levels deep).
local function Walk(frame, depth, out)
	out = out or {}
	if depth > 8 or type(frame) ~= "table" or type(frame.GetChildren) ~= "function" then return out end
	local ok, kids = pcall(function() return { frame:GetChildren() } end)
	if not ok then return out end
	for _, k in ipairs(kids) do
		if type(k) == "table" and (type(k.IsVisible) ~= "function" or k:IsVisible()) then
			out[#out + 1] = k
			Walk(k, depth + 1, out)
		end
	end
	return out
end

-- { [button] = tree entry } for every talent button found, and how.
function O.Match(frame, tree)
	local byNode, byIcon, iconCount = {}, {}, {}
	for _, t in pairs(tree) do
		if t.nodeID then byNode[t.nodeID] = t end
		local tex = t.spellID and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(t.spellID)
		if tex then
			byIcon[tex] = t
			iconCount[tex] = (iconCount[tex] or 0) + 1
		end
	end
	local found, how = {}, { node = 0, icon = 0, frames = 0 }
	local used = {}
	for _, b in ipairs(Walk(frame, 1)) do
		how.frames = how.frames + 1
		local t = byNode[NodeOf(b) or -1]
		if t then
			how.node = how.node + 1
		else
			for _, tex in ipairs(IconsOf(b)) do
				if byIcon[tex] and iconCount[tex] == 1 then t = byIcon[tex]; break end
			end
			if t then how.icon = how.icon + 1 end
		end
		-- one button per talent: the first (outermost) match wins
		if t and not used[t] then
			used[t] = true
			found[b] = t
		end
	end
	return found, how
end

---------------------------------------------------------------------------
-- What each talent's icon says
---------------------------------------------------------------------------

-- { [tree entry] = { text, kind } }; kind: next, due, later or off.
function O.Labels(tree, plan)
	local level = UnitLevel("player") or 0
	local rowsOf = {}
	for _, r in ipairs(T.PathRows(plan)) do
		local t = T.Find(tree, r.name)
		if t then
			rowsOf[t] = rowsOf[t] or {}
			table.insert(rowsOf[t], r)
		end
	end
	local nxt = T.Next()
	local nextT = nxt and not nxt.offPlan and T.Find(tree, nxt.name)
	local out = {}
	for _, t in pairs(tree) do
		local rows = rowsOf[t]
		if rows then
			local todo = {}
			for _, r in ipairs(rows) do if r.rank > t.rank then todo[#todo + 1] = r end end
			if t.rank > rows[#rows].rank then
				out[t] = { text = "off", kind = "off" }
			elseif #todo > 0 then
				local first, last = todo[1].level, todo[#todo].level
				local text = (first == last) and tostring(first) or (first .. "-" .. last)
				local kind = (t == nextT and "next") or (first <= level and "due") or "later"
				out[t] = { text = text, kind = kind }
			end
		elseif t.rank > 0 then
			out[t] = { text = "off", kind = "off" }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local COLORS = {
	next = { 1, 1, 0 }, due = { 1, 0.6, 0.1 }, later = { 1, 1, 1 }, off = { 1, 0.25, 0.25 },
}

local function Mark(b)
	local m = marks[b]
	if m then return m end
	m = CreateFrame("Frame", nil, b)
	m:SetAllPoints(b)
	-- well above the button, so the tree's arrows don't cross the numbers
	if b.GetFrameLevel then m:SetFrameLevel((b:GetFrameLevel() or 1) + 50) end
	m.glow = m:CreateTexture(nil, "OVERLAY")
	m.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	m.glow:SetBlendMode("ADD")
	m.glow:SetPoint("TOPLEFT", -6, 6)
	m.glow:SetPoint("BOTTOMRIGHT", 6, -6)
	-- no box behind the number: an outline keeps it readable on any art
	m.text = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	local font, size = m.text:GetFont()
	if font then m.text:SetFont(font, (size or 12) + 1, "OUTLINE") end
	m.text:SetShadowOffset(1, -1)
	m.text:SetShadowColor(0, 0, 0, 1)
	m.text:SetPoint("BOTTOM", m, "TOP", 0, 2)
	marks[b] = m
	return m
end

local function HideAll()
	for _, m in pairs(marks) do m:Hide() end
end

function O.Refresh()
	HideAll()
	O.last = {}
	if not (T.Enabled and T.Enabled()) then return end
	local frame, fname = T.TalentFrame()
	if not frame then return end
	local tree = T.ReadTree()
	if not tree then O.last = { frame = fname, why = "talents can't be read" }; return end
	local plan = T.Plan(tree)
	if not plan then O.last = { frame = fname, why = "no build for your class" }; return end
	local found, how = O.Match(frame, tree)
	local labels = O.Labels(tree, plan)
	local shown = 0
	for b, t in pairs(found) do
		local l = labels[t]
		if l then
			local m = Mark(b)
			local c = COLORS[l.kind]
			m.text:SetText(l.text)
			m.text:SetTextColor(c[1], c[2], c[3])
			m.glow:SetShown(l.kind == "next")
			m:Show()
			shown = shown + 1
		end
	end
	O.last = { frame = fname, plan = plan.label, how = how, found = found, labels = labels, shown = shown, tree = tree }
end

-- What's shown right now, by talent name (tests use this).
function O.Shown()
	local out = {}
	for b, m in pairs(marks) do
		if m:IsShown() and O.last.found and O.last.found[b] then
			out[O.last.found[b].name] = { text = m.text:GetText(), glow = m.glow:IsShown() }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- /rb talents probe: what the overlay found, for when it shows nothing
---------------------------------------------------------------------------

function O.ProbeReport()
	O.Refresh()
	local L = O.last
	local lines = { "|cffffd100Talent window overlay|r" }
	local function add(s) lines[#lines + 1] = s end
	if not (T.Enabled and T.Enabled()) then
		add("The talent reminder is off (/rb talents turns it on); the overlay goes with it.")
		return lines
	end
	if not L.frame then
		add("The talent window isn't open. Open it (N), then run /rb talents probe again.")
		return lines
	end
	add("Talent window: " .. L.frame)
	if L.why then add("Nothing to show: " .. L.why .. "."); return lines end
	local total = 0
	for _ in pairs(L.tree) do total = total + 1 end
	local matched = 0
	for _ in pairs(L.found) do matched = matched + 1 end
	add(string.format("Build: %s. Talents read: %d. Frames looked at: %d.", L.plan, total, L.how.frames))
	add(string.format("Talent icons found: %d (%d by talent node, %d by icon art). Labels shown: %d.",
		matched, L.how.node, L.how.icon, L.shown))
	local missing = {}
	local have = {}
	for _, t in pairs(L.found) do have[t] = true end
	for t, l in pairs(L.labels) do
		if not have[t] then missing[#missing + 1] = t.name .. " (" .. l.text .. ")" end
	end
	table.sort(missing)
	if #missing > 0 then
		add("|cffff8040Labels with no icon found:|r " .. table.concat(missing, ", "))
	end
	if matched == 0 then
		add("No talent icons recognised. What the first few buttons look like:")
		local n = 0
		for _, b in ipairs(Walk(T.TalentFrame(), 1)) do
			if type(b.GetObjectType) == "function" and b:GetObjectType() == "Button" then
				local keys = {}
				for k, v in pairs(b) do
					if type(k) == "string" and type(v) ~= "function" and type(v) ~= "userdata" then keys[#keys + 1] = k end
				end
				table.sort(keys)
				local icons = IconsOf(b)
				add(string.format("  %s: fields %s; textures %s", (b.GetName and b:GetName()) or "button",
					table.concat(keys, " "):sub(1, 200), table.concat(icons, " "):sub(1, 80)))
				n = n + 1
				if n >= 6 then break end
			end
		end
	end
	return lines
end

---------------------------------------------------------------------------
-- Events: redraw when talents change (pending changes too, before Apply)
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
	if C_Timer and C_Timer.After then C_Timer.After(0.1, O.Refresh) else O.Refresh() end
end)
for _, e in ipairs({ "TRAIT_NODE_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED" }) do
	pcall(events.RegisterEvent, events, e)
end
