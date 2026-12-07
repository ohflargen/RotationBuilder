local ADDON, ns = ...

-- Tab 2 "Build profiles", laid out as four numbered steps:
--   1 Choose a rotation   2 Build the sequence   3 When to use it   4 Play
-- A banner at the top always says what to do next, and that step's button glows.

local PUI = {}
ns.ProfilesUI = PUI

local MAX_LIST = 7
local GRID_ICON, GRID_GAP = 28, 4
local LEFT_W = 172      -- left column width
local RX = 186          -- right column x
local RW = 466          -- right column width
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t"

local panel, banner, glow
local sec = {}          -- section headers (1-4)
local grp = {}          -- frames holding steps 2-4 (dimmed when unusable)
local selected, recording = nil, false
local listButtons, gridButtons = {}, {}
local seqChain, emptyText, gridChild
local nameBox, newBtn, deleteBtn, suggestBtn, itemsBtn, moreText
local listOffset = 0
local bestBtn, statBtn, recBtn, clearBtn
local DEFAULT_WHY2 = "The order you press your spells. Fastest: copy from your test fights in tab 1."
local levelBox, autoCB, useBtn, useNote
local hudBtn, restartBtn, loopCB, resetCB, lockCB, combatCB, glowCB, styleBtn, modeBtn

local function Current() return ns.Profiles.Get(selected) end

---------------------------------------------------------------------------
-- Widget helpers
---------------------------------------------------------------------------

local function MakeButton(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

local function MakeCheck(parent, label, tip, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(22, 22)
	if type(cb.Text) == "table" then cb.Text:SetText("") end
	if type(cb.text) == "table" then cb.text:SetText("") end
	local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", cb, "RIGHT", 1, 0)
	fs:SetText(label)
	cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
	if tip then
		cb:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(label)
			GameTooltip:AddLine(tip, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cb:SetScript("OnLeave", GameTooltip_Hide)
	end
	return cb
end

local function Text(parent, font, text, x, y, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetPoint("TOPLEFT", x, y)
	if width then fs:SetWidth(width) end
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	return fs
end

-- Numbered step header with a one-line "why" underneath.
local function Section(parent, num, title, why, x, y, width)
	local s = {}
	s.head = Text(parent, "GameFontNormalLarge", "", x, y)
	s.why = Text(parent, "GameFontHighlightSmall", why, x, y - 20, width)
	s.why:SetTextColor(0.72, 0.72, 0.72)
	function s:SetDone(done)
		self.head:SetText((done and CHECK or ("|cffffd100" .. num .. ".|r")) .. "  " .. title)
	end
	s:SetDone(false)
	return s
end

local function Rule(parent, x1, y1, x2, y2)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(1, 1, 1, 0.12)
	t:SetPoint("TOPLEFT", x1, y1)
	if x2 then t:SetSize(x2 - x1, 1) else t:SetSize(1, y1 - y2) end
	return t
end

local function EditSpells(fn)
	local prof = Current()
	if not prof then return end
	fn(prof.spells)
	ns.Profiles.Changed(selected)
	PUI.Refresh()
end

---------------------------------------------------------------------------
-- Banner + glow: "what to do next"
---------------------------------------------------------------------------

local BANNER_COLORS = {
	next = { 0.40, 0.30, 0.00, 0.75 },
	rec  = { 0.45, 0.05, 0.05, 0.80 },
	done = { 0.05, 0.30, 0.08, 0.75 },
}

local function SetBanner(kind, msg)
	local c = BANNER_COLORS[kind]
	banner.bg:SetColorTexture(c[1], c[2], c[3], c[4])
	local prefix = (kind == "next" and "|cffffd100Next:|r  ") or (kind == "rec" and "|cffff6060Recording:|r  ") or "|cff60ff60Ready:|r  "
	banner.text:SetText(prefix .. msg)
end

local glowTarget -- (for the tests)
local function GlowOn(btn)
	glowTarget = btn
	if not btn then
		glow:Hide()
		glow.anim:Stop()
		return
	end
	glow:SetParent(btn:GetParent())
	glow:SetFrameLevel(math.max(btn:GetFrameLevel() - 1, 0))
	glow:ClearAllPoints()
	glow:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 4)
	glow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 4, -4)
	glow:Show()
	glow.anim:Play()
end

---------------------------------------------------------------------------
-- Build the panel
---------------------------------------------------------------------------

function PUI.Create(parent)
	panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()
	panel:SetScript("OnShow", function() PUI.Refresh() end)
	panel:SetScript("OnHide", function() recording = false end) -- never record unseen

	-- Banner
	banner = CreateFrame("Frame", nil, panel)
	banner:SetPoint("TOPLEFT")
	banner:SetPoint("TOPRIGHT")
	banner:SetHeight(26)
	banner.bg = banner:CreateTexture(nil, "BACKGROUND")
	banner.bg:SetAllPoints()
	banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	banner.text:SetPoint("LEFT", 10, 0)
	banner.text:SetPoint("RIGHT", -10, 0)
	banner.text:SetJustifyH("LEFT")

	glow = CreateFrame("Frame", nil, panel)
	local gt = glow:CreateTexture(nil, "BACKGROUND")
	gt:SetAllPoints()
	gt:SetColorTexture(1, 0.82, 0, 0.6)
	glow.anim = glow:CreateAnimationGroup()
	glow.anim:SetLooping("BOUNCE")
	local ga = glow.anim:CreateAnimation("Alpha")
	ga:SetFromAlpha(1)
	ga:SetToAlpha(0.15)
	ga:SetDuration(0.7)
	glow:Hide()

	Rule(panel, LEFT_W + 6, -34, nil, -460)

	------------------------------------------------------------------ step 1
	sec[1] = Section(panel, 1, "Choose a rotation",
		"Each profile is one spell order. Make one per level range.", 0, -36, LEFT_W)
	-- Scrollable list (mouse wheel)
	local listArea = CreateFrame("Frame", nil, panel)
	listArea:SetPoint("TOPLEFT", 0, -88)
	listArea:SetSize(LEFT_W, MAX_LIST * 23)
	listArea:EnableMouseWheel(true)
	listArea:SetScript("OnMouseWheel", function(_, delta)
		listOffset = listOffset - delta
		PUI.Refresh()
	end)
	for i = 1, MAX_LIST do
		local b = MakeButton(listArea, "", LEFT_W, function(self)
			selected = self.name
			recording = false
			PUI.Refresh()
		end)
		b:SetPoint("TOPLEFT", 0, -(i - 1) * 23)
		-- One line per row: name left (truncated with "..." if too long; the
		-- tooltip has the full name), level right in its own column.
		b:SetNormalFontObject(GameFontHighlightSmall) -- button states re-apply these
		b:SetHighlightFontObject(GameFontHighlightSmall)
		local fs = b:GetFontString()
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", 7, 0)
		fs:SetPoint("RIGHT", -30, 0)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		b.lvl = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		b.lvl:SetPoint("RIGHT", -7, 0)
		b.lvl:SetJustifyH("RIGHT")
		b:SetScript("OnEnter", function(self)
			local prof = ns.Profiles.Get(self.name)
			if not prof then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.name)
			local bits = {}
			if prof.minLevel then bits[#bits + 1] = "from level " .. prof.minLevel end
			if prof.spec then bits[#bits + 1] = prof.spec .. " only" end
			if prof.preset then bits[#bits + 1] = "suggested" end
			if #bits > 0 then GameTooltip:AddLine(table.concat(bits, ", "), 0.6, 0.8, 1) end
			if prof.notes then GameTooltip:AddLine(prof.notes, 1, 1, 1, true) end
			local missing = ns.Profiles.MissingSpells(prof)
			if #missing > 0 then
				local names = {}
				for _, id in ipairs(missing) do names[#names + 1] = ns.SpellName(id) end
				GameTooltip:AddLine("Needs " .. table.concat(names, ", ")
					.. " (not learned yet, or an item not in your bags). Auto-switch skips it until you have it.", 1, 0.5, 0.25, true)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:EnableMouseWheel(true)
		b:SetScript("OnMouseWheel", function(_, delta)
			listOffset = listOffset - delta
			PUI.Refresh()
		end)
		listButtons[i] = b
	end
	moreText = Text(panel, "GameFontDisableSmall", "", 0, -88 - MAX_LIST * 23 - 1, LEFT_W)

	newBtn = MakeButton(panel, "+ New", 84, function()
		selected = ns.Profiles.Create("Level " .. UnitLevel("player") .. " rotation")
		recording = false
		PUI.Refresh()
	end)
	newBtn:SetPoint("TOPLEFT", 0, -88 - MAX_LIST * 23 - 14)
	deleteBtn = MakeButton(panel, "Delete", 84, function(self)
		if not selected then return end
		if self.armed == selected then
			ns.Profiles.Delete(selected)
			ns.Print("Deleted profile", selected)
			selected, self.armed = nil, nil
			self:SetText("Delete")
			PUI.Refresh()
		else
			self.armed = selected
			self:SetText("|cffff4040Sure?|r")
			C_Timer.After(3, function() self.armed = nil; self:SetText("Delete") end)
		end
	end)
	deleteBtn:SetPoint("LEFT", newBtn, "RIGHT", 4, 0)

	suggestBtn = MakeButton(panel, "+ Add suggested rotations", LEFT_W, function()
		local added, skipped, missing = ns.Presets.Install()
		if added > 0 then
			ns.Profiles.SetAuto(true)
			local active = ns.Profiles.ActiveName()
			selected = active or selected
			ns.Print(string.format("Added %d suggested rotations (one per level range) and turned on Auto-switch. Using '%s' at your level.",
				added, active or "none yet"))
		elseif skipped > 0 then
			ns.Print("The suggested rotations are already in your list.")
		end
		if #missing > 0 then
			ns.Print("|cffff8040Note:|r this client didn't recognise spell IDs " .. table.concat(missing, ", ") .. "; those steps were left out.")
		end
		PUI.Refresh()
	end)
	suggestBtn:SetPoint("TOPLEFT", 0, -88 - MAX_LIST * 23 - 40)
	suggestBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Suggested rotations")
		if ns.Presets.Available() then
			GameTooltip:AddLine("Ready-made rotations for your class, one per level range, based on the Icy Veins guide for this game. Auto-switch picks the right one as you level. Edit them freely.", 1, 1, 1, true)
		else
			GameTooltip:AddLine("No suggested rotations for your class yet (Warrior, Warlock and Hunter so far). Record some test fights in tab 1 and use Statistical pick instead.", 1, 0.82, 0, true)
		end
		GameTooltip:Show()
	end)
	suggestBtn:SetScript("OnLeave", GameTooltip_Hide)

	itemsBtn = MakeButton(panel, "+ Item version", LEFT_W, function()
		local name, used = ns.Presets.MakeItemVersion(selected)
		if not name then
			ns.Print(used)
			return
		end
		selected = name
		ns.Print(string.format("Made '%s' using %s. Auto-switch prefers it while you carry them.", name, table.concat(used, ", ")))
		PUI.Refresh()
	end)
	itemsBtn:SetPoint("TOPLEFT", 0, -88 - MAX_LIST * 23 - 66)
	itemsBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Item version")
		GameTooltip:AddLine("Copies the selected rotation and opens it with combat items you have: on-use trinkets and your best grenade, bomb or dynamite. They have long cooldowns, so they go once per fight. You can also click items in the grid on the right to add them anywhere.", 1, 1, 1, true)
		local found = ns.Presets.CombatItems()
		local names = {}
		for _, t in ipairs(found.trinkets) do names[#names + 1] = ns.SpellName(-t) end
		for _, e in ipairs(found.explosives) do names[#names + 1] = ns.SpellName(-e) end
		if #names > 0 then
			GameTooltip:AddLine("Found: " .. table.concat(names, ", "), 0.4, 1, 0.4, true)
		else
			GameTooltip:AddLine("No combat items in your bags or trinket slots right now.", 1, 0.5, 0.25, true)
		end
		GameTooltip:Show()
	end)
	itemsBtn:SetScript("OnLeave", GameTooltip_Hide)

	Text(panel, "GameFontNormalSmall", "Rename:", 0, -88 - MAX_LIST * 23 - 96)
	nameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	nameBox:SetSize(LEFT_W - 6, 20)
	nameBox:SetPoint("TOPLEFT", 6, -88 - MAX_LIST * 23 - 110)
	nameBox:SetAutoFocus(false)
	nameBox:SetScript("OnEnterPressed", function(self)
		if selected then
			selected = ns.Profiles.Rename(selected, self:GetText())
			if ns.Tracker then ns.Tracker.Refresh() end
		end
		self:ClearFocus()
		PUI.Refresh()
	end)
	nameBox:SetScript("OnEscapePressed", function(self) self:SetText(selected or ""); self:ClearFocus() end)

	------------------------------------------------------------------ step 2
	local g2 = CreateFrame("Frame", nil, panel)
	g2:SetPoint("TOPLEFT", RX, -34)
	g2:SetSize(RW, 236)
	grp[2] = g2
	sec[2] = Section(g2, 2, "Build the sequence", DEFAULT_WHY2, 0, -2, RW)

	bestBtn = MakeButton(g2, "Copy best fight", 112, function()
		if not Current() then return end
		local seq, label, dps, n, olderGear = ns.BestSequence(UnitLevel("player"), ns.Profiles.MAX_SPELLS)
		if not seq then
			ns.Print("No test fights with damage data at this level yet. Use tab 1 first, or Record / click spells.")
			return
		end
		EditSpells(function(spells)
			wipe(spells)
			for _, id in ipairs(seq) do
				spells[#spells + 1] = id
				ns.Profiles.ClearNewSpell(id)
			end
		end)
		ns.Print(string.format("Copied your best '%s' fight ('%s' averages %.1f DPS over %d fights). Trim it to the part that repeats.", label, label, dps, n))
		if olderGear then
			ns.Print("|cffff8040Note:|r no fights in your current gear yet, so this used older-gear fights.")
		end
	end)
	bestBtn:SetPoint("TOPLEFT", 0, -50)
	bestBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Copy best fight")
		GameTooltip:AddLine("Copies the exact cast order from your single highest-DPS fight at this level. Quick, but one fight can be luck.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	bestBtn:SetScript("OnLeave", GameTooltip_Hide)

	statBtn = MakeButton(g2, "Statistical pick", 112, function()
		local prof = Current()
		if not prof then return end
		local rec, why = ns.StatRecommendation(UnitLevel("player"), ns.Profiles.MAX_SPELLS)
		if not rec then
			ns.Print(why)
			return
		end
		EditSpells(function(spells)
			wipe(spells)
			for _, id in ipairs(rec.spells) do
				spells[#spells + 1] = id
				ns.Profiles.ClearNewSpell(id)
			end
		end)
		prof.loopFrom, prof.loop = rec.loopFrom, true
		ns.Profiles.Changed(selected)
		ns.Print(string.format("Statistical pick from %d fights: opener of %d spell(s), then a repeating part. The evidence is in tab 1 > Compare.",
			rec.n, rec.loopFrom - 1))
		PUI.Refresh()
	end)
	statBtn:SetPoint("LEFT", bestBtn, "RIGHT", 6, 0)
	statBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Statistical pick")
		GameTooltip:AddLine(string.format("Looks at ALL your test fights at this level (needs %d+). Spells you cast about once per fight become the opener; the rest repeat, weighted by how much you used them in your better fights. Tab 1 > Compare shows the numbers.", ns.STAT_MIN_FIGHTS), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	statBtn:SetScript("OnLeave", GameTooltip_Hide)

	recBtn = MakeButton(g2, "Record my casts", 112, function()
		if not Current() then return end
		recording = not recording
		if recording then ns.Print("Recording: cast your rotation in order. Each cast is added to '" .. selected .. "'.") end
		PUI.Refresh()
	end)
	recBtn:SetPoint("LEFT", statBtn, "RIGHT", 6, 0)
	clearBtn = MakeButton(g2, "Clear", 60, function()
		local p = Current()
		if p then p.loopFrom = 1 end
		EditSpells(function(s) wipe(s) end)
	end)
	clearBtn:SetPoint("LEFT", recBtn, "RIGHT", 6, 0)
	local editHint = g2:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	editHint:SetPoint("TOPRIGHT", 0, -140)
	editHint:SetJustifyH("RIGHT")
	editHint:SetText("Click: move earlier.  Shift-click: repeat from here.  Right-click: remove.")

	local seqArea = CreateFrame("Frame", nil, g2)
	seqArea:SetPoint("TOPLEFT", 4, -80)
	seqArea:SetSize(RW - 8, 46)
	seqChain = ns.NewChain(seqArea, 28, 12)
	emptyText = seqArea:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	emptyText:SetPoint("LEFT", 0, 4)

	Text(g2, "GameFontNormalSmall", "Or click spells to add:", 0, -140)
	local gscroll = CreateFrame("ScrollFrame", nil, g2, "UIPanelScrollFrameTemplate")
	gscroll:SetPoint("TOPLEFT", 0, -154)
	gscroll:SetSize(RW - 26, 76)
	gridChild = CreateFrame("Frame", nil, gscroll)
	gridChild:SetSize(RW - 30, 10)
	gscroll:SetScrollChild(gridChild)

	Rule(panel, RX, -276, RX + RW)

	------------------------------------------------------------------ step 3
	local g3 = CreateFrame("Frame", nil, panel)
	g3:SetPoint("TOPLEFT", RX, -282)
	g3:SetSize(RW, 70)
	grp[3] = g3
	sec[3] = Section(g3, 3, "When to use it",
		"Set the level this rotation starts at. Auto-switch swaps rotations for you as you level.", 0, 0, RW)

	Text(g3, "GameFontNormalSmall", "Starts at level", 0, -44)
	levelBox = CreateFrame("EditBox", nil, g3, "InputBoxTemplate")
	levelBox:SetSize(32, 20)
	levelBox:SetPoint("TOPLEFT", 96, -40)
	levelBox:SetAutoFocus(false)
	levelBox:SetNumeric(true)
	levelBox:SetMaxLetters(3)
	local function applyLevel(self)
		local p = Current()
		if p then
			p.minLevel = tonumber(self:GetText())
			if ns.Tracker then ns.Tracker.Refresh() end
		end
		self:ClearFocus()
		PUI.Refresh()
	end
	levelBox:SetScript("OnEnterPressed", applyLevel)
	levelBox:SetScript("OnEditFocusLost", function(self)
		local p = Current()
		if p and tonumber(self:GetText()) ~= p.minLevel then applyLevel(self) end
	end)

	autoCB = MakeCheck(g3, "Auto-switch by level",
		"The tracker uses whichever profile has the highest 'starts at level' that you've reached. Profiles with no level are skipped. Paladins: a shield picks the Protection rotations, a two-hander the Retribution ones (/rb spec).",
		function(v)
			ns.Profiles.SetAuto(v)
			PUI.Refresh()
		end)
	autoCB:SetPoint("TOPLEFT", 142, -39)

	useBtn = MakeButton(g3, "Use this one", 110, function()
		if not selected then return end
		if ns.Profiles.AutoEnabled() then ns.Profiles.SetAuto(false) end
		ns.Profiles.SetActive(selected)
		PUI.Refresh()
	end)
	useBtn:SetPoint("TOPLEFT", 290, -40)
	useBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Use this one")
		GameTooltip:AddLine("Pick this rotation by hand: the tracker follows it at every level.", 1, 1, 1, true)
		if ns.Profiles.AutoEnabled() then
			GameTooltip:AddLine("This turns Auto-switch by level off. Leave it alone if you want auto-switch to keep choosing for you.", 1, 0.5, 0.25, true)
		end
		GameTooltip:Show()
	end)
	useBtn:SetScript("OnLeave", GameTooltip_Hide)
	useNote = Text(g3, "GameFontDisableSmall", "", 406, -45, 60)

	Rule(panel, RX, -356, RX + RW)

	------------------------------------------------------------------ step 4
	local g4 = CreateFrame("Frame", nil, panel)
	g4:SetPoint("TOPLEFT", RX, -362)
	g4:SetSize(RW, 100)
	grp[4] = g4
	sec[4] = Section(g4, 4, "Play",
		"Shows the sequence on screen. The next spell glows; cast it to move on.", 0, 0, RW)

	hudBtn = MakeButton(g4, "Show tracker", 108, function() ns.Tracker.Toggle() end)
	hudBtn:SetPoint("TOPLEFT", 0, -40)
	restartBtn = MakeButton(g4, "Restart at step 1", 114, function() ns.Tracker.Reset() end)
	restartBtn:SetPoint("LEFT", hudBtn, "RIGHT", 6, 0)
	glowCB = MakeCheck(g4, "Glow on action bar", "In combat, outline the next spell's button on your action bars. Keeps working with the tracker hidden, if you only want the glow.", function(v)
		ns.db.hud.glowBars = v
		ns.Tracker.UpdateGlow()
	end)
	glowCB:SetPoint("LEFT", restartBtn, "RIGHT", 10, 0)
	-- Two separate choices: what the tracker looks like, and what it shows.
	modeBtn = MakeButton(g4, "Mode: Step-by-step", 132, function()
		ns.Tracker.SetMode()
		PUI.Refresh()
	end)
	modeBtn:SetHeight(20)
	modeBtn:SetPoint("TOPRIGHT", g4, "TOPRIGHT", 0, 0)
	modeBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Mode: what the tracker suggests")
		GameTooltip:AddLine("Step-by-step: the rotation profile from this window, one step after another.", 1, 1, 1, true)
		GameTooltip:AddLine("Dynamic: a built-in priority for your class and spec that reacts to procs, cooldowns and range.", 1, 1, 1, true)
		GameTooltip:AddLine("Click to switch. Doesn't change the look. Also /rb mode.", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	modeBtn:SetScript("OnLeave", GameTooltip_Hide)
	styleBtn = MakeButton(g4, "Look: Classic", 104, function()
		ns.Tracker.SetLook()
		PUI.Refresh()
	end)
	styleBtn:SetHeight(20)
	styleBtn:SetPoint("RIGHT", modeBtn, "LEFT", -6, 0)
	styleBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Look: how the tracker is drawn")
		GameTooltip:AddLine("Classic: dark backdrop, rotation name and step counter on top, \"repeats\" line.", 1, 1, 1, true)
		GameTooltip:AddLine("Minimal: transparent, just the icons with your keybinds under them.", 1, 1, 1, true)
		GameTooltip:AddLine("Conveyor: the spell to press stays in the middle, the next ones on the right, your last casts greyed on the left; each cast slides them along.", 1, 1, 1, true)
		GameTooltip:AddLine("Compact: four spots. A fight starts at spot 1; after your first cast the highlight stays on spot 2 and the spells move through it.", 1, 1, 1, true)
		GameTooltip:AddLine("Click to switch. Doesn't change the mode. Also /rb look.", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	styleBtn:SetScript("OnLeave", GameTooltip_Hide)

	local opt = Text(g4, "GameFontNormalSmall", "Options:", 0, -74)
	loopCB = MakeCheck(g4, "Loop", "Start over at step 1 after the last spell.", function(v)
		local p = Current()
		if p then p.loop = v; ns.Profiles.Changed(selected) end
	end)
	loopCB:SetPoint("LEFT", opt, "RIGHT", 6, 0)
	resetCB = MakeCheck(g4, "Restart after combat", "Go back to step 1 whenever a fight ends.", function(v)
		local p = Current()
		if p then p.resetOnCombatEnd = v end
	end)
	resetCB:SetPoint("LEFT", loopCB, "RIGHT", 40, 0)
	lockCB = MakeCheck(g4, "Lock position", "Unlocked, you can drag the tracker to move it. Lock to stop it being dragged or clicked.", function(v)
		ns.db.hud.locked = v
		ns.Tracker.ApplyLock()
	end)
	lockCB:SetPoint("LEFT", resetCB, "RIGHT", 112, 0)
	combatCB = MakeCheck(g4, "Only in combat", "Hide the tracker when you're not fighting.", function(v)
		ns.db.hud.combatOnly = v
		ns.Tracker.UpdateVisibility()
	end)
	combatCB:SetPoint("LEFT", lockCB, "RIGHT", 80, 0)

	return panel
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local function RefreshGrid()
	local known = ns.ScanKnownSpells()
	-- Then combat items you have (grenades, on-use trinkets), stored as -itemID.
	local found = ns.Presets.CombatItems()
	for _, t in ipairs(found.trinkets) do known[#known + 1] = -t end
	for _, e in ipairs(found.explosives) do known[#known + 1] = -e end
	local perRow = math.max(1, math.floor((gridChild:GetWidth() + GRID_GAP) / (GRID_ICON + GRID_GAP)))
	for i, id in ipairs(known) do
		local b = gridButtons[i]
		if not b then
			b = CreateFrame("Button", nil, gridChild)
			b:SetSize(GRID_ICON, GRID_ICON)
			b.newBorder = b:CreateTexture(nil, "BACKGROUND")
			b.newBorder:SetPoint("TOPLEFT", -2, 2)
			b.newBorder:SetPoint("BOTTOMRIGHT", 2, -2)
			b.newBorder:SetColorTexture(1, 0.82, 0, 1)
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetAllPoints()
			b.newText = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			b.newText:SetPoint("BOTTOM", 0, 1)
			b.newText:SetText("|cffffd100NEW|r")
			b.newText:SetShadowOffset(1, -1)
			b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				ns.SetStepTooltip(GameTooltip, self.spellID)
				if ns.Profiles.IsNewSpell(self.spellID) then
					GameTooltip:AddLine("Newly learned: try it in your rotation!", 1, 0.82, 0)
				end
				GameTooltip:AddLine("Click to add to the sequence", 0.6, 0.8, 1)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", GameTooltip_Hide)
			b:SetScript("OnClick", function(self)
				EditSpells(function(spells)
					if #spells < ns.Profiles.MAX_SPELLS then
						spells[#spells + 1] = self.spellID
						ns.Profiles.ClearNewSpell(self.spellID)
					end
				end)
			end)
			gridButtons[i] = b
		end
		b.spellID = id
		b.icon:SetTexture(ns.SpellIcon(id))
		local isNew = ns.Profiles.IsNewSpell(id)
		b.newBorder:SetShown(isNew)
		b.newText:SetShown(isNew)
		local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 2 + col * (GRID_ICON + GRID_GAP), -2 - row * (GRID_ICON + GRID_GAP))
		b:Show()
	end
	for i = #known + 1, #gridButtons do gridButtons[i]:Hide() end
	gridChild:SetHeight(math.max(math.ceil(#known / perRow) * (GRID_ICON + GRID_GAP) + 4, 10))
end

-- Work out the next step, set the banner, and make that button glow.
local function GuideNextStep(prof, active)
	local level = UnitLevel("player")
	local auto = ns.Profiles.AutoEnabled()
	local done = {
		[1] = prof ~= nil,
		[2] = prof ~= nil and #prof.spells > 0,
		-- Step 3 is done when the tracker will use this rotation: picked by
		-- hand, or (with auto-switch on) it has a starting level, so
		-- auto-switch uses it whenever it's the best fit for your level.
		[3] = prof ~= nil and (selected == active or (auto and prof.minLevel ~= nil)),
		[4] = (ns.db.hud.shown or (ns.db.hud.glowOnly and ns.db.hud.glowBars ~= false)) and active ~= nil,
	}
	-- A profile for a future level: auto-switch will pick it later.
	local waiting = prof and auto and prof.minLevel and prof.minLevel > level
	-- Auto-switch is on and currently using a different rotation.
	local otherAuto = prof and auto and prof.minLevel and not waiting and selected ~= active
	for i = 1, 4 do sec[i]:SetDone(done[i]) end

	if recording then
		SetBanner("rec", "cast your rotation now. Each spell is added in order. Click Stop when finished.")
		GlowOn(recBtn)
	elseif not done[1] then
		if ns.Presets.Available() then
			SetBanner("next", "Step 1. Click |cffffffff+ Add suggested rotations|r for ready-made ones, or |cffffffff+ New|r to build your own.")
			GlowOn(suggestBtn)
		else
			SetBanner("next", "Step 1. Click |cffffffff+ New|r to make a rotation profile.")
			GlowOn(newBtn)
		end
	elseif not done[2] then
		if ns.StatRecommendation(level) then
			SetBanner("next", "Step 2. Click |cffffffffStatistical pick|r: a sequence built from all your test fights.")
			GlowOn(statBtn)
		elseif ns.BestSequence(level, 1) then
			SetBanner("next", string.format("Step 2. Click |cffffffffCopy best fight|r (Statistical pick unlocks at %d test fights).", ns.STAT_MIN_FIGHTS))
			GlowOn(bestBtn)
		else
			SetBanner("next", "Step 2. Click |cffffffffRecord my casts|r and cast your rotation, or click spells below. (Test in tab 1 to unlock the copy buttons.)")
			GlowOn(recBtn)
		end
	elseif not done[3] then
		if auto then
			SetBanner("next", "Step 3. Set |cffffffffStarts at level|r so auto-switch knows when to use this one.")
			GlowOn(levelBox)
		else
			SetBanner("next", "Step 3. Click |cffffffffUse this one|r (or tick Auto-switch) so the tracker follows it.")
			GlowOn(useBtn)
		end
	elseif waiting then
		SetBanner("done", string.format("this rotation starts at level %d; auto-switch will use it then.", prof.minLevel))
		GlowOn(nil)
	elseif not done[4] then
		SetBanner("next", "Step 4. Click |cffffffffShow tracker|r to put the sequence on screen.")
		GlowOn(hudBtn)
	elseif otherAuto then
		-- Nothing to do: auto-switch is in charge. (Use this one would turn it off.)
		local _, class = UnitClass("player")
		local spec = ns.WEAPON_SPEC[class or ""] and (" Picked for " .. ns.PlaySpecText() .. "; |cffffffff/rb spec|r to change.") or ""
		SetBanner("done", string.format("auto-switch is using |cffffffff%s|r right now: it picks the rotation with the highest starting level you've reached. This one starts at level %d. Nothing to click.%s",
			active or "?", prof.minLevel, spec))
		GlowOn(nil)
	else
		local first = prof and prof.spells[1] and ns.SpellName(prof.spells[1]) or "the first spell"
		SetBanner("done", "go fight! Start with |cffffffff" .. first .. "|r. You can edit anything here any time.")
		GlowOn(nil)
	end
end

function PUI.Refresh()
	if not (panel and panel:IsVisible()) then return end
	local names = ns.Profiles.List()
	local active = ns.Profiles.ActiveName()
	if selected and not ns.Profiles.Get(selected) then selected = nil end
	selected = selected or active or names[1]
	local prof = Current()

	-- Step 1: list (scrolls with the mouse wheel)
	local maxOffset = math.max(#names - MAX_LIST, 0)
	listOffset = math.max(0, math.min(listOffset, maxOffset))
	for i = 1, MAX_LIST do
		local b, name = listButtons[i], names[i + listOffset]
		if name then
			b.name = name
			local p = ns.Profiles.Get(name)
			local tag = (name == active) and "|cff40ff40> |r" or ""
			local color = p.preset and "|cff9fd0ff" or ""
			b:SetText(tag .. color .. name .. (color ~= "" and "|r" or ""))
			b.lvl:SetText(p.minLevel and (p.minLevel .. "+") or "")
			if name == selected then b:LockHighlight() else b:UnlockHighlight() end
			b:Show()
		else
			b:Hide()
		end
	end
	if maxOffset > 0 then
		moreText:SetText(string.format("Scroll for more (%d of %d shown)", MAX_LIST, #names))
	else
		moreText:SetText("")
	end
	-- Always visible so it's discoverable; disabled for classes without presets yet.
	suggestBtn:SetEnabled(ns.Presets.Available())
	itemsBtn:SetEnabled(prof ~= nil and not prof.items)
	deleteBtn:SetEnabled(prof ~= nil)
	nameBox:SetText(selected or "")
	nameBox:SetEnabled(prof ~= nil)

	-- Dim steps that can't be used yet
	grp[2]:SetAlpha(prof and 1 or 0.35)
	grp[3]:SetAlpha((prof and #prof.spells > 0) and 1 or 0.35)
	grp[4]:SetAlpha(active and 1 or 0.35)

	-- Step 2: sequence
	local spells = prof and prof.spells or {}
	sec[2].why:SetText(prof and prof.notes or DEFAULT_WHY2)
	local unknown = {}
	for i, id in ipairs(spells) do unknown[i] = not ns.Profiles.Knows(id) or nil end
	seqChain:SetSpells(spells, 0, 0, prof and prof.loop and (prof.loopFrom or 1) or nil, unknown)
	for i, n in ipairs(seqChain.nodes) do
		n.index = i
		n.hint = "Click: move earlier.  Shift-click: repeat from here.  Right-click: remove."
		n:SetScript("OnClick", function(self, button)
			local idx = self.index
			local p = Current()
			if not p then return end
			if button == "LeftButton" and IsShiftKeyDown() then
				p.loopFrom, p.loop = idx, true
				ns.Profiles.Changed(selected)
				PUI.Refresh()
				return
			end
			EditSpells(function(list)
				local lf = p.loopFrom or 1
				if button == "RightButton" then
					table.remove(list, idx)
					if idx < lf then lf = lf - 1 end
				elseif idx > 1 then
					list[idx], list[idx - 1] = list[idx - 1], list[idx]
				end
				p.loopFrom = math.max(1, math.min(lf, math.max(#list, 1)))
			end)
		end)
	end
	emptyText:SetShown(#spells == 0)
	emptyText:SetText(prof and "No spells yet." or "Make or pick a profile in step 1 first.")
	recBtn:SetText(recording and "|cffff4040Stop recording|r" or "Record my casts")
	RefreshGrid()

	-- Step 3: when
	levelBox:SetText(prof and prof.minLevel and tostring(prof.minLevel) or "")
	autoCB:SetChecked(ns.Profiles.AutoEnabled())
	local isActive = prof and selected == active
	useBtn:SetText(isActive and "In use" or "Use this one")
	useBtn:SetEnabled(prof ~= nil and not isActive)
	useNote:SetText(ns.Profiles.AutoEnabled() and "(auto)" or "")

	-- Step 4: play
	hudBtn:SetText(ns.db.hud.shown and "Hide tracker" or "Show tracker")
	loopCB:SetChecked(prof and prof.loop or false)
	resetCB:SetChecked(prof and prof.resetOnCombatEnd or false)
	lockCB:SetChecked(ns.db.hud.locked)
	combatCB:SetChecked(ns.db.hud.combatOnly)
	glowCB:SetChecked(ns.db.hud.glowBars ~= false)
	local looks = { minimal = "Look: Minimal", conveyor = "Look: Conveyor", compact = "Look: Compact" }
	styleBtn:SetText(looks[ns.db.hud.style] or "Look: Classic")
	modeBtn:SetText(ns.db.hud.mode == "priority" and "Mode: Dynamic" or "Mode: Step-by-step")

	GuideNextStep(prof, active)
end

-- Current banner text (used by tests and for debugging).
function PUI.BannerText()
	return banner and banner.text:GetText()
end

-- (for the tests) select a rotation in the list; which button glows; step 3's button.
function PUI.Select(name) selected = name; PUI.Refresh() end
function PUI.GlowTarget() return glowTarget end
function PUI.UseButton() return useBtn end

-- Called by the tracker for every readable player cast.
function PUI.OnCast(spellID)
	if not recording then return end
	local prof = Current()
	if not prof then recording = false return end
	if #prof.spells >= ns.Profiles.MAX_SPELLS then
		recording = false
		ns.Print("Sequence is full (" .. ns.Profiles.MAX_SPELLS .. " spells). Recording stopped.")
	else
		prof.spells[#prof.spells + 1] = spellID
		ns.Profiles.ClearNewSpell(spellID)
		ns.Profiles.Changed(selected)
	end
	PUI.Refresh()
end
