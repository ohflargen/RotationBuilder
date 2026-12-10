local ADDON, ns = ...

-- Main window, organised as tabs in workflow order:
--   1 Test rotations  -> name a rotation, fight, compare
--   2 Build profiles  -> turn the winner into an on-screen sequence
--   3 Details         -> last fight and data-source status
--   4 Alerts          -> TAUNT / stop a cast / DISPEL warnings: what, how they look

local UI = {}
ns.UI = UI

local frame, scroll, edit
local tabs, pages = {}, {}
local activeTab = 1
local currentView                -- function returning lines for the report area
local currentView1, currentView3 -- last report chosen on tab 1 / tab 3
local labelBox, testHint
local alertWidgets -- tab 4 controls, refreshed from the saved settings

local MIN_RANKED = 3 -- fights per rotation before it's ranked

local function SetLines(lines)
	edit:SetText(table.concat(lines, "\n"))
	edit:SetCursorPosition(0)
	scroll:SetVerticalScroll(0)
end

local function MakeButton(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

local function Text(parent, font, text, x, y, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", font)
	fs:SetPoint("TOPLEFT", x, y)
	if width then fs:SetWidth(width) end
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	return fs
end

-- Put the shared report box inside a page, below `top` pixels.
local function DockReport(page, top)
	scroll:ClearAllPoints()
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -top)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -22, 0)
	scroll:Show()
end

---------------------------------------------------------------------------
-- Tab 1: Test rotations
---------------------------------------------------------------------------

local function UpdateTestHint()
	if not testHint then return end
	local label, level = ns.CurrentGroup(), UnitLevel("player")
	local n, nd = ns.CountPulls(label, level)
	local name = "|cff40ff40" .. label .. "|r"
	if n == 0 then
		testHint:SetText(string.format("No fights recorded as %s at level %d yet. Go fight a few similar mobs.", name, level))
	elseif nd < MIN_RANKED then
		local extra = (nd < n) and " (some fights had no damage data; see Details > Status)" or ""
		testHint:SetText(string.format("%s: %d fight(s) at level %d. Fight %d more to rank it%s.",
			name, n, level, MIN_RANKED - nd, extra))
	else
		testHint:SetText(string.format("%s has %d fights at level %d and is ranked below. Switch the tracker to another profile to test it, or build a profile from the winner.",
			name, n, level))
	end
end

local function BuildTestPage(page)
	Text(page, "GameFontHighlight",
		"|cffffd1001.|r Pick a profile in the tracker   |cffffd1002.|r Fight 3+ similar mobs   |cffffd1003.|r Compare, then try another",
		0, 0, 652)

	Text(page, "GameFontNormal", "Extra tag (optional):", 0, -28)
	labelBox = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
	labelBox:SetSize(180, 20)
	labelBox:SetPoint("TOPLEFT", 176, -24)
	labelBox:SetAutoFocus(false)
	local function apply()
		ns.SetLabel(labelBox:GetText())
		labelBox:ClearFocus()
	end
	labelBox:SetScript("OnEnterPressed", apply)
	labelBox:SetScript("OnEscapePressed", function(self)
		self:SetText(ns.GetLabel() == "default" and "" or ns.GetLabel())
		self:ClearFocus()
	end)
	local applyBtn = MakeButton(page, "Apply", 60, apply)
	applyBtn:SetPoint("LEFT", labelBox, "RIGHT", 6, 0)
	local example = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	example:SetPoint("LEFT", applyBtn, "RIGHT", 8, 0)
	example:SetText("e.g. new gear; empty = none")

	testHint = Text(page, "GameFontHighlightSmall", "", 0, -54, 652)

	local b1 = MakeButton(page, "Compare: this level", 140, function()
		UI.ShowCompare(UnitLevel("player"))
	end)
	b1:SetPoint("TOPLEFT", 0, -78)
	local b2 = MakeButton(page, "All levels", 90, function() UI.ShowCompare("all") end)
	b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)
	local b4 = MakeButton(page, "Compare two", 100, function() UI.ShowVersus() end)
	b4:SetPoint("LEFT", b2, "RIGHT", 6, 0)
	b4:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Compare two", 1, 1, 1)
		GameTooltip:AddLine("Your two most-fought rotations side by side: kills per 10 minutes counting rest, mana, damage taken, healing, and the best spell per mana. Pick others with /rb vs <A> vs <B>, or by weapon: /rb vs shield vs twohand.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b4:SetScript("OnLeave", GameTooltip_Hide)
	local b3 = MakeButton(page, "Head-to-head", 110, function() UI.ShowHeadToHead() end)
	b3:SetPoint("LEFT", b4, "RIGHT", 6, 0)
	local go = MakeButton(page, "Build a profile  >", 150, function() UI.SelectTab(2) end)
	go:SetPoint("TOPRIGHT", 0, -78)
end

---------------------------------------------------------------------------
-- Tab 3: Details
---------------------------------------------------------------------------

local function BuildDetailsPage(page)
	local b1 = MakeButton(page, "Last fight", 100, function() UI.Show(ns.LastPullReport, 3) end)
	b1:SetPoint("TOPLEFT", 0, 0)
	local b2 = MakeButton(page, "Status", 100, function() UI.Show(ns.StatusReport, 3) end)
	b2:SetPoint("LEFT", b1, "RIGHT", 6, 0)
	local hint = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", b2, "RIGHT", 10, 0)
	hint:SetText("Cast-by-cast timeline, and what data this client lets the addon read.")
end

---------------------------------------------------------------------------
-- Tab 4: Alerts
---------------------------------------------------------------------------

local function Check(parent, label, tip, x, y, onClick)
	local ok, c = pcall(CreateFrame, "CheckButton", nil, parent, "UICheckButtonTemplate")
	if not ok then c = CreateFrame("CheckButton", nil, parent) end
	c:SetSize(24, 24)
	c:SetPoint("TOPLEFT", x, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
	fs:SetText(label)
	c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
	if tip then
		c:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", GameTooltip_Hide)
	end
	return c
end

-- A labelled slider: label and current value above, the bar below.
local function MakeSlider(parent, label, lo, hi, step, x, y, format, onChange)
	local ok, sl = pcall(CreateFrame, "Slider", nil, parent, "OptionsSliderTemplate")
	if not ok then
		sl = CreateFrame("Slider", nil, parent)
		sl:SetOrientation("HORIZONTAL")
		sl:SetThumbTexture("Interface/Buttons/UI-SliderBar-Button-Horizontal")
		local bg = sl:CreateTexture(nil, "BACKGROUND")
		bg:SetColorTexture(0, 0, 0, 0.5)
		bg:SetPoint("LEFT"); bg:SetPoint("RIGHT"); bg:SetHeight(6)
	end
	-- (the template's own labels, if any, are blanked: ours are below)
	for _, k in ipairs({ "Low", "High", "Text" }) do
		local fs = sl[k] or (sl.GetName and sl:GetName() and _G[sl:GetName() .. k])
		if type(fs) == "table" and fs.SetText then fs:SetText("") end
	end
	sl:SetSize(190, 16)
	sl:SetPoint("TOPLEFT", x, y - 18)
	sl:SetMinMaxValues(lo, hi)
	sl:SetValueStep(step)
	if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
	local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", x, y)
	local function show(v) title:SetText(label .. ":  |cffffffff" .. string.format(format, v) .. "|r") end
	sl:SetScript("OnValueChanged", function(self, v, user)
		v = math.floor(v / step + 0.5) * step
		show(v)
		if user ~= false and not self.quiet then onChange(v) end
	end)
	function sl.Set(v)
		sl.quiet = true
		sl:SetValue(v)
		sl.quiet = false
		show(v)
	end
	return sl
end

local function RefreshAlerts()
	if not alertWidgets then return end
	local s, w = ns.Alerts.Get(), alertWidgets
	w.on:SetChecked(s.enabled)
	w.sound:SetChecked(s.sound)
	w.taunt:SetChecked(not s.off.taunt)
	w.stop:SetChecked(not s.off.stop)
	w.dispel:SetChecked(not s.off.dispel)
	w.trackerStop:SetChecked(ns.db.hud.interrupts ~= false)
	local sv = ns.Survival.Settings()
	w.survival:SetChecked(sv.on)
	local sp = ns.Supplies.Settings()
	w.supplies:SetChecked(sp.on)
	w.elixir:SetChecked(sp.instance)
	w.low.Set(sv.low)
	w.size.Set(s.size)
	w.alpha.Set(s.alpha)
	w.hold.Set(s.hold)
	w.move:SetText(ns.Alerts.Moving() and "Lock in place" or "Move")
end

UI.RefreshAlerts = RefreshAlerts

local function BuildAlertsPage(page)
	local A = ns.Alerts
	Text(page, "GameFontHighlight",
		"Big text in the middle of the screen when you should act right now. Nothing to set up: these only change what you see.",
		0, 0, 652)
	local w = {}
	alertWidgets = w
	local function set(key, v) A.Get()[key] = v end
	local function kind(k) return function(v) A.Get().off[k] = (not v) or nil; A.Samples() end end

	w.on = Check(page, "Alerts on", "Switch all of them on or off.", 0, -26, function(v) A.SetEnabled(v) end)
	w.sound = Check(page, "Soft click with each alert", "A quiet sound. Off by default.", 0, -50, function(v) set("sound", v); A.Preview() end)
	w.taunt = Check(page, "TAUNT", "You're tanking in a group and a mob turns on someone else, with your taunt ready.", 0, -84, kind("taunt"))
	w.stop = Check(page, "Stop a cast (Shield Bash, Hammer of Justice...)",
		"An enemy casting at you, or your target, starts a cast you can stop, with your interrupt or stun ready.", 0, -108, kind("stop"))
	w.dispel = Check(page, "DISPEL", "Someone in your group gets a debuff your class can remove.", 0, -132, kind("dispel"))
	w.trackerStop = Check(page, "Stop-a-cast icon beside the rotation tracker",
		"When a cast can be stopped, the spell to do it (Hammer of Justice, Shield Bash...) appears in a red ring just left of your rotation, with its key, and your action bar glow moves to it. Works even with the text alerts off.",
		0, -160, function(v) ns.db.hud.interrupts = v; if ns.Tracker.ShowStop then ns.Tracker.ShowStop() end end)
	w.survival = Check(page, "Survival icon beside the rotation tracker",
		"Paladins for now. When your health is low in a fight, the spell to save yourself appears in a green ring left of your rotation: Hammer of Justice then Holy Light, Divine Protection when it's worse, Lay on Hands as a last resort. Your place in the rotation doesn't change.",
		0, -184, function(v) ns.Survival.Settings().on = v; if v then ns.Survival.Preview() else ns.Survival.Update() end end)
	w.low = MakeSlider(page, "Survival: heal below", 20, 95, 5, 340, -176, "%d%% health",
		function(v) ns.Survival.Settings().low = v end)

	local function supplies(key) return function(v) ns.Supplies.Settings()[key] = v; ns.Tracker.Refresh(true) end end
	w.supplies = Check(page, "Supplies check: out of food, drink or potions",
		"Out of combat, an icon above the rotation tracker for anything you're out of or low on in your bags: food, drink (mana classes), healing and mana potions. Hover it to see what's missing. Each one hides while you have enough.",
		0, -208, supplies("on"))
	w.elixir = Check(page, "...and an elixir, for instances",
		"Also check for an elixir or flask (such as Elixir of Fortitude) before you leave town. Inside an instance it's checked either way.",
		0, -232, supplies("instance"))

	w.size = MakeSlider(page, "Size", 50, 200, 5, 340, -28, "%d%%", function(v) A.Tune("size", v) end)
	w.alpha = MakeSlider(page, "Opacity", 20, 100, 5, 340, -72, "%d%%", function(v) A.Tune("opacity", v) end)
	w.hold = MakeSlider(page, "Shown for", 0.5, 6, 0.5, 340, -116, "%.1f s", function(v) A.Tune("time", v) end)

	local b1 = MakeButton(page, "Show samples", 110, function() A.Samples(); ns.Survival.Preview() end)
	b1:SetPoint("TOPLEFT", 0, -266)
	w.move = MakeButton(page, "Move", 110, function() A.ToggleMove(); RefreshAlerts() end)
	w.move:SetPoint("LEFT", b1, "RIGHT", 6, 0)
	local b3 = MakeButton(page, "Reset look", 100, function() A.Reset(); RefreshAlerts() end)
	b3:SetPoint("LEFT", w.move, "RIGHT", 6, 0)
	local hint = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", b3, "RIGHT", 10, 0)
	hint:SetText("Move shows a box to drag; click again to lock it.")
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local TAB_NAMES = { "1   Test rotations", "2   Build profiles", "3   Details", "4   Alerts" }

local function Create()
	frame = CreateFrame("Frame", "RotationBuilderFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetSize(680, 540)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()
	tinsert(UISpecialFrames, "RotationBuilderFrame") -- close with Escape
	-- The tracker shows every step while this window is open, and only the
	-- usable ones (known spells, items you carry) while it's closed.
	frame:SetScript("OnShow", function() if ns.Tracker then ns.Tracker.Refresh(true) end end)
	frame:SetScript("OnHide", function() if ns.Tracker then ns.Tracker.Refresh(true) end end)

	local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not frame.TitleText then title:SetPoint("TOP", 0, -5) end
	title:SetText("RotationBuilder")

	for i, name in ipairs(TAB_NAMES) do
		local t = MakeButton(frame, name, 150, function() UI.SelectTab(i) end)
		t:SetHeight(26)
		t:SetPoint("TOPLEFT", 14 + (i - 1) * 163, -30)
		tabs[i] = t
	end
	local rule = frame:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 0.82, 0, 0.35)
	rule:SetPoint("TOPLEFT", 14, -60)
	rule:SetPoint("TOPRIGHT", -14, -60)
	rule:SetHeight(1)

	for i = 1, #TAB_NAMES do
		local p = CreateFrame("Frame", nil, frame)
		p:SetPoint("TOPLEFT", 14, -68)
		p:SetPoint("BOTTOMRIGHT", -14, 12)
		p:Hide()
		pages[i] = p
	end

	-- Shared report area (read-mostly; text can be selected and copied)
	scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetFontObject(ChatFontNormal)
	edit:SetWidth(620)
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", edit.ClearFocus)
	edit:SetScript("OnTextChanged", function(self, userInput)
		if userInput and currentView then SetLines(currentView()) end
	end)
	scroll:SetScrollChild(edit)

	BuildTestPage(pages[1])
	ns.ProfilesUI.Create(pages[2])
	BuildDetailsPage(pages[3])
	BuildAlertsPage(pages[4])
end

function UI.SelectTab(i)
	if not frame then Create() end
	activeTab = i
	for n, t in ipairs(tabs) do
		if n == i then
			t:LockHighlight()
			t:GetFontString():SetTextColor(1, 0.82, 0)
		else
			t:UnlockHighlight()
			t:GetFontString():SetTextColor(1, 1, 1)
		end
		pages[n]:SetShown(n == i)
	end
	scroll:Hide()
	if i == 1 then
		UI.RefreshLabel()
		DockReport(pages[1], 108)
		currentView = currentView1 or function() return ns.CompareReport(UnitLevel("player")) end
		SetLines(currentView())
	elseif i == 2 then
		ns.ProfilesUI.Refresh()
	elseif i == 4 then
		RefreshAlerts()
		DockReport(pages[4], 300)
		currentView = function()
			local lines = ns.Alerts.Status()
			lines[#lines + 1] = ""
			for _, l in ipairs(ns.Survival.Status()) do lines[#lines + 1] = l end
			return lines
		end
		SetLines(currentView())
	else
		DockReport(pages[3], 30)
		currentView = currentView3 or ns.LastPullReport
		SetLines(currentView())
	end
	frame:Show()
end

function UI.RefreshLabel()
	if labelBox then labelBox:SetText(ns.GetLabel() == "default" and "" or ns.GetLabel()) end
	UpdateTestHint()
end

-- view: a function returning lines, or a list of lines. tab: 1 or 3.
function UI.Show(view, tab)
	if not frame then Create() end
	if type(view) == "table" then
		local lines = view
		view = function() return lines end
	end
	tab = tab or 3
	if tab == 1 then currentView1 = view else currentView3 = view end
	UI.SelectTab(tab)
end

function UI.ShowCompare(level)
	UI.Show(function() return ns.CompareReport(level) end, 1)
end

-- Head-to-head test results (ABTest.lua); stays current after each pull.
function UI.ShowHeadToHead()
	UI.Show(ns.AB.Report, 1)
end

-- Compare two rotations side by side (Versus.lua); stays current after each pull.
function UI.ShowVersus(a, b, all)
	UI.Show(function() return ns.Versus.Report(a, b, all) end, 1)
end

function UI.ShowAlerts()
	UI.SelectTab(4)
end

function UI.ShowProfiles()
	UI.SelectTab(2)
end

function UI.IsOpen()
	return frame ~= nil and frame:IsShown()
end

function UI.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		UI.SelectTab(activeTab)
	end
end

-- Keep an open window current after each pull.
function UI.OnPullSaved()
	if not (frame and frame:IsShown()) then return end
	UpdateTestHint()
	if scroll:IsShown() and currentView then SetLines(currentView()) end
	if activeTab == 2 then ns.ProfilesUI.Refresh() end
end
