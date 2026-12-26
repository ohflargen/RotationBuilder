local ADDON, ns = ...

-- The on-screen sequence tracker: a dot-line-dot chain of spell icons.
-- It only displays a recommendation; it never casts anything.

local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local COLOR = {
	current = { 1.0, 0.82, 0.0 },  -- gold ring on the spell to press now
	wrong   = { 1.0, 0.2, 0.2 },   -- red flash on a wrong cast
	line    = { 0.45, 0.45, 0.45 },
}

---------------------------------------------------------------------------
-- Chain: reusable row of round icons joined by lines
---------------------------------------------------------------------------

local Chain = {}
Chain.__index = Chain

function ns.NewChain(parent, size, gap)
	return setmetatable({ parent = parent, size = size, gap = gap, nodes = {}, lines = {}, spells = {} }, Chain)
end

local function AddCircleMask(owner, tex)
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(tex)
	tex:AddMaskTexture(mask)
end

function Chain:Node(i)
	local n = self.nodes[i]
	if n then return n end
	n = CreateFrame("Button", nil, self.parent)
	n:SetFrameLevel(self.parent:GetFrameLevel() + 2)
	n:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	n.ring = n:CreateTexture(nil, "BACKGROUND")
	n.ring:SetPoint("CENTER")
	AddCircleMask(n, n.ring)

	n.icon = n:CreateTexture(nil, "ARTWORK")
	n.icon:SetPoint("CENTER")
	AddCircleMask(n, n.icon)

	-- Under the icon: the step number in the editor, or (on the HUD) the key
	-- bound to the action button holding that spell.
	n.num = n:CreateFontString(nil, "OVERLAY", self.keybinds and "NumberFontNormal" or "GameFontNormalSmall")
	n.num:SetPoint("TOP", n, "BOTTOM", 0, -1)
	-- Seconds until a queued spell is ready (dynamic priority mode)
	n.cdText = n:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	n.cdText:SetPoint("CENTER")

	-- Gentle pulse for the current step
	n.pulse = n.ring:CreateAnimationGroup()
	n.pulse:SetLooping("BOUNCE")
	local a = n.pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.6)

	n:SetScript("OnEnter", function(self)
		if not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		ns.SetStepTooltip(GameTooltip, self.spellID)
		if self.priority then -- dynamic mode: why it's here
			if self.hint then GameTooltip:AddLine(self.hint, 0.6, 0.8, 1, true) end
			GameTooltip:Show()
			return
		end
		if self.unknown then
			GameTooltip:AddLine(ns.IsItem(self.spellID) and "Not in your bags: skipped, and hidden while RotationBuilder is closed."
				or "Not learned yet: skipped, and hidden while RotationBuilder is closed.", 1, 0.4, 0.3, true)
		end
		local T = ns.Tracker
		if not self.unknown and T and T.OnCooldown and T.OnCooldown(self.spellID) then
			GameTooltip:AddLine("On cooldown: skipped for now, it comes back on a later pass.", 0.6, 0.8, 1, true)
		elseif not self.unknown and T and T.NotNow and not ns.IsItem(self.spellID) then
			if T.BuffUp(self.spellID) then
				GameTooltip:AddLine("You already have this buff: skipped until it wears off.", 0.6, 0.8, 1, true)
			elseif T.TotemUp and T.TotemUp(self.spellID) then
				GameTooltip:AddLine("A totem of this element is already down: skipped until it runs out.", 0.6, 0.8, 1, true)
			elseif T.Passed and T.Passed(self.spellID) then
				GameTooltip:AddLine("You cast past this totem: skipped until the fight ends.", 0.6, 0.8, 1, true)
			elseif T.NotWorth and T.NotWorth(self.spellID) then
				GameTooltip:AddLine("Not worth the mana in a short solo fight: skipped unless you're in a group or fighting an elite or boss.", 0.6, 0.8, 1, true)
			elseif T.NotNow(self.spellID) then
				GameTooltip:AddLine("Can't be used right now (needs a proc, a different stance or a shield, or you're in combat): skipped until it lights up.", 0.6, 0.8, 1, true)
			elseif T.TooFew and T.TooFew(self.spellID) then
				local need = ns.Enemies.SoloMana(self.spellID)
				GameTooltip:AddLine(need and string.format("One enemy and your mana is under %d%%: skipped to save mana, until it recovers or more enemies join.", need)
					or string.format("Area spell, and fewer than %d enemies on you: skipped until more join (/rb aoe).",
					ns.Enemies.Settings().min), 0.6, 0.8, 1, true)
			elseif T.WrongRange and T.WrongRange(self.spellID) then
				GameTooltip:AddLine(T.IsMeleeStep(self.spellID) and "Melee only: skipped until you're known to be in melee range."
					or "The target is too close for this: skipped while you're in melee.", 0.6, 0.8, 1, true)
			end
			if T.IsMeleeStep and T.InMelee and UnitExists("target") then
				local m, how = T.InMelee()
				GameTooltip:AddLine(string.format("Melee range: %s (from %s)",
					m == true and "yes" or m == false and "no" or "can't tell", how or "?"), 0.7, 0.7, 0.7, true)
			end
		end
		if self.hint then GameTooltip:AddLine(self.hint, 0.6, 0.8, 1, true) end
		GameTooltip:Show()
	end)
	n:SetScript("OnLeave", GameTooltip_Hide)

	self.nodes[i] = n
	return n
end

function Chain:Line(i)
	local l = self.lines[i]
	if not l then
		l = self.parent:CreateTexture(nil, "BORDER")
		self.lines[i] = l
	end
	return l
end

-- Lay out the chain for a list of spell IDs; returns total width.
-- loopFrom (optional): draw a "repeats" bracket under steps loopFrom..end.
-- unknown (optional): set of indexes for steps the player can't use yet
-- (spell not learned, item not in bags); drawn dimmed.
function Chain:SetSpells(spells, x0, y0, loopFrom, unknown)
	self.spells = spells
	x0, y0 = x0 or 0, y0 or 0
	local size, gap = self.size, self.gap
	local step = size + gap
	for i, id in ipairs(spells) do
		local n = self:Node(i)
		n.spellID = id
		n.unknown = unknown and unknown[i] or nil
		n.icon:SetTexture(ns.SpellIcon(id))
		if self.keybinds then
			n.num:SetText(ns.Keybind and ns.Keybind(id) or "")
		else
			n.num:SetText(i)
		end
		n.cdText:SetText("")
		n.priority = nil
		n.cx = x0 + (i - 1) * step + size / 2
		n:ClearAllPoints()
		n:SetPoint("CENTER", self.parent, "TOPLEFT", n.cx, y0 - size / 2)
		n:Show()
		if i > 1 then
			local l = self:Line(i - 1)
			l:ClearAllPoints()
			l:SetPoint("LEFT", self.parent, "TOPLEFT", x0 + (i - 2) * step + size / 2, y0 - size / 2)
			l:SetSize(step, 3)
			l:Show()
		end
	end
	for i = #spells + 1, #self.nodes do self.nodes[i]:Hide() end
	for i = math.max(#spells, 1), #self.lines do self.lines[i]:Hide() end

	-- "repeats" bracket under the looping part
	if not self.loopLine then
		self.loopLine = self.parent:CreateTexture(nil, "BORDER")
		self.loopLine:SetColorTexture(0.45, 0.75, 1, 0.9)
		self.loopText = self.parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		self.loopText:SetTextColor(0.45, 0.75, 1)
		self.loopText:SetText("repeats")
	end
	if loopFrom and #spells > 0 then
		local lf = math.max(1, math.min(loopFrom, #spells))
		local left = x0 + (lf - 1) * step + 2
		local right = x0 + (#spells - 1) * step + size - 2
		self.loopLine:ClearAllPoints()
		-- below the step numbers, leaving room for the enlarged current step
		self.loopLine:SetPoint("TOPLEFT", self.parent, "TOPLEFT", left, y0 - size * 1.25 - 14)
		self.loopLine:SetSize(math.max(right - left, 4), 2)
		self.loopLine:Show()
		self.loopText:ClearAllPoints()
		self.loopText:SetPoint("LEFT", self.loopLine, "RIGHT", 4, 0)
		self.loopText:Show()
	else
		self.loopLine:Hide()
		self.loopText:Hide()
	end
	self.loopFrom = loopFrom
	self:SetStates(nil)
	return #spells > 0 and (#spells * step - gap) or 0
end

-- current: index of the step to press now (nil = plain display, all idle)
function Chain:SetStates(current, flashWrong)
	local size = self.size
	for i = 1, #self.spells do
		local n = self.nodes[i]
		local state = not current and "idle" or (i < current and "done") or (i == current and "current") or "next"
		local isCur = state == "current"
		local iconSize = isCur and size * 1.25 or size
		n:SetSize(iconSize, iconSize)
		n.icon:SetSize(iconSize - 4, iconSize - 4)
		n.ring:SetSize(iconSize + 4, iconSize + 4)
		n.icon:SetDesaturated(state == "done" or n.unknown and true or false)
		if n.unknown then
			n:SetAlpha(0.3)
			n.num:SetTextColor(1, 0.3, 0.3)
		else
			n:SetAlpha(state == "done" and 0.3 or (state == "next" and 0.8 or 1))
			if self.keybinds then n.num:SetTextColor(1, 1, 1) else n.num:SetTextColor(1, 0.82, 0) end
		end

		local c
		if isCur then c = flashWrong and COLOR.wrong or COLOR.current
		end -- used steps just fade (no ring)
		if c then
			n.ring:SetColorTexture(c[1], c[2], c[3], 1)
			n.ring:Show()
		else
			n.ring:Hide()
		end
		if isCur and not flashWrong then n.pulse:Play() else n.pulse:Stop() end

		if i > 1 then
			local l = self.lines[i - 1]
			local lc = COLOR.line
			local la = (current and i <= current) and 0.35 or 0.9 -- faded behind you
			l:SetColorTexture(lc[1], lc[2], lc[3], la)
		end
	end
end

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------

local Tracker = { step = 1, finished = false }
ns.Tracker = Tracker

local hud, chain, title, status
local ICON, GAP, PAD, POTION = 36, 14, 10, 30

-- Three looks (/rb look):
--   classic   the original: dark backdrop, rotation name and step counter on
--             top, "repeats" bracket
--   minimal   fully transparent, just the icons with your keys under them
--   conveyor  transparent too: the spell to press stays in the middle, the
--             next few on the right, your last few casts greyed on the left;
--             each cast slides them all one place left (the son's "B+")
local BELTS = { conveyor = true, compact = true }
local function Classic() return ns.db.hud.style ~= "minimal" and not BELTS[ns.db.hud.style] end
Tracker.Classic = Classic
-- (both belt looks: "conveyor" and the short "compact" one)
local function Conveyor() return BELTS[ns.db.hud.style] or false end
Tracker.Conveyor = Conveyor
Tracker.LOOKS = { "classic", "minimal", "conveyor", "compact" }

-- The watch row (long buffs, Watch.lua) sits above the rotation when you
-- know any of them.
local WATCH, WGAP = 22, 6
local watchItems, watchIcons, watchTicker = {}, {}, nil
-- Height the watch row adds inside the HUD (classic only: the minimal look
-- puts it just above the HUD's top edge).
local function WatchRow() return (#watchItems > 0 and Classic()) and (WATCH + 8) or 0 end
local function WatchWidth() return #watchItems > 0 and (#watchItems * (WATCH + WGAP) - WGAP) or 0 end

-- Icons start this far below the top edge (classic leaves a title row).
local function Top() return (Classic() and -26 or -6) - WatchRow() end
local function Height() return (Classic() and (26 + ICON * 1.25 + 34) or (6 + ICON * 1.25 + 20)) + WatchRow() end

-- Narrowest the HUD may be: classic fits its title and step counter side by side.
local function MinWidth()
	local ww = WatchWidth() + PAD * 2
	if not Classic() then return math.max(60, ww) end
	local tw = title and title:GetStringWidth() or 0
	local sw = status and status:GetStringWidth() or 0
	return math.max(160, ww, (tonumber(tw) or 0) + (tonumber(sw) or 0) + PAD * 3)
end

local function ApplyBackground(hover)
	if not hud then return end
	local a
	if Classic() then
		a = ns.db.hud.locked and 0.2 or 0.45
	else
		-- Transparent; a faint backdrop on mouseover while unlocked, so you
		-- can find and drag it.
		a = (hover and not ns.db.hud.locked) and 0.3 or 0
	end
	hud.bg:SetColorTexture(0, 0, 0, a)
end

-- Labels under the icons: the key you press for that spell, in every look
-- and mode (the user asked; the Build profiles editor keeps step numbers).
-- Blank when the spell isn't on an action bar.
local function ApplyLabels()
	if not chain then return end
	chain.keybinds = true
	local font = _G[chain.keybinds and "NumberFontNormal" or "GameFontNormalSmall"]
	for _, n in ipairs(chain.nodes) do
		if font and n.num.SetFontObject then n.num:SetFontObject(font) end
	end
	title:SetShown(Classic())
	status:SetShown(Classic())
end

local function SavePosition()
	local point, _, relPoint, x, y = hud:GetPoint(1)
	ns.db.hud.point = { point, relPoint, x, y }
end

local function CreateHUD()
	hud = CreateFrame("Frame", "RotationBuilderHUD", UIParent)
	hud:SetFrameStrata("MEDIUM")
	hud:SetClampedToScreen(true)
	hud:SetMovable(true)
	hud:RegisterForDrag("LeftButton")
	hud:SetScript("OnDragStart", function(self) if not ns.db.hud.locked then self:StartMoving() end end)
	hud:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)

	local bg = hud:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	hud.bg = bg
	hud:SetScript("OnEnter", function() ApplyBackground(true) end)
	hud:SetScript("OnLeave", function() ApplyBackground(false) end)

	-- Rotation name and step counter (classic look only)
	title = hud:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", PAD, -6)
	status = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("TOPRIGHT", -PAD, -7)

	chain = ns.NewChain(hud, ICON, GAP)
	ApplyLabels()
	ApplyBackground()

	-- Potion reminders (dynamic mode): health and mana, left of the spells.
	hud.potions = {}
	for _, kind in ipairs({ "health", "mana" }) do
		local b = CreateFrame("Frame", nil, hud)
		b:SetSize(POTION, POTION)
		b.ring = b:CreateTexture(nil, "BACKGROUND")
		b.ring:SetSize(POTION + 4, POTION + 4)
		b.ring:SetPoint("CENTER")
		if kind == "health" then b.ring:SetColorTexture(1, 0.15, 0.15, 1) else b.ring:SetColorTexture(0.2, 0.5, 1, 1) end
		AddCircleMask(b, b.ring)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(POTION - 4, POTION - 4)
		b.icon:SetPoint("CENTER")
		AddCircleMask(b, b.icon)
		b.key = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		b.key:SetPoint("TOP", b, "BOTTOM", 0, -1)
		b:Hide()
		hud.potions[kind] = b
	end

	-- Stop-a-cast icon (Hammer of Justice, Shield Bash...): just left of the
	-- rotation while an enemy's cast can be stopped (Alerts.lua spots it).
	-- It's extra: your place in the rotation doesn't change.
	local S = ICON * 1.25
	local st = CreateFrame("Frame", nil, hud)
	st:SetSize(S, S)
	st.ring = st:CreateTexture(nil, "BACKGROUND")
	st.ring:SetSize(S + 6, S + 6)
	st.ring:SetPoint("CENTER")
	st.ring:SetColorTexture(1, 0.2, 0.15, 1)
	AddCircleMask(st, st.ring)
	st.icon = st:CreateTexture(nil, "ARTWORK")
	st.icon:SetSize(S - 4, S - 4)
	st.icon:SetPoint("CENTER")
	AddCircleMask(st, st.icon)
	st.key = st:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	st.key:SetPoint("TOP", st, "BOTTOM", 0, -1)
	st.pulse = st.ring:CreateAnimationGroup()
	st.pulse:SetLooping("BOUNCE")
	local pa = st.pulse:CreateAnimation("Alpha")
	pa:SetFromAlpha(1)
	pa:SetToAlpha(0.3)
	pa:SetDuration(0.3)
	st:Hide()
	hud.stop = st

	-- Survival icon (Survival.lua): same shape, green ring, shown when your
	-- health is low. Also extra: the rotation keeps its place. One icon per
	-- health band stacked in the same spot (the most urgent on top): the
	-- game fades each in below its threshold, since addons can't read your
	-- health in a fight.
	local sv = CreateFrame("Frame", nil, hud)
	sv:SetSize(S, S)
	sv.bands = {}
	for i, level in ipairs({ "low", "danger", "critical" }) do
		local b = CreateFrame("Frame", nil, sv)
		b:SetAllPoints(sv)
		if b.SetFrameLevel and sv.GetFrameLevel then b:SetFrameLevel(sv:GetFrameLevel() + i) end
		b.ring = b:CreateTexture(nil, "BACKGROUND")
		b.ring:SetSize(S + 6, S + 6)
		b.ring:SetPoint("CENTER")
		b.ring:SetColorTexture(0.2, 1, 0.35, 1)
		AddCircleMask(b, b.ring)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(S - 4, S - 4)
		b.icon:SetPoint("CENTER")
		AddCircleMask(b, b.icon)
		b.key = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		b.key:SetPoint("TOP", b, "BOTTOM", 0, -1)
		b.pulse = b.ring:CreateAnimationGroup()
		b.pulse:SetLooping("BOUNCE")
		local spa = b.pulse:CreateAnimation("Alpha")
		spa:SetFromAlpha(1)
		spa:SetToAlpha(0.3)
		spa:SetDuration(0.3)
		b:Hide()
		sv.bands[level] = b
	end
	sv:Hide()
	hud.save = sv

	ns.Swing.Attach(hud) -- auto attack line under the window

	local p = ns.db.hud.point
	hud:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	hud:SetScale(ns.db.hud.scale or 1)
	hud:Hide()
end

local function ApplyLock()
	if not hud then return end
	local locked = ns.db.hud.locked
	hud:EnableMouse(not locked)
	ApplyBackground()
	local all = {}
	for _, n in ipairs(chain.nodes) do all[#all + 1] = n end
	for _, n in ipairs(watchIcons) do all[#all + 1] = n end
	for _, n in ipairs(all) do
		-- Locked: clicks go through to the world, but hovering still shows
		-- the spell tooltip (where the client can split the two).
		if locked and n.SetMouseClickEnabled and n.SetMouseMotionEnabled then
			n:EnableMouse(true)
			n:SetMouseClickEnabled(false)
			n:SetMouseMotionEnabled(true)
		else
			n:EnableMouse(not locked)
			if n.SetMouseClickEnabled then n:SetMouseClickEnabled(not locked) end
		end
	end
end
Tracker.ApplyLock = ApplyLock

---------------------------------------------------------------------------
-- Watch row: long buffs (Watch.lua) above the rotation
---------------------------------------------------------------------------

local WATCH_STATE_TEXT = {
	missing = "Missing: cast it before your next pull.",
	low = "About to run out: recast it before your next pull.",
	up = "Up.",
	unknown = "The game hides your buffs from addons right now.",
}

local function WatchIcon(i)
	local b = watchIcons[i]
	if b then return b end
	b = CreateFrame("Button", nil, hud)
	b:SetSize(WATCH, WATCH)
	b:SetFrameLevel(hud:GetFrameLevel() + 2)
	b.ring = b:CreateTexture(nil, "BACKGROUND")
	b.ring:SetSize(WATCH + 4, WATCH + 4)
	b.ring:SetPoint("CENTER")
	AddCircleMask(b, b.ring)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(WATCH - 2, WATCH - 2)
	b.icon:SetPoint("CENTER")
	AddCircleMask(b, b.icon)
	b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.time:SetPoint("BOTTOM", b, "BOTTOM", 0, -2)
	b.pulse = b.ring:CreateAnimationGroup()
	b.pulse:SetLooping("BOUNCE")
	local a = b.pulse:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.3)
	a:SetDuration(0.6)
	b:SetScript("OnEnter", function(self)
		if self.supply then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local head, body = ns.Supplies.Tooltip(self.supply, self.state, self.count or 0)
			GameTooltip:SetText(head, 1, 0.82, 0)
			GameTooltip:AddLine(body, 0.6, 0.8, 1, true)
			GameTooltip:Show()
			return
		end
		if not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		ns.SetStepTooltip(GameTooltip, self.spellID)
		GameTooltip:AddLine("Watched buff (not a rotation step). " .. (WATCH_STATE_TEXT[self.state] or ""), 0.6, 0.8, 1, true)
		if self.note then GameTooltip:AddLine(self.note, 0.6, 0.8, 1, true) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	watchIcons[i] = b
	return b
end

-- Redraw the watch icons' states (missing / about to run out / up).
function Tracker.UpdateWatch()
	if not hud or not ns.Watch then return end
	for i, item in ipairs(watchItems) do
		local b = watchIcons[i]
		local state, id, left = ns.Watch.State(item)
		b.state, b.spellID, b.note, b.supply = state, id, item.entry.note, item.supply
		if item.supply then
			-- (left = how many you have; the icon is the item, or a stand-in when none)
			b.spellID, b.count = nil, left
			b.icon:SetTexture(id and ns.SpellIcon(id) or item.supply.tex)
			b.time:SetText(state == "missing" and "!" or tostring(left or ""))
		else
			b.icon:SetTexture(ns.SpellIcon(id))
			b.time:SetText((state == "missing" or state == "wrong") and "!" or ns.Watch.FormatLeft(left))
		end
		if state == "fine" then b:Hide() else b:Show() end
		if state == "missing" or state == "low" or state == "wrong" then
			if state == "wrong" then b.ring:SetColorTexture(0.9, 0.1, 0.1, 1)
			elseif state == "missing" then b.ring:SetColorTexture(1, 0.35, 0.1, 1) else b.ring:SetColorTexture(1, 0.82, 0, 1) end
			b.ring:Show()
			b.pulse:Play()
			b.icon:SetDesaturated(false)
			b:SetAlpha(1)
		else
			b.ring:Hide()
			b.pulse:Stop()
			b.icon:SetDesaturated(false)
			b:SetAlpha(state == "up" and 0.5 or 0.8)
		end
	end
	Tracker.PlaceWatchAgain() -- (close the gaps left by hidden icons)
end

-- Right-justify the watch icons over the spells: `right` is the x of the
-- last spell's right edge. Minimal look: just above the HUD's top edge;
-- classic: in their own row under the title.
-- Hidden icons (a buff you shouldn't have that's off, supplies you have
-- enough of) take no space.
local lastRight
local function PlaceWatch(right)
	lastRight = right
	local y = Classic() and -24 or (WATCH + 8)
	right = math.max(right or 0, PAD + WatchWidth())
	local shown = {}
	for i = 1, #watchItems do
		if watchIcons[i]:IsShown() then shown[#shown + 1] = watchIcons[i] end
	end
	local n = #shown
	for i, b in ipairs(shown) do
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", hud, "TOPLEFT", right - (n - i) * (WATCH + WGAP), y)
	end
end
function Tracker.PlaceWatchAgain() if hud then PlaceWatch(lastRight) end end

-- Which buffs to watch. Call before sizing the HUD.
local function LayoutWatch()
	watchItems = ns.Watch and ns.Watch.Entries() or {}
	for i = 1, #watchItems do WatchIcon(i):Show() end
	for i = #watchItems + 1, #watchIcons do watchIcons[i]:Hide() end
	PlaceWatch()
	Tracker.UpdateWatch()
	-- Recount the time left once a second while it's on screen.
	if not watchTicker then
		watchTicker = CreateFrame("Frame", nil, hud)
		local acc = 0
		watchTicker:SetScript("OnUpdate", function(_, dt)
			acc = acc + dt
			if acc >= 1 then acc = 0; Tracker.UpdateWatch() end
		end)
	end
end
Tracker.LayoutWatch = LayoutWatch
function Tracker._Watch() return watchItems, watchIcons end -- (for the tests)

-- The steps the tracker shows. With the RotationBuilder window open you see
-- every step (unusable ones dimmed and skipped); with it closed, only the
-- spells you know and the items you carry.
Tracker.seq, Tracker.map, Tracker.unknown = {}, {}, {}

local function BuildView(profile)
	local seq, map, unknown = {}, {}, {}
	local full = ns.UI and ns.UI.IsOpen and ns.UI.IsOpen()
	for i, id in ipairs(profile and profile.spells or {}) do
		local known = ns.Profiles.Knows(id)
		-- Long buffs (Blessings, Auras, ...) live in the watch row instead.
		local watched = ns.Watch and ns.Watch.IsWatched(id)
		if (full or known) and not watched then
			seq[#seq + 1] = id
			map[#seq] = i
			unknown[#seq] = not known or nil
		end
	end
	local loopFrom
	if profile and profile.loop and #seq > 0 then
		loopFrom = #seq
		for i = 1, #seq do
			if map[i] >= (profile.loopFrom or 1) then loopFrom = i; break end
		end
	end
	Tracker.seq, Tracker.map, Tracker.unknown, Tracker.loopFrom = seq, map, unknown, loopFrom
end

---------------------------------------------------------------------------
-- DoT awareness: a damage-over-time step is skipped while your debuff is
-- still on the target, so the rotation comes back to it only when it drops.
---------------------------------------------------------------------------

-- Known DoTs: rank 1 ID -> base duration in seconds (matched by name, so
-- every rank counts). Others are learned: a rotation spell that leaves your
-- debuff on the target is a DoT. Real durations are learned whenever the
-- game lets us read the debuff.
local SEED_DOTS = {
	[348] = 15, [172] = 12, [980] = 24, [18265] = 30, -- Immolate, Corruption, Agony, Siphon Life
	[772] = 9,                                        -- Rend
	[589] = 18, [8921] = 9, [5570] = 12, [1978] = 15, -- SW: Pain, Moonfire, Insect Swarm, Serpent Sting
	[8050] = 12,                                      -- Flame Shock
	[9904] = 9, [1079] = 12, [1735] = 30,             -- Rake, Rip, Demoralizing Roar (IDs Forever has)
}
-- Debuffs that stack (Lacerate, up to 5): never treated as a DoT to wait on,
-- or the rotation would stop at one stack.
local STACKING = { 1328617, 414644 } -- Lacerate (Forever talent)
local DEFAULT_DURATION = 12
local seedNames, stackNames -- name -> base duration; name -> true

local function Seeds()
	if not seedNames then
		seedNames, stackNames = {}, {}
		for id, dur in pairs(SEED_DOTS) do seedNames[ns.SpellName(id)] = dur end
		for _, id in ipairs(STACKING) do stackNames[ns.SpellName(id)] = true end
	end
	return seedNames
end

local function IsDot(id)
	if ns.IsItem(id) then return false end
	local name = ns.SpellName(id)
	if Seeds() and stackNames[name] then return false end
	return Seeds()[name] ~= nil or (ns.db.dots and ns.db.dots[name]) or false
end
Tracker.IsDot = IsDot

local function Duration(name)
	local learned = ns.db.dotDur and ns.db.dotDur[name]
	return learned or Seeds()[name] or DEFAULT_DURATION
end

-- Look for your debuff on the target.
-- Returns true/false (plus duration and expiry time when readable), or nil
-- if the game hides debuff info from addons right now.
local function MyDebuffOnTarget(name)
	if not UnitExists("target") then return false end
	for i = 1, 40 do
		local auraName, dur, expires
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "target", i, "HARMFUL|PLAYER")
			if not ok then return nil end
			if a then auraName, dur, expires = a.name, a.duration, a.expirationTime end
		elseif UnitAura then
			local ok, n, _, _, _, d, e = pcall(UnitAura, "target", i, "HARMFUL|PLAYER")
			if not ok then return nil end
			auraName, dur, expires = n, d, e
		else
			return nil
		end
		if auraName == nil then return false end
		if not ns.Readable(auraName) then return nil end
		if auraName == name then
			local function num(v) return (ns.Readable(v) and type(v) == "number" and v > 0) and v or nil end
			return true, num(dur), num(expires)
		end
	end
	return false
end

-- Timer fallback: when each DoT was cast on which target.
local dotCasts = {} -- [targetKey][name] = time cast

local function TargetKey()
	local g = UnitGUID("target")
	return ns.Readable(g) and g or "target"
end

-- Tracker.ahead: seconds until the cast in progress lands. A DoT that runs
-- out before then counts as already gone, so it's prompted in time.
Tracker.ahead = 0

-- Re-apply a DoT once it has this many seconds or less left (clipping the
-- last tick is better than letting it drop).
local REFRESH = 2

local function TimerUp(name)
	local t = dotCasts[TargetKey()]
	t = t and t[name]
	return t ~= nil and (GetTime() + Tracker.ahead - t) < Duration(name) - REFRESH
end

-- Skip this DoT step? Only with a live enemy targeted.
local function DotUp(id)
	if not id or not IsDot(id) then return false end
	if not (UnitCanAttack("player", "target") and not UnitIsDead("target")) then return false end
	local name = ns.SpellName(id)
	local up, _, expires = MyDebuffOnTarget(name)
	if up == true then
		Tracker.auraMode = "read" -- we can see our debuffs: trust what we read
		if expires and expires - GetTime() <= Tracker.ahead + REFRESH then return false end
		return true
	end
	if up == false and Tracker.auraMode == "read" then return false end
	-- Hidden, or we've never actually seen one of our debuffs (the list may
	-- just come back empty): time it instead.
	Tracker.auraMode = "timer"
	return TimerUp(name)
end

-- After casting a rotation spell: start its timer, and check whether it left
-- a debuff. If so, remember it as a DoT and how long it lasts (saved per account).
local function LearnDot(id)
	if ns.IsItem(id) then return end
	local name = ns.SpellName(id)
	local key = TargetKey()
	if IsDot(id) then
		dotCasts[key] = dotCasts[key] or {}
		dotCasts[key][name] = GetTime()
	end
	if not C_Timer then return end
	C_Timer.After(0.8, function()
		if TargetKey() ~= key then return end
		local up, dur = MyDebuffOnTarget(name)
		if up and not (Seeds() and stackNames[name]) then
			ns.db.dots = ns.db.dots or {}
			ns.db.dotDur = ns.db.dotDur or {}
			if not IsDot(id) then
				ns.db.dots[name] = true
				dotCasts[key] = dotCasts[key] or {}
				dotCasts[key][name] = GetTime() - 0.8
			end
			if dur then ns.db.dotDur[name] = dur end
		end
	end)
end

local function ClearDotTimers() wipe(dotCasts) end
Tracker.ClearDotTimers = ClearDotTimers

---------------------------------------------------------------------------
-- Conditional steps: Revenge (after a block/dodge/parry), Overpower (after a
-- dodge), Execute (under 20%), Shield Block (needs a shield and Defensive
-- Stance), Charge (out of combat only). When the game says a step can't be
-- used right now for any reason other than missing Rage/mana, it's skipped
-- instead of stalling the rotation.
---------------------------------------------------------------------------

-- Spells that light up on their own; pressing one out of order isn't a mistake.
local REACTIVE = { 6572, 7384, 5308, 20230, 14251, 19306, 1495 } -- Revenge, Overpower, Execute, Retaliation, Riposte, Counterattack, Mongoose Bite
local reactiveNames

local function IsReactive(id)
	if ns.IsItem(id) then return false end
	if not reactiveNames then
		reactiveNames = {}
		for _, r in ipairs(REACTIVE) do reactiveNames[ns.SpellName(r)] = true end
	end
	return reactiveNames[ns.SpellName(id)] or false
end
Tracker.IsReactive = IsReactive

-- True when the game says this spell can't be cast right now (proc not up,
-- wrong stance, no shield, in combat for Charge), but not for lack of
-- Rage/mana: those steps wait. Unknown or unreadable answers count as usable.
local function NotNow(id)
	if not id or ns.IsItem(id) then return false end
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return false end
	-- By name: rotations store rank 1, and the game may only answer for the
	-- rank you actually have.
	local name = ns.SpellName(id)
	if name:find("^spell:") then return false end
	local ok, usable, noPower = pcall(fn, name)
	if not ok or not ns.Readable(usable) then return false end
	if usable then return false end
	if noPower and ns.Readable(noPower) then return false end
	return true
end
Tracker.NotNow = NotNow

-- Not enough mana for this step (casters only: Rage and Energy come back
-- quickly, so those steps wait). Then the rotation says melee instead.
-- The game's own "not enough power" answer first; else, when your mana and
-- the spell's cost can both be read, compare them. Unknown = affordable.
local AUTO_ATTACK = 6603
Tracker.AUTO_ATTACK = AUTO_ATTACK
-- What to press while out of mana: the wand (Shoot) when you have one, which
-- is free damage for warlocks, mages and priests; else melee.
local WAND = 5019
local function OomPress()
	if ns.Profiles.Knows(WAND) then
		local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
		local ok, usable = true, true
		if fn then ok, usable = pcall(fn, ns.SpellName(WAND)) end
		if ok and (not ns.Readable(usable) or usable) then return WAND end
	end
	return AUTO_ATTACK
end
Tracker.OomPress = OomPress
local function OutOfMana(id)
	if not id or ns.IsItem(id) then return false end
	local okT, ptype = pcall(UnitPowerType, "player")
	if not okT or not ns.Readable(ptype) or ptype ~= 0 then return false end
	local name = ns.SpellName(id)
	if name:find("^spell:") then return false end
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if fn then
		local ok, usable, noPower = pcall(fn, name)
		if ok and ns.Readable(usable) then
			if usable then return false end
			return (noPower and ns.Readable(noPower)) and true or false
		end
	end
	local costFn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
	if not costFn then return false end
	local okC, costs = pcall(costFn, name)
	local okP, mana = pcall(UnitPower, "player", 0)
	if not okC or type(costs) ~= "table" or not okP or not ns.Readable(mana) then return false end
	for _, c in ipairs(costs) do
		if ns.Readable(c.type) and c.type == 0 and ns.Readable(c.cost) and type(c.cost) == "number" then
			return mana < c.cost
		end
	end
	return false
end
Tracker.OutOfMana = OutOfMana

-- On a real cooldown (not just the global cooldown)? Skipped then, so a
-- 1 min Bloodrage or a 2 min trinket doesn't hold up the next pull; it comes
-- back on a later pass. A cooldown about to finish (under a second) waits.
local GCD_MAX, WAIT_UNDER = 1.6, 1.0

-- The game can hide cooldowns in a fight. Then: your last cast of it plus
-- its cooldown (learned whenever it could be read, else the game's base
-- cooldown, else these classic values).
local lastCastAt = {} -- spell name -> GetTime() of your last cast
Tracker.lastCastAt = lastCastAt

-- Your last few casts of each spell, for summons that stack up to a limit
-- (Summon Hawk: 2 hawks, 18 sec each).
local castLog = {} -- spell name -> { GetTime(), ... }, newest last, at most 4
Tracker.castLog = castLog
function Tracker.LogCast(name, at)
	if not name then return end
	local log = castLog[name] or {}
	castLog[name] = log
	log[#log + 1] = at or GetTime()
	if #log > 4 then table.remove(log, 1) end
end
-- Casts of this spell in the last `dur` seconds, and when the oldest of
-- them runs out.
function Tracker.RecentCasts(name, dur)
	local now, n, ends = GetTime(), 0, nil
	for _, t in ipairs(castLog[name] or {}) do
		if t + dur > now then
			n = n + 1
			ends = ends and math.min(ends, t + dur) or (t + dur)
		end
	end
	return n, ends
end
local KNOWN_CD = { [853] = 60, [498] = 300, [633] = 3600, [20271] = 10, [1022] = 300 }

local function HiddenCooldownLeft(id, name)
	local t = lastCastAt[name]
	if not t then return 0 end
	local cd = ns.db.cd and ns.db.cd[name]
	if not cd and GetSpellBaseCooldown then
		local ok, ms = pcall(GetSpellBaseCooldown, id)
		if ok and ns.Readable(ms) and type(ms) == "number" and ms > GCD_MAX * 1000 then cd = ms / 1000 end
	end
	cd = cd or KNOWN_CD[id]
	if not cd then return 0 end
	return math.max(t + cd - GetTime(), 0)
end

local function CooldownLeft(id)
	local ok, start, duration
	if ns.IsItem(id) then
		local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
		if not fn then return 0 end
		ok, start, duration = pcall(fn, -id)
	else
		local name = ns.SpellName(id)
		if name:find("^spell:") then return 0 end
		if C_Spell and C_Spell.GetSpellCooldown then
			local info
			ok, info = pcall(C_Spell.GetSpellCooldown, name)
			if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
		elseif GetSpellCooldown then
			ok, start, duration = pcall(GetSpellCooldown, name)
		end
	end
	local spell = not ns.IsItem(id)
	if not ok then return 0 end -- (no cooldown API, or it failed)
	if not (ns.Readable(start) and ns.Readable(duration))
		or type(start) ~= "number" or type(duration) ~= "number" then
		return spell and HiddenCooldownLeft(id, ns.SpellName(id)) or 0
	end
	if start <= 0 or duration <= GCD_MAX then return 0 end -- ready, or only the GCD
	if spell and ns.db.cd then ns.db.cd[ns.SpellName(id)] = duration end -- (for when it's hidden)
	return math.max(start + duration - GetTime(), 0)
end

local function OnCooldown(id)
	if not id then return false end
	return CooldownLeft(id) > WAIT_UNDER
end
Tracker.OnCooldown = OnCooldown

-- Self buffs: skipped while you already have them (Battle Shout lasts two
-- minutes, so it isn't re-cast every pull).
local SELF_BUFFS = {
	6673, 13165,                -- Battle Shout, Aspect of the Hawk
	21084, 20375, 21082,        -- Seal of Righteousness / Command / the Crusader
	1311649,                    -- Seal of Fury (WoW Forever)
	19740, 25780,               -- Blessing of Might, Righteous Fury
}
local buffNames

-- When the game hides your buffs (in a fight): a buff you cast counts as up
-- for its duration. Seals last 30 s, or until a Judgement uses them up.
local BUFF_SECS = { [6673] = 120, [19740] = 300, [25780] = 1800, [13165] = math.huge }
local SEALS = { 21084, 20375, 21082, 1311649 }
local function CastBuffUp(id, name)
	local t = lastCastAt[name]
	if not t then return false end
	local isSeal = false
	for _, s in ipairs(SEALS) do if ns.SpellName(s) == name then isSeal = true; break end end
	if isSeal then
		local j = lastCastAt[ns.SpellName(20271)] -- Judgement
		if j and j >= t then return false end
		-- another Seal since replaces this one (only one at a time)
		for _, s in ipairs(SEALS) do
			local other = ns.SpellName(s)
			if other ~= name and lastCastAt[other] and lastCastAt[other] > t then return false end
		end
	end
	local secs = BUFF_SECS[id] or (isSeal and 30) or 0
	return GetTime() - t < secs
end

-- Druid forms: a form step is skipped while you're in that form (casting it
-- again would shift you out). The game tells which form is active.
local FORMS = { 768, 5487, 9634, 24858 } -- Cat, Bear, Dire Bear, Moonkin
local formNames
local function InThatForm(name)
	if not formNames then
		formNames = {}
		for _, f in ipairs(FORMS) do formNames[ns.SpellName(f)] = true end
	end
	if not formNames[name] then return nil end
	local active = ns.ActiveFormSpell()
	return active ~= nil and ns.SpellName(active) == name
end

local function BuffUp(id)
	if not id or ns.IsItem(id) then return false end
	local inForm = InThatForm(ns.SpellName(id))
	if inForm ~= nil then return inForm end
	if not buffNames then
		buffNames = {}
		for _, b in ipairs(SELF_BUFFS) do buffNames[ns.SpellName(b)] = true end
	end
	local name = ns.SpellName(id)
	if not buffNames[name] then return false end
	for i = 1, 40 do
		local auraName
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok then return CastBuffUp(id, name) end
			if not a then return false end
			auraName = a.name
		elseif UnitAura then
			local ok, n = pcall(UnitAura, "player", i, "HELPFUL")
			if not ok then return CastBuffUp(id, name) end
			if n == nil then return false end
			auraName = n
		else
			return false
		end
		if not ns.Readable(auraName) then return CastBuffUp(id, name) end
		if auraName == name then return true end
	end
	return false
end
Tracker.BuffUp = BuffUp

-- Shaman totems (rank 1 IDs, matched by name): their element's totem slot
-- (1 Fire, 2 Earth, 3 Water, 4 Air) and how long rank 1 lasts. A totem step
-- is skipped while any totem of its element is down: dropping a new one
-- would replace it. GetTotemInfo answers that; when the game hides it, your
-- last cast of a totem of that element plus its duration stands in.
local TOTEMS = {
	[3599] = { 1, 30 }, [1535] = { 1, 5 }, [8190] = { 1, 20 }, [8227] = { 1, 120 },  -- Searing, Fire Nova, Magma, Flametongue
	[8181] = { 1, 120 },                                                          -- Frost Resistance
	[8071] = { 2, 120 }, [8075] = { 2, 120 }, [5730] = { 2, 15 }, [2484] = { 2, 45 }, -- Stoneskin, Strength of Earth, Stoneclaw, Earthbind
	[8143] = { 2, 120 },                                                          -- Tremor
	[5394] = { 3, 60 }, [5675] = { 3, 60 }, [8184] = { 3, 120 },                      -- Healing Stream, Mana Spring, Fire Resistance
	[8166] = { 3, 120 }, [8170] = { 3, 120 },                                       -- Poison / Disease Cleansing
	[8512] = { 4, 120 }, [8835] = { 4, 120 }, [10595] = { 4, 120 }, [8177] = { 4, 45 }, -- Windfury, Grace of Air, Nature Resistance, Grounding
}
local totemByName
local function TotemInfo(id)
	if not id or ns.IsItem(id) then return nil end
	if not totemByName then
		totemByName = {}
		for sid, t in pairs(TOTEMS) do
			local n = ns.SpellName(sid)
			if not n:find("^spell:") then totemByName[n] = { slot = t[1], secs = t[2] } end
		end
	end
	return totemByName[ns.SpellName(id)]
end

local function TotemUp(id)
	local t = TotemInfo(id)
	if not t then return false end
	if GetTotemInfo then
		local ok, have = pcall(GetTotemInfo, t.slot)
		if ok and ns.Readable(have) then return have and true or false end
	end
	-- hidden: the newest totem of this element you cast, if it hasn't run out
	local now = GetTime()
	for n, o in pairs(totemByName) do
		local at = o.slot == t.slot and lastCastAt[n]
		if at and now - at < o.secs then return true end
	end
	return false
end
Tracker.TotemUp = TotemUp

-- Totems that don't pay for themselves in a short solo fight: skipped unless
-- you're grouped or the target is an elite or boss. Strength of Earth rank 1
-- is 7 Strength: about 1 damage a second for 25 mana, so it needs some 27
-- seconds to match a shock's damage per mana, and half of the level 20-21
-- solo fights logged were over in 7. Hidden answers never skip it.
local LONG_FIGHT_ONLY = { 8075 }
local LONG_FIGHT = { elite = true, rareelite = true, worldboss = true }
local longByName

local function NotWorth(id)
	if not id or ns.IsItem(id) then return false end
	if not longByName then
		longByName = {}
		for _, sid in ipairs(LONG_FIGHT_ONLY) do longByName[ns.SpellName(sid)] = true end
	end
	if not longByName[ns.SpellName(id)] then return false end
	if IsInGroup and IsInGroup() then return false end
	if not UnitExists("target") then return true end
	if not UnitClassification then return false end
	local ok, c = pcall(UnitClassification, "target")
	if not ok or not ns.Readable(c) or type(c) ~= "string" then return false end
	return not LONG_FIGHT[c]
end
Tracker.NotWorth = NotWorth

-- Following along (shamans, for now): their steps all skip themselves while
-- they're ticking, standing or recharging, so a cast out of order counts and
-- the rotation picks up from the top of the loop instead of flashing red and
-- waiting. A totem step you cast past is dropped until the fight ends, unless
-- you cast it after all.
local passed = {} -- totem name -> true
Tracker.passed = passed
local function Follows() return select(2, UnitClass("player")) == "SHAMAN" end
Tracker.Follows = Follows

local function Passed(id)
	if not id or ns.IsItem(id) or not next(passed) then return false end
	return passed[ns.SpellName(id)] == true
end
Tracker.Passed = Passed

-- A DoT or totem you cast this moment: the game may not list it yet.
local function JustCast(id)
	if not id or ns.IsItem(id) or not Follows() then return false end
	local at = lastCastAt[ns.SpellName(id)]
	return at ~= nil and GetTime() - at < 1 and (IsDot(id) or TotemInfo(id) ~= nil)
end

-- Spells that only work on some creature types (Exorcism, Holy Wrath: Undead
-- and Demons). Skipped against anything else; shown when the type can't be read.
local CREATURE_ONLY = { [879] = { "Undead", "Demon" }, [2812] = { "Undead", "Demon" } }
local creatureByName

local function WrongCreature(id)
	if not id or ns.IsItem(id) then return false end
	if not creatureByName then
		creatureByName = {}
		for sid, types in pairs(CREATURE_ONLY) do creatureByName[ns.SpellName(sid)] = types end
	end
	local types = creatureByName[ns.SpellName(id)]
	if not types or not UnitExists("target") then return false end
	local ok, ct = pcall(UnitCreatureType, "target")
	if not ok or not ns.Readable(ct) or type(ct) ~= "string" then return false end
	for _, t in ipairs(types) do
		if ct == t then return false end
	end
	return true
end
Tracker.WrongCreature = WrongCreature

-- Area spells (Consecration) against a single enemy: skipped (Enemies.lua).
local function TooFew(id)
	if not id or ns.IsItem(id) or not ns.Enemies then return false end
	return ns.Enemies.TooFew(id)
end
Tracker.TooFew = TooFew

-- Range (hunters): melee steps only when you're in melee range, and a shot
-- is skipped when the target is inside its minimum range. Just too far for a
-- shot keeps it (walk in). Unknown range never skips anything.
-- Raptor Strike, Mongoose Bite, Wing Clip ask the game about the target;
-- Immolation Trap has no target range and goes by "are you in melee".
local MELEE_STEPS = { 2973, 1495, 2974, 13795 }
local MELEE_PROBES = { 1495, 2974 } -- what tells you're in melee (see InMelee)
local meleeByName
local function IsMeleeStep(id)
	if not id or ns.IsItem(id) then return false end
	if not meleeByName then
		meleeByName = {}
		for _, sid in ipairs(MELEE_STEPS) do meleeByName[ns.SpellName(sid)] = true end
	end
	return meleeByName[ns.SpellName(id)] == true
end
Tracker.IsMeleeStep = IsMeleeStep

-- Range for a step: true / false, or nil when the game can't say. Asks by the
-- rank you know (ID), then by name, then the action button holding it (the
-- range the button's red tint comes from).
local function StepRange(id)
	local fn = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
	local name = ns.SpellName(id)
	if fn then
		local known = ns.KnownRank and ns.KnownRank(id) or id
		for _, q in ipairs({ known, name }) do
			local ok, r = pcall(fn, q, "target")
			if ok and ns.Readable(r) and r ~= nil then return r == true or r == 1, "spell" end
		end
	end
	if Tracker.ActionRange then
		local r = Tracker.ActionRange(id)
		if r ~= nil then return r, "action bar" end
	end
	return nil
end
Tracker.StepRange = StepRange

-- Are you in melee range of the target? true / false, or nil when the game
-- can't tell. Also says how it knows (shown in the step tooltips).
local function InMelee()
	if not UnitExists("target") then return nil, "no target" end
	-- Mongoose Bite and Wing Clip: instant strikes with a real 5 yd range.
	-- (Not Raptor Strike: it waits for your next swing, so the game takes it
	-- at any distance and its range answer can't be trusted.)
	for _, sid in ipairs(MELEE_PROBES) do
		local r, how = StepRange(sid)
		if r ~= nil then return r, ns.SpellName(sid) .. " (" .. how .. ")" end
	end
	-- Auto Shot in range means you're past its minimum range: not melee.
	if StepRange(75) == true then return false, "Auto Shot in range" end
	if CheckInteractDistance then
		local ok, r = pcall(CheckInteractDistance, "target", 3)
		if ok and ns.Readable(r) and r ~= nil then return r and true or false, "interact distance" end
	end
	return nil, "the game didn't say"
end
Tracker.InMelee = InMelee

-- Melee steps only once you're known to be in melee range (a hunter at range
-- never sees Raptor Strike, even when the game hides the distance). A shot is
-- skipped only when you're in melee and the game says the target is too
-- close for it; too far keeps it (walk in).
local function WrongRange(id)
	if not id or ns.IsItem(id) or not UnitExists("target") then return false end
	if IsMeleeStep(id) then return InMelee() ~= true end
	if InMelee() ~= true then return false end
	return StepRange(id) == false
end
Tracker.WrongRange = WrongRange

-- Move past steps to skip (not learned, a DoT that's still ticking, or a
-- proc/stance step that can't be used right now); wrap to the loop start at
-- the end. Returns "looped" when it wrapped.
local function Settle()
	local seq, unknown = Tracker.seq, Tracker.unknown
	local function skip(i)
		return unknown[i] or DotUp(seq[i]) or NotNow(seq[i]) or BuffUp(seq[i]) or TotemUp(seq[i]) or OnCooldown(seq[i])
			or WrongCreature(seq[i]) or NotWorth(seq[i]) or TooFew(seq[i]) or WrongRange(seq[i])
			or Passed(seq[i]) or JustCast(seq[i])
	end
	while Tracker.step <= #seq and skip(Tracker.step) do Tracker.step = Tracker.step + 1 end
	if Tracker.step <= #seq then return end
	if Tracker.loopFrom then
		Tracker.step = Tracker.loopFrom
		while Tracker.step <= #seq and skip(Tracker.step) do Tracker.step = Tracker.step + 1 end
		if Tracker.step > #seq then
			-- Everything is ticking or recharging: wait on the first repeating
			-- step the game allows right now (not a buff that's already up);
			-- failing that, the one that comes off cooldown soonest.
			local first, ready, soonest, soonestLeft
			for i = Tracker.loopFrom, #seq do
				if not unknown[i] and not WrongCreature(seq[i]) and not NotWorth(seq[i]) and not Passed(seq[i]) and not TooFew(seq[i]) and not WrongRange(seq[i]) then
					first = first or i
					if not NotNow(seq[i]) and not BuffUp(seq[i]) and not TotemUp(seq[i])
						and not (Follows() and DotUp(seq[i])) then -- (shamans wait on Earth Shock, not a ticking Flame Shock)
						local left = CooldownLeft(seq[i])
						if left <= WAIT_UNDER then ready = ready or i
						elseif not soonestLeft or left < soonestLeft then soonest, soonestLeft = i, left end
					end
				end
			end
			Tracker.step = ready or soonest or first or (#seq + 1)
			if Tracker.step > #seq then Tracker.finished = true; return end
		end
		return "looped"
	end
	Tracker.finished = true
end

-- During a head-to-head test (ABTest.lua): which rotation this pull uses.
-- Classic shows it in the title; minimal in a small label above the HUD.
local testLabel
local function UpdateTestLabel()
	if not hud then return end
	if not testLabel then
		testLabel = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		testLabel:SetPoint("BOTTOMLEFT", hud, "TOPLEFT", PAD, 2)
	end
	local test = ns.AB and ns.AB.Test()
	local cur = ns.AB and ns.AB.Current()
	if test and cur and not Classic() and ns.db.hud.mode ~= "priority" then
		testLabel:SetText(string.format("Test %s: %s", cur == test.a and "A" or "B", cur))
		testLabel:Show()
	else
		testLabel:Hide()
	end
end
Tracker.UpdateTestLabel = UpdateTestLabel

local function UpdateStatus(extra)
	local profile, name = ns.Profiles.Active()
	if not profile then return end
	local test = ns.AB and ns.AB.Test()
	if test and (name == test.a or name == test.b) then
		title:SetText(string.format("Test %s: %s", name == test.a and "A" or "B", name))
	else
		title:SetText(name)
	end
	local n = #Tracker.seq
	local text
	if extra then
		text = extra
	elseif Tracker.finished then
		text = "|cff40ff40done|r"
	else
		text = string.format("%d / %d", math.min(Tracker.step, n), n)
	end
	-- more than one enemy on you: "x3" (area spells are in)
	local badge = ns.Enemies and ns.Enemies.Badge()
	if badge then text = "|cffff9040" .. badge .. "|r  " .. text end
	status:SetText(text)
end

-- Out of combat with no enemy targeted the rotation rests: no step lit,
-- nothing pulsing, "ready" instead of the step counter. It comes alive as
-- soon as you target an enemy or a fight starts.
local function Resting()
	if InCombatLockdown() or UnitAffectingCombat("player") then return false end
	if UnitExists("target") then
		local ok, v = pcall(UnitCanAttack, "player", "target")
		if ok and ns.Readable(v) and v then return false end
	end
	return true
end
Tracker.Resting = Resting

---------------------------------------------------------------------------
-- Conveyor look
---------------------------------------------------------------------------

-- Compact look: four spots. A fight starts with the spell to press in spot 1
-- and the next three after it, like your rotation; after the first cast the
-- highlight steps to spot 2 and stays there, the belt moving through it
-- (one cast on the left, two to come on the right).
local SIDE, CG = 3, 8 -- slots each side of the middle, gap between them
local conv, convSlots
Tracker.history = {} -- your recent casts in the rotation, oldest first
local function Compact() return ns.db.hud.style == "compact" end
-- How many spots on the left and the right of the middle right now.
local function Sides()
	if not Compact() then return SIDE, SIDE end
	if #Tracker.history == 0 then return 0, 3 end
	return 1, 2
end
-- (compact: four equal spots, each wide enough for the enlarged icon, so
-- nothing shifts when the highlight steps from spot 1 to spot 2)
local function Pitch() return Compact() and (ICON * 1.25 + CG) or (ICON + CG) end
local function ConvWidth()
	if Compact() then return 4 * ICON * 1.25 + 3 * CG end
	return 2 * SIDE * (ICON + CG) + ICON * 1.25
end
Tracker.ConvWidth = ConvWidth

local function ConvNode(i)
	if not conv then
		conv = ns.NewChain(hud, ICON, CG)
		conv.keybinds = true
	end
	return conv:Node(i)
end

local function HideConveyor()
	if not conv then return end
	for _, n in ipairs(conv.nodes) do n.pulse:Stop(); n:Hide() end
end
Tracker.HideConveyor = HideConveyor

-- Move the slots, offset by `shift` (the slide after a cast).
local function PlaceConveyor(shift)
	if not convSlots then return end
	for _, s in ipairs(convSlots) do
		s.node:ClearAllPoints()
		s.node:SetPoint("CENTER", hud, "TOPLEFT", s.x + (shift or 0), Top() - ICON / 2)
	end
end

-- The slide: everything starts one slot to the right and eases into place.
local SLIDE = 0.18
local slideFrame, slideLeft = nil, 0
local function Slide()
	if not hud then return end
	if not slideFrame then
		slideFrame = CreateFrame("Frame", nil, hud)
		slideFrame:SetScript("OnUpdate", function(self, dt)
			slideLeft = math.max(slideLeft - dt, 0)
			PlaceConveyor(Pitch() * (slideLeft / SLIDE))
			if slideLeft <= 0 then self:Hide() end
		end)
	end
	slideLeft = SLIDE
	slideFrame:Show()
end

-- kind: "done" (left), "next" (right), or for the middle "current",
-- "wrong" (red flash) or "idle" (resting / waiting).
local function FillSlot(n, id, kind, wait)
	if not id then n.pulse:Stop(); n:Hide(); n.spellID = nil; return end
	-- (the spell to press is enlarged; resting out of combat, it's the same
	-- size as the rest, so the strip doesn't look lopsided)
	local big = kind == "current" or kind == "wrong" or (kind == "idle" and not Resting())
	local s = big and ICON * 1.25 or ICON
	n:SetSize(s, s)
	n.icon:SetSize(s - 4, s - 4)
	n.ring:SetSize(s + 4, s + 4)
	n.spellID, n.unknown, n.priority = id, nil, (ns.db.hud.mode == "priority") or nil
	n.icon:SetTexture(ns.SpellIcon(id))
	n.num:SetText(ns.Keybind and ns.Keybind(id) or "")
	n.num:SetTextColor(1, 1, 1)
	local left = wait or (big and 0 or CooldownLeft(id))
	n.cdText:SetText((left >= 1 and left < 600) and string.format("%d", math.ceil(left)) or "")
	if kind == "done" then
		n.icon:SetDesaturated(true); n:SetAlpha(0.4); n.ring:Hide(); n.pulse:Stop()
	elseif kind == "next" then
		local cd = left >= 1
		n.icon:SetDesaturated(cd); n:SetAlpha(cd and 0.5 or 0.85); n.ring:Hide(); n.pulse:Stop()
	elseif kind == "idle" then
		n.icon:SetDesaturated(false); n:SetAlpha(0.6); n.ring:Hide(); n.pulse:Stop()
	else
		local c = kind == "wrong" and COLOR.wrong or COLOR.current
		n.icon:SetDesaturated(false); n:SetAlpha(1)
		n.ring:SetColorTexture(c[1], c[2], c[3], 1); n.ring:Show()
		if kind == "wrong" then n.pulse:Stop() else n.pulse:Play() end
	end
	n:Show()
end

-- cur: the spell to press (nil = none); nexts: what follows; waits:
-- seconds until each of nexts is ready (dynamic mode; else read here).
local function RenderConveyor(cur, nexts, waits, kind, x0)
	local hist, slotW = Tracker.history, ICON + CG
	local L, R = Sides()
	local slots = {}
	for i = 1, L do
		local h = hist[#hist - L + i]
		slots[i] = { node = ConvNode(i), id = h, kind = "done", x = x0 + (i - 1) * slotW + ICON / 2 }
	end
	local C = ICON * 1.25
	local cx = x0 + L * slotW
	slots[L + 1] = { node = ConvNode(L + 1), id = cur, kind = kind, x = cx + C / 2 }
	for j = 1, R do
		slots[L + 1 + j] = { node = ConvNode(L + 1 + j), id = nexts[j], kind = "next",
			wait = waits and waits[j], x = cx + C + CG + (j - 1) * slotW + ICON / 2 }
	end
	if Compact() then
		for i, s in ipairs(slots) do s.x = x0 + C / 2 + (i - 1) * (C + CG) end
	end
	for _, s in ipairs(slots) do FillSlot(s.node, s.id, s.kind, s.wait) end
	for i = #slots + 1, #conv.nodes do conv.nodes[i]:Hide() end
	convSlots = slots
	PlaceConveyor(slideFrame and slideFrame:IsShown() and Pitch() * (slideLeft / SLIDE) or 0)
end
Tracker.RenderConveyor = RenderConveyor
function Tracker._Conveyor() return conv, convSlots end -- (for the tests)

-- Step-by-step: the steps after the current one, going round the loop.
local function Upcoming(n)
	local out, seq, i = {}, Tracker.seq, Tracker.step
	if #seq == 0 then return out end
	local follows = Follows()
	for _ = 1, n * #seq do
		if #out >= n then break end
		i = i + 1
		if i > #seq then
			if not Tracker.loopFrom then break end
			i = Tracker.loopFrom
		end
		-- (shamans: no totem that's standing, dropped or not worth it here)
		local id = seq[i]
		if not (follows and (TotemUp(id) or NotWorth(id) or Passed(id))) then out[#out + 1] = id end
	end
	return out
end

Tracker._Upcoming = Upcoming -- (for the tests)

-- A cast to show on the left (and slide the rest along).
function Tracker.PushHistory(id)
	local h = Tracker.history
	-- (compact: the first cast of a fight only moves the highlight to spot 2;
	-- the spells stay put, so no slide)
	local first = #h == 0
	h[#h + 1] = id
	while #h > SIDE do table.remove(h, 1) end
	if Conveyor() and not (Compact() and first) then Slide() end
end

local function OomText()
	return OomPress() == WAND and "|cff4fa3ffout of mana: wand|r" or "|cff4fa3ffout of mana: melee|r"
end

-- In a fight without the mana for the step: melee until you have it.
local function Starved()
	if Tracker.finished or Resting() then return false end
	return OutOfMana(Tracker.seq[Tracker.step])
end
Tracker.Starved = Starved

local function Render(flashWrong)
	if not hud or #Tracker.seq == 0 then return end
	local oom = Starved()
	Tracker.oom = oom
	if Conveyor() then
		local rest = Resting()
		local cur = (not Tracker.finished) and Tracker.seq[Tracker.step] or nil
		local _, R = Sides()
		local nexts = Upcoming(R)
		if oom then
			-- Auto Attack in the middle; the spell you're saving up for is next
			table.insert(nexts, 1, cur)
			nexts[R + 1] = nil
			cur = OomPress()
		end
		RenderConveyor(cur, nexts, nil, rest and "idle" or (flashWrong and "wrong" or "current"), PAD)
		UpdateStatus(rest and "|cff9d9d9dready|r" or (oom and OomText()) or nil)
		Tracker.UpdateGlow()
		return
	end
	if Resting() then
		chain:SetStates(nil)
		UpdateStatus("|cff9d9d9dready|r")
	else
		chain:SetStates(Tracker.finished and (#Tracker.seq + 1) or Tracker.step, flashWrong)
		UpdateStatus(oom and OomText() or nil)
	end
	Tracker.UpdateGlow()
end

-- The number of enemies on you changed (Enemies.lua): an area spell you're
-- waiting on may no longer be worth it, and the count badge needs redrawing.
function Tracker.EnemiesChanged()
	if not hud or #Tracker.seq == 0 or ns.db.hud.mode == "priority" then return end
	if Tracker.untouched then
		Tracker.step, Tracker.finished = 1, false
		Settle()
	elseif not Tracker.finished and TooFew(Tracker.seq[Tracker.step]) then
		Settle()
	end
	Render()
end

-- You moved into or out of melee range (checked a few times a second; the game
-- has no event for it). Only for rotations with melee steps (hunters): pick
-- the rotation up again from the top of the loop, so the right half of it
-- (melee close, shots at range) comes up in its own order.
local lastMelee
local function HasMeleeSteps()
	for _, id in ipairs(Tracker.seq) do
		if IsMeleeStep(id) then return true end
	end
	return false
end
function Tracker.RangeCheck()
	if not hud or #Tracker.seq == 0 or ns.db.hud.mode == "priority" or not HasMeleeSteps() then
		lastMelee = nil
		return
	end
	if not UnitExists("target") then lastMelee = nil; return end
	local m = InMelee() == true -- (can't tell = not melee, like WrongRange)
	if m == lastMelee then return end
	local first = lastMelee == nil
	lastMelee = m
	if first and not Tracker.untouched then return end -- (just started watching)
	if Tracker.untouched then
		Tracker.step = 1
	else
		Tracker.step = math.min(Tracker.step, Tracker.loopFrom or 1)
	end
	Tracker.finished = false
	Settle()
	Render()
end

-- Following your casts? Yes while the tracker is shown, and also while it's
-- hidden if the action bar glow is on (glow-only mode).
local function Priority() return ns.db.hud.mode == "priority" end
Tracker.Priority = Priority

function Tracker.Tracking()
	local glowOnly = ns.db.hud.glowOnly and ns.db.hud.glowBars ~= false
	local have = Priority() or #Tracker.seq > 0
	return (ns.db.hud.shown or glowOnly) and have and true or false
end

function Tracker.UpdateVisibility()
	if not hud then return end
	local want = ns.db.hud.shown and (Priority() or #Tracker.seq > 0)
	if want and ns.db.hud.combatOnly and not (InCombatLockdown() or UnitAffectingCombat("player")) then
		want = false
	end
	hud:SetShown(want and true or false)
	Tracker.UpdateGlow()
end

-- Rebuild from the active profile (after switching or editing it, opening or
-- closing the window, or bags/spells changing). keep = try to stay on the same
-- step if it's still the same rotation.
function Tracker.Refresh(keep)
	if not hud then CreateHUD() end
	ApplyLabels() -- (the mode may have changed: /rb mode)
	LayoutWatch()
	Tracker.PlaceExtras() -- (the watch row moves the top edge)
	UpdateTestLabel()
	if Priority() then
		-- Dynamic mode: the engine decides; the step-by-step state is empty
		-- so the sequence event handlers stay idle.
		Tracker.seq, Tracker.map, Tracker.unknown, Tracker.loopFrom = {}, {}, {}, nil
		Tracker.step, Tracker.finished = 1, false
		ns.Engine.Rebuild()
		ns.Engine.Update()
		Tracker.RenderPriority()
		ApplyLock()
		Tracker.UpdateVisibility()
		return
	end
	for _, n in ipairs(chain.nodes) do n.priority = nil end
	Tracker.RenderPotions() -- hides the potion icons/glows outside dynamic mode
	local profile, name = ns.Profiles.Active()
	-- Only hold your place mid-fight (or when progress carries between
	-- fights). Out of combat a changed rotation starts at step 1, so a newly
	-- learned spell shows as the next cast, not as an already-done step.
	if keep then
		local carry = profile and not profile.resetOnCombatEnd
		keep = carry or InCombatLockdown() or UnitAffectingCombat("player")
	end
	local orig = keep and name == Tracker.lastActive and not Tracker.finished and Tracker.map[Tracker.step]
	Tracker.lastActive = name
	Tracker.lastSpec = ns.PlaySpec()
	BuildView(profile)
	Tracker.step, Tracker.finished = 1, false
	Tracker.untouched = not orig
	if orig then
		Tracker.step = #Tracker.seq + 1
		for i = 1, #Tracker.seq do
			if Tracker.map[i] >= orig then Tracker.step = i; break end
		end
	end
	Settle()
	if #Tracker.seq > 0 and Conveyor() then
		chain:SetSpells({}, PAD, Top())
		local w = ConvWidth()
		PlaceWatch(PAD + w)
		UpdateStatus()
		hud:SetSize(math.max(w + PAD * 2, MinWidth()), Height())
		Render()
	elseif #Tracker.seq > 0 then
		HideConveyor()
		-- "repeats" bracket only in the classic look
		local classic = Classic()
		local loops = classic and Tracker.loopFrom ~= nil
		local w = chain:SetSpells(Tracker.seq, PAD, Top(), classic and Tracker.loopFrom or nil, Tracker.unknown)
		PlaceWatch(PAD + w)
		for _, n in ipairs(chain.nodes) do n.hint = profile.notes end
		UpdateStatus() -- (title first: the width depends on it)
		hud:SetSize(math.max(w + PAD * 2 + (loops and 50 or 0), MinWidth()), Height())
		Render()
	end
	ApplyLock()
	Tracker.UpdateVisibility()
end

function Tracker.Reset()
	if Priority() then Tracker.Refresh(); return end
	Tracker.step, Tracker.finished = 1, false
	Tracker.untouched = true
	Settle()
	Render()
end

-- (for the tests)
function Tracker.Widgets() return hud, chain, title, status end

-- The look and the mode are separate choices:
--   look  "classic" (backdrop, name, step counter) or "minimal" (transparent)
--   mode  "sequence" (your step-by-step profile) or "priority" (dynamic)
-- Any look works with any mode.

-- Redraw after a change, staying on the same step when the rotation is the same.
local function Redraw()
	if not hud then return end
	ApplyLabels()
	ApplyBackground()
	local step, finished, untouched, n = Tracker.step, Tracker.finished, Tracker.untouched, #Tracker.seq
	Tracker.Refresh(true)
	if not Priority() and #Tracker.seq == n and n > 0 then
		Tracker.step, Tracker.finished, Tracker.untouched = step, finished, untouched
		Render()
	end
end

-- Look only (nil = the other one). Returns the new look.
function Tracker.SetLook(look)
	local valid = false
	for _, l in ipairs(Tracker.LOOKS) do if l == look then valid = true end end
	if not valid then -- the next one round
		local cur = ns.db.hud.style
		look = "classic"
		for i, l in ipairs(Tracker.LOOKS) do
			if l == cur then look = Tracker.LOOKS[i % #Tracker.LOOKS + 1] end
		end
	end
	ns.db.hud.style = look
	Redraw()
	return look
end

-- Mode only (nil = the other one). Returns the new mode.
function Tracker.SetMode(mode)
	if mode ~= "sequence" and mode ~= "priority" then mode = Priority() and "sequence" or "priority" end
	ns.db.hud.mode = mode
	Redraw()
	return mode
end

-- Both at once, the two original pairings: "classic" = step-by-step in the
-- classic look, "minimal" = dynamic in the minimal look (nil = the other).
function Tracker.SetStyle(style)
	if style ~= "classic" and style ~= "minimal" then
		style = Classic() and "minimal" or "classic"
	end
	ns.db.hud.style = style
	ns.db.hud.mode = (style == "classic") and "sequence" or "priority"
	if hud then
		ApplyLabels()
		ApplyBackground()
		-- Only the look changes: redraw and stay on the same step.
		local step, finished, untouched, n = Tracker.step, Tracker.finished, Tracker.untouched, #Tracker.seq
		Tracker.Refresh(true)
		if not Priority() and #Tracker.seq == n and n > 0 then
			Tracker.step, Tracker.finished, Tracker.untouched = step, finished, untouched
			Render()
		end
	end
	return style
end

function Tracker.Toggle()
	if not hud then CreateHUD() end
	local profile = ns.Profiles.Active()
	if not ns.db.hud.shown and not Priority() and (not profile or #profile.spells == 0) then
		ns.Print("No active profile with spells. Open /rb and click Profiles to make one.")
		return
	end
	ns.db.hud.shown = not ns.db.hud.shown
	ns.db.hud.glowOnly = not ns.db.hud.shown -- hidden on purpose (glow may stay on)
	Tracker.Refresh()
	local glow = ns.db.hud.glowBars ~= false
	ns.Print("Sequence tracker", ns.db.hud.shown and "shown" or (glow and "hidden (action bar glow stays on in combat)" or "hidden"))
	if ns.ProfilesUI and ns.ProfilesUI.Refresh then ns.ProfilesUI.Refresh() end
end

---------------------------------------------------------------------------
-- Action bar glow: outline the button(s) holding the spell the tracker is
-- waiting for. Uses our own overlay frames; never touches the secure buttons'
-- scripts or attributes, so it's safe in combat.
---------------------------------------------------------------------------

local BUTTON_SETS = {
	{ "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
	{ "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 },
	{ "MultiBar6Button", 12 }, { "MultiBar7Button", 12 },
	{ "BT4Button", 180 }, { "DominosActionButton", 180 },
}
local buttons -- cached list of action buttons that exist
local glows = {} -- button -> overlay frame
Tracker._glows = glows -- for tests

local function CollectButtons()
	buttons = {}
	for _, set in ipairs(BUTTON_SETS) do
		for i = 1, set[2] do
			local b = _G[set[1] .. i]
			if b then buttons[#buttons + 1] = b end
		end
	end
	for bar = 1, 15 do -- ElvUI
		for i = 1, 12 do
			local b = _G["ElvUI_Bar" .. bar .. "Button" .. i]
			if b then buttons[#buttons + 1] = b end
		end
	end
end

local function ButtonSpell(b)
	local slot = b._state_action or b.action
	if not slot and b.GetAttribute then
		local ok, a = pcall(b.GetAttribute, b, "action")
		if ok then slot = a end
	end
	if type(slot) ~= "number" or not GetActionInfo then return end
	local ok, kind, id = pcall(GetActionInfo, slot)
	if not ok or not ns.Readable(kind) or not ns.Readable(id) then return end
	if kind == "spell" then return id end
	if kind == "item" then return -id end -- matches item steps (-itemID)
	if kind == "macro" and GetMacroSpell then
		local ok2, sid = pcall(GetMacroSpell, id)
		if ok2 and ns.Readable(sid) then return sid end
	end
end

-- Range from the action button holding this spell: true / false, or nil
-- (not on a bar, or the game can't say).
function Tracker.ActionRange(id)
	if not IsActionInRange or not GetActionInfo then return nil end
	if not buttons or #buttons == 0 then CollectButtons() end
	for _, b in ipairs(buttons) do
		local sid = ButtonSpell(b)
		if sid and ns.SameSpell(id, sid) then
			local slot = b._state_action or b.action
			if not slot and b.GetAttribute then
				local ok, a = pcall(b.GetAttribute, b, "action")
				if ok then slot = a end
			end
			local ok, r = pcall(IsActionInRange, slot)
			if ok and ns.Readable(r) and r ~= nil then return r == true or r == 1 end
		end
	end
	return nil
end

local function GetGlow(b)
	local g = glows[b]
	if g then return g end
	g = CreateFrame("Frame", nil, b)
	g:SetAllPoints(b)
	g:SetFrameLevel(b:GetFrameLevel() + 5)
	local t = g:CreateTexture(nil, "OVERLAY")
	t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	t:SetBlendMode("ADD")
	t:SetVertexColor(1, 0.82, 0)
	t:SetPoint("CENTER")
	local w = b:GetWidth()
	t:SetSize(w * 1.8, w * 1.8)
	g.anim = g:CreateAnimationGroup()
	g.anim:SetLooping("BOUNCE")
	local a = g.anim:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.35)
	a:SetDuration(0.5)
	g:Hide()
	glows[b] = g
	return g
end

function Tracker.UpdateGlow()
	local want
	local inCombat = InCombatLockdown() or UnitAffectingCombat("player")
	if inCombat and hud and Tracker.Tracking() and ns.db.hud.glowBars ~= false and not Tracker.finished then
		if Priority() then
			want = ns.Engine.now and ns.Engine.now.id
		else
			want = Tracker.oom and OomPress() or Tracker.seq[Tracker.step]
		end
	end
	-- A cast to stop beats the rotation's spell.
	local stop = hud and hud.stop and hud.stop:IsShown() and hud.stop.spellID
	if stop and ns.db.hud.glowBars ~= false then want = stop end
	-- Staying alive beats both.
	-- (only when it's known which survival spell you see: not while the
	-- game hides your health)
	local save = hud and hud.save and hud.save:IsShown() and hud.save.spellID
	if save and ns.db.hud.glowBars ~= false then want = save end
	if not buttons or #buttons == 0 then CollectButtons() end
	for _, b in ipairs(buttons) do
		local sid = want and ButtonSpell(b)
		if sid and ns.SameSpell(want, sid) then
			local g = GetGlow(b)
			if not g:IsShown() then g:Show(); g.anim:Play() end
		elseif glows[b] and glows[b]:IsShown() then
			glows[b].anim:Stop()
			glows[b]:Hide()
		end
	end
end

---------------------------------------------------------------------------
-- Key bindings: the text the action bar shows on the button holding a
-- spell/item (e.g. "1", "s-3", "M4"), so the tracker matches your keys.
---------------------------------------------------------------------------

-- Binding commands for the default bars (when a button has no hotkey text).
local BAR_COMMANDS = {
	ActionButton = "ACTIONBUTTON", MultiBarBottomLeftButton = "MULTIACTIONBAR1BUTTON",
	MultiBarBottomRightButton = "MULTIACTIONBAR2BUTTON", MultiBarRightButton = "MULTIACTIONBAR3BUTTON",
	MultiBarLeftButton = "MULTIACTIONBAR4BUTTON", MultiBar5Button = "MULTIACTIONBAR5BUTTON",
	MultiBar6Button = "MULTIACTIONBAR6BUTTON", MultiBar7Button = "MULTIACTIONBAR7BUTTON",
}

local function ButtonKey(b)
	local hk = b.HotKey
	if type(hk) ~= "table" then
		local bn = b.GetName and b:GetName()
		hk = type(bn) == "string" and _G[bn .. "HotKey"] or nil
	end
	if type(hk) == "table" and hk.GetText then
		local ok, t = pcall(hk.GetText, hk)
		if ok and type(t) == "string" and ns.Readable(t) and t ~= "" and t ~= RANGE_INDICATOR and t ~= "●" then return t end
	end
	local name = b.GetName and b:GetName()
	local prefix, idx = (name or ""):match("^(.-)(%d+)$")
	local cmd = prefix and BAR_COMMANDS[prefix]
	if cmd and GetBindingKey then
		local key = GetBindingKey(cmd .. idx)
		if key then
			return (GetBindingText and GetBindingText(key, true)) or key
		end
	end
end

local keyCache = {}
local function Keybind(id)
	if not id then return "" end
	local k = keyCache[id]
	if k then return k end
	if not buttons or #buttons == 0 then CollectButtons() end
	k = ""
	local fallbackKey
	for _, b in ipairs(buttons) do
		local sid = ButtonSpell(b)
		if sid and ns.SameSpell(id, sid) then
			local key = ButtonKey(b)
			if key then
				if b:IsVisible() then k = key; break end
				fallbackKey = fallbackKey or key
			end
		end
	end
	if k == "" then k = fallbackKey or "" end
	keyCache[id] = k
	return k
end
ns.Keybind = Keybind

-- The extra icons left of the rotation: stop-a-cast nearest, the survival
-- icon beside it (or in its place when there's no cast to stop).
function Tracker.PlaceExtras()
	if not hud then return end
	local S, slot = ICON * 1.25, 0
	for _, b in ipairs({ hud.stop, hud.save }) do
		if b:IsShown() then
			b:ClearAllPoints()
			b:SetPoint("CENTER", hud, "TOPLEFT", -S / 2 - 6 - slot * (S + 10), Top() - ICON / 2)
			slot = slot + 1
		end
	end
	-- Outside dynamic mode the potions go here too, past the others.
	if Priority() or not hud.potions then return end
	local x = -6 - slot * (S + 10)
	for _, kind in ipairs({ "health", "mana" }) do
		local b = hud.potions[kind]
		if b:IsShown() then
			b:ClearAllPoints()
			b:SetPoint("CENTER", hud, "TOPLEFT", x - POTION / 2, Top() - ICON / 2)
			x = x - POTION - 8
		end
	end
end

-- Show the survival bands (Survival.lua): bands[level] = { rung, alpha }.
-- alpha may be the game's hidden health answer: it only ever goes to
-- SetAlpha. visible = the rung you see, when that's known (for the glow).
function Tracker.ShowSurvival(bands, visible)
	if not hud then return end
	local sv = hud.save
	local any = false
	for level, b in pairs(sv.bands) do
		local band = hud:IsShown() and bands and bands[level]
		if band then
			any = true
			b.spellID = band.rung.id
			b.icon:SetTexture(ns.SpellIcon(band.rung.id))
			b.key:SetText(Keybind(band.rung.id))
			b.alphaSrc = band.alpha -- (for the tests)
			if not pcall(b.SetAlpha, b, band.alpha) then b:SetAlpha(1) end
			if not b:IsShown() then b:Show(); b.pulse:Play() end
		elseif b:IsShown() then
			b.pulse:Stop()
			b:Hide()
			b.spellID = nil
		end
	end
	sv.spellID = visible and visible.id or nil
	if any and not sv:IsShown() then sv:Show()
	elseif not any and sv:IsShown() then sv:Hide() end
	Tracker.PlaceExtras()
	Tracker.UpdateGlow()
end

-- Show or hide the stop-a-cast icon (called by Alerts.lua when a cast
-- starts or ends; it re-checks itself when the cast should be over).
local stopTimer = 0
function Tracker.ShowStop()
	if not hud then return end
	local st = hud.stop
	local a = ns.db.hud.interrupts ~= false and ns.Alerts and ns.Alerts.ActiveStop()
	if a and hud:IsShown() then
		st.spellID = a.id
		st.icon:SetTexture(ns.SpellIcon(a.id))
		st.key:SetText(Keybind(a.id))
		if not st:IsShown() then st:Show(); st.pulse:Play() end
		Tracker.PlaceExtras()
		stopTimer = stopTimer + 1
		local token = stopTimer
		C_Timer.After(math.max(a.ends - GetTime(), 0) + 0.05, function()
			if token == stopTimer then Tracker.ShowStop() end
		end)
	elseif st:IsShown() then
		st.pulse:Stop()
		st:Hide()
		st.spellID = nil
		Tracker.PlaceExtras()
	end
	Tracker.UpdateGlow()
end

function Tracker.UpdateKeybinds()
	wipe(keyCache)
	if not chain then return end
	if chain.keybinds then
		for _, n in ipairs(chain.nodes) do
			if n:IsShown() and n.spellID then n.num:SetText(Keybind(n.spellID)) end
		end
	end
	if hud and hud.potions then
		for kind, b in pairs(hud.potions) do
			local item = ns.Engine.potion[kind]
			b.key:SetText(item and Keybind(-item) or "")
		end
	end
end

---------------------------------------------------------------------------
-- Dynamic priority rendering
---------------------------------------------------------------------------

local function PotionWidth()
	local n = 0
	for _, kind in ipairs({ "health", "mana" }) do
		if ns.Engine.potion[kind] and ns.db.hud.potions then n = n + 1 end
	end
	return n * (POTION + 8)
end

function Tracker.RenderPriority()
	if not hud or not Priority() then return end
	local E = ns.Engine
	local states = {}
	if E.now then states[1] = E.now end
	for _, st in ipairs(E.queue) do states[#states + 1] = st end
	local ids = {}
	for i, st in ipairs(states) do ids[i] = st.id end

	local px = PotionWidth()
	local TOP = Top()
	if Conveyor() then
		-- the middle is what to press (or, when nothing's ready, the next one
		-- dimmed); the right side is the queue with seconds until ready
		chain:SetSpells({}, PAD + px, TOP)
		local cur, kind, nexts, waits = nil, "idle", {}, {}
		local first = 1
		if E.now then
			cur, kind = E.now.id, Resting() and "idle" or "current"
		elseif E.queue[1] then
			cur, first = E.queue[1].id, 2
		end
		for i = first, #E.queue do
			local st = E.queue[i]
			nexts[#nexts + 1] = st.id
			waits[#waits + 1] = (not st.ready and st.wait) or 0
		end
		RenderConveyor(cur, nexts, waits, kind, PAD + px)
		local w = ConvWidth()
		PlaceWatch(PAD + px + w)
		local slot = 0
		for _, k in ipairs({ "health", "mana" }) do
			local b, item = hud.potions[k], E.potion[k]
			if item and ns.db.hud.potions then
				b:ClearAllPoints()
				b:SetPoint("CENTER", hud, "TOPLEFT", PAD + slot * (POTION + 8) + POTION / 2, TOP - ICON / 2)
				b.icon:SetTexture(ns.SpellIcon(-item))
				b.key:SetText(Keybind(-item))
				slot = slot + 1
			else
				b:Hide()
			end
		end
		hud:SetSize(math.max(w + px + PAD * 2, MinWidth()), Height())
		Tracker.RenderPotions()
		Tracker.UpdateGlow()
		return
	end
	HideConveyor()
	local w = chain:SetSpells(ids, PAD + px, TOP)
	PlaceWatch(PAD + px + w)
	if Classic() then
		title:SetText("Priority: " .. E.SpecLabel())
		local badge = ns.Enemies and ns.Enemies.Badge()
		status:SetText((badge and ("|cffff9040" .. badge .. "|r  ") or "") .. (E.now and "" or "|cffaaaaaawaiting|r"))
	end
	-- Gold pulsing ring only on a spell that's actually ready to press.
	chain:SetStates(E.now and 1 or nil)
	for i, st in ipairs(states) do
		local n = chain.nodes[i]
		n.priority = true
		local e = st.entry or {}
		local hint = e.note or ""
		if st.fallback then hint = "Nothing else is ready: let auto attack / your wand work."
		elseif not st.ready then hint = hint .. "\n|cffaaaaaa" .. (st.why or "") .. "|r" end
		n.hint = hint
		if not st.ready then
			n:SetAlpha(0.45)
			n.icon:SetDesaturated(true)
			n.cdText:SetText((st.wait and st.wait < 600 and st.wait >= 1) and string.format("%d", math.ceil(st.wait)) or "")
		end
	end
	-- Lines between nodes read as "then"; keep them faint.
	for i = 1, #chain.lines do chain.lines[i]:SetColorTexture(0.45, 0.45, 0.45, 0.35) end

	-- Potions sit left of the spells, vertically centred on them.
	local slot = 0
	for _, kind in ipairs({ "health", "mana" }) do
		local b, item = hud.potions[kind], E.potion[kind]
		if item and ns.db.hud.potions then
			b:ClearAllPoints()
			b:SetPoint("CENTER", hud, "TOPLEFT", PAD + slot * (POTION + 8) + POTION / 2, TOP - ICON / 2)
			b.icon:SetTexture(ns.SpellIcon(-item))
			b.key:SetText(Keybind(-item))
			slot = slot + 1
		else
			b:Hide()
		end
	end
	hud:SetSize(math.max(w + px + PAD * 2, MinWidth()), Height())
	Tracker.RenderPotions()
	Tracker.UpdateGlow()
end

-- Action bar glow for potion buttons (red / blue), separate from the spell glow.
local potionGlows = {}

local function PotionGlow(b, kind)
	local g = potionGlows[b]
	if not g then
		g = CreateFrame("Frame", nil, b)
		g:SetAllPoints(b)
		g:SetFrameLevel(b:GetFrameLevel() + 6)
		g.tex = g:CreateTexture(nil, "OVERLAY")
		g.tex:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		g.tex:SetBlendMode("ADD")
		g.tex:SetPoint("CENTER")
		local w = b:GetWidth()
		g.tex:SetSize(w * 1.8, w * 1.8)
		potionGlows[b] = g
	end
	g.kind = kind
	return g
end

-- Show a widget according to a potion state: "show", "hide", or a colour
-- from the client (its alpha is hidden from us but the game applies it).
local function Apply(state, frame, regions, r, g, b)
	if state == "hide" then frame:Hide(); return end
	frame:Show()
	if type(state) == "table" and state.hidden then
		-- the game's hidden answer: it fades the frame in itself
		for _, reg in ipairs(regions) do
			if reg.SetVertexColor then reg:SetVertexColor(r or 1, g or 1, b or 1, 1)
			elseif reg.SetTextColor then reg:SetTextColor(1, 1, 1, 1) end
		end
		if not pcall(frame.SetAlpha, frame, state.alpha) then frame:Hide() end
		return
	end
	frame:SetAlpha(1)
	if state == "show" then
		for _, reg in ipairs(regions) do
			if reg.SetVertexColor then reg:SetVertexColor(r or 1, g or 1, b or 1, 1)
			elseif reg.SetTextColor then reg:SetTextColor(1, 1, 1, 1) end
		end
		return
	end
	for _, reg in ipairs(regions) do
		local ok
		if reg.SetVertexColor then
			ok = pcall(function() local _, _, _, a = state:GetRGBA(); reg:SetVertexColor(r or 1, g or 1, b or 1, a) end)
		elseif reg.SetTextColor then
			ok = pcall(function() reg:SetTextColor(state:GetRGBA()) end)
		end
		if not ok then frame:Hide(); return end
	end
end

function Tracker.RenderPotions()
	if not hud or not hud.potions then return end
	local E = ns.Engine
	-- (every mode: in dynamic mode they sit left of the spells, otherwise
	-- beside the survival icon)
	local active = Tracker.Tracking()
	if not buttons or #buttons == 0 then CollectButtons() end
	for _, kind in ipairs({ "health", "mana" }) do
		local item = E.potion[kind]
		local state = (active and item and ns.db.hud.potions) and E.potionState[kind] or "hide"
		local b = hud.potions[kind]
		if item then
			b.icon:SetTexture(ns.SpellIcon(-item))
			b.key:SetText(Keybind(-item))
		end
		if hud:IsShown() then Apply(state, b, { b.icon, b.ring, b.key }) else b:Hide() end
		-- Glow the action button(s) holding it.
		local glow = ns.db.hud.glowBars ~= false and state or "hide"
		for _, btn in ipairs(buttons) do
			local sid = item and ButtonSpell(btn)
			if sid and sid == -item then
				local pg = PotionGlow(btn, kind)
				if kind == "health" then Apply(glow, pg, { pg.tex }, 1, 0.2, 0.2)
				else Apply(glow, pg, { pg.tex }, 0.3, 0.6, 1) end
			elseif potionGlows[btn] and potionGlows[btn].kind == kind then
				potionGlows[btn]:Hide()
			end
		end
	end
	if not Priority() then Tracker.PlaceExtras() end
end

local flashToken = 0
-- Casts with a cast time move the tracker on when they START, so it's never
-- a step behind while you're casting; an interrupted or failed cast puts it
-- back. Instants (and anything whose start we didn't see) move on when they
-- land.
local pending = {} -- castGUID -> { step, finished, want } saved at cast start

local function Flash()
	flashToken = flashToken + 1
	local token = flashToken
	Render(true)
	C_Timer.After(0.35, function() if token == flashToken then Render() end end)
end

-- Seconds until the cast in progress finishes (0 if unknown).
local function CastRemaining()
	if not UnitCastingInfo then return 0 end
	local ok, _, _, _, _, endMS = pcall(UnitCastingInfo, "player")
	if ok and ns.Readable(endMS) and type(endMS) == "number" then
		return math.max(endMS / 1000 - GetTime(), 0)
	end
	return 0
end

local function Advance()
	Tracker.lastAdvance = GetTime()
	Tracker.untouched = false -- you've started the rotation
	Tracker.step = Tracker.step + 1
	-- "repeat!" only when it really goes back to the start, not on every
	-- filler cast while the DoTs are still ticking.
	if Settle() == "looped" and Tracker.step == Tracker.loopFrom then
		UpdateStatus("|cff40ff40repeat!|r")
		C_Timer.After(0.8, function() Render() end)
		chain:SetStates(Tracker.step)
		Tracker.UpdateGlow()
		return
	end
	Render()
end

local function InRotation(spellID)
	for _, id in ipairs(Tracker.seq) do
		if ns.SameSpell(id, spellID) then return true end
	end
	return false
end

-- A rotation spell cast out of order: count it and carry on (see Follows).
local function Follow(spellID)
	local seq, top, at = Tracker.seq, Tracker.loopFrom, nil
	for i = Tracker.step, #seq do
		if ns.SameSpell(seq[i], spellID) then at = i; break end
	end
	if not at then
		for i = top or #seq + 1, #seq do
			if ns.SameSpell(seq[i], spellID) then at = i; break end
		end
	end
	LearnDot(spellID)
	passed[ns.SpellName(spellID)] = nil
	if not at then return end -- an opener again, mid-fight: nothing to move
	local want = seq[Tracker.step]
	if not Tracker.untouched and TotemInfo(want) then passed[ns.SpellName(want)] = true end
	Tracker.lastAdvance = GetTime()
	Tracker.untouched = false
	Tracker.step = top and at >= top and top or at + 1
	Settle()
	Render()
end

-- A cast with a cast time began.
local function OnCastStart(spellID, guid)
	-- Keep counting while hidden by "Only in combat": the cast that starts the
	-- fight lands before combat begins (and before the tracker appears).
	if not (hud and Tracker.Tracking()) or Tracker.finished or #Tracker.seq == 0 then return end
	local want = Tracker.seq[Tracker.step]
	if ns.SameSpell(want, spellID) then
		pending[guid] = { step = Tracker.step, finished = Tracker.finished, want = want, untouched = Tracker.untouched }
		Tracker.ahead = CastRemaining()
		Advance()
		Tracker.ahead = 0
	elseif InRotation(spellID) and not IsReactive(spellID) then
		if Follows() then return end -- counted when it lands
		pending[guid] = {} -- flashed now; don't flash again when it lands
		Flash()
	end
end

-- A cast went off (instant, or a cast-time spell landing).
local function OnCast(spellID, guid)
	-- The editor's "record" mode gets every cast.
	if ns.ProfilesUI and ns.ProfilesUI.OnCast then ns.ProfilesUI.OnCast(spellID) end

	local p = guid and pending[guid]
	if p then -- already handled when the cast started
		pending[guid] = nil
		if p.want then LearnDot(p.want) end -- DoT timers start when it lands
		return
	end

	if not (hud and Tracker.Tracking()) or Tracker.finished or #Tracker.seq == 0 then return end
	local want = Tracker.seq[Tracker.step]
	if ns.SameSpell(want, spellID) then
		LearnDot(want)
		Advance()
	elseif Follows() and InRotation(spellID) then
		Follow(spellID)
	elseif InRotation(spellID) and not IsReactive(spellID) then
		-- Only flag spells that are part of this rotation; ignore unrelated
		-- casts like buffs, food or mounts. Procs (Revenge, Overpower) are
		-- meant to be pressed whenever they light up, so they never flash.
		Flash()
	end
end

-- The cast was interrupted or failed: undo the early move.
local function OnCastStopped(guid)
	local p = guid and pending[guid]
	if not p then return end
	pending[guid] = nil
	if p.step then
		Tracker.step, Tracker.finished, Tracker.untouched = p.step, p.finished, p.untouched
		Render()
	end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit, castGUID, spellID)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if not ns.Readable(spellID) then
			if hud and hud:IsShown() and spellID ~= nil then UpdateStatus("|cffff8040casts hidden here|r") end
			return
		end
		lastCastAt[ns.SpellName(spellID)] = GetTime()
		Tracker.LogCast(ns.SpellName(spellID))
		if InRotation(spellID) or (Priority() and not (ns.Watch and ns.Watch.IsWatched(spellID))) then
			Tracker.PushHistory(spellID)
		end
		OnCast(spellID, ns.Readable(castGUID) and castGUID or nil)
		-- (a cast that didn't move the rotation still goes on the left)
		if Conveyor() and not Priority() then Render() end
	elseif event == "UNIT_SPELLCAST_START" then
		if ns.Readable(spellID) and ns.Readable(castGUID) and castGUID then OnCastStart(spellID, castGUID) end
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
		if ns.Readable(castGUID) then OnCastStopped(castGUID) end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Progress from the opening cast counts; a stray cast long before the
		-- pull (testing a spell, a missed target) doesn't.
		local profile = ns.Profiles.Active()
		if profile and profile.resetOnCombatEnd and Tracker.step > 1 and not Tracker.finished
			and (GetTime() - (Tracker.lastAdvance or 0)) > 5 then
			Tracker.Reset()
		end
		Tracker.UpdateVisibility()
		Render()
	elseif event == "PLAYER_REGEN_ENABLED" then
		ClearDotTimers() -- fight over: the next pull starts with no DoTs up
		wipe(passed)
		wipe(Tracker.history) -- (the conveyor starts the next fight empty on the left)
		local profile = ns.Profiles.Active()
		-- (the compact look always starts the next fight from step 1)
		if profile and (profile.resetOnCombatEnd or ns.db.hud.style == "compact") then Tracker.Reset() end
		Tracker.UpdateVisibility()
		Render()
	elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_SPECIALIZATION_CHANGED" then
		buttons = nil -- bar addons create their buttons late
		wipe(keyCache)
		Tracker.Refresh()
		C_Timer.After(2, Tracker.UpdateKeybinds)
	elseif event == "PLAYER_TARGET_CHANGED" or event == "UNIT_AURA" or event == "SPELL_UPDATE_USABLE"
		or event == "SPELL_UPDATE_COOLDOWN" or event == "UPDATE_SHAPESHIFT_FORM" then
		if event == "UNIT_AURA" and unit == "player" then Tracker.UpdateWatch() end
		-- A druid shifting into or out of Bear Form: auto-switch may now pick
		-- the Bear (or Cat) rotation.
		if event == "UPDATE_SHAPESHIFT_FORM" and ns.Profiles.AutoEnabled() and not Priority()
			and ns.Profiles.ActiveName() ~= Tracker.lastActive then
			Tracker.Refresh(true)
			return
		end
		if event == "PLAYER_TARGET_CHANGED" then Render() end -- (wakes up / rests)
		-- Ran out of mana for the step, or have it again: melee <-> spell.
		if event == "SPELL_UPDATE_USABLE" and #Tracker.seq > 0 and Starved() ~= (Tracker.oom or false) then Render() end
		-- Nothing cast yet: re-check from the top, so a step skipped a moment
		-- ago comes back once it's allowed (switch to Battle Stance and
		-- Charge reappears; Bloodrage's cooldown runs out).
		if Tracker.untouched and #Tracker.seq > 0 then
			local before = Tracker.step
			Tracker.step, Tracker.finished = 1, false
			Settle()
			if Tracker.step ~= before then Render() end
			return
		end
		-- Waiting on a DoT that's already on this target, a buff you already
		-- have, a proc that just faded, or a step on cooldown? Move on.
		local cur = Tracker.seq[Tracker.step]
		if not Tracker.finished and #Tracker.seq > 0
			and (DotUp(cur) or BuffUp(cur) or TotemUp(cur) or NotNow(cur) or OnCooldown(cur) or NotWorth(cur) or Passed(cur) or TooFew(cur) or WrongRange(cur)) then
			Settle()
			Render()
		end
	elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED"
		or event == "UPDATE_BONUS_ACTIONBAR" or event == "UPDATE_BINDINGS" then
		-- Bar addons update their hotkey text a moment later.
		C_Timer.After(0.2, Tracker.UpdateKeybinds)
		Tracker.UpdateGlow()
	elseif event == "SPELLS_CHANGED" or event == "CHARACTER_POINTS_CHANGED" then
		-- A talent or new spell may make a different rotation usable. Only
		-- rebuild if the selected rotation actually changes.
		ns.knownByName, ns.knownIdByName = nil, nil
		local had, name = Tracker.lastActive, ns.Profiles.ActiveName()
		Tracker.Refresh(true) -- newly learned steps appear
		if had and name and name ~= had then ns.Print("Switched rotation profile to", name) end
	elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
		-- Items in rotations come and go (last grenade thrown, trinket swapped).
		local had, profile, name = Tracker.lastActive, ns.Profiles.Active()
		local hasItems = false
		for _, id in ipairs(profile and profile.spells or {}) do
			if ns.IsItem(id) then hasItems = true; break end
		end
		-- A paladin's weapon picks the spec (shield = Protection): the
		-- watch row changes even when the rotation doesn't.
		local spec = ns.PlaySpec()
		local specChanged = Tracker.lastSpec ~= nil and spec ~= Tracker.lastSpec
		Tracker.lastSpec = spec
		if hasItems or name ~= had or specChanged then
			Tracker.Refresh(true)
			if had and name and name ~= had then
				ns.Print("Switched rotation profile to", name, specChanged and ("- " .. ns.PlaySpecText()) or "")
			end
		end
	elseif event == "PLAYER_LEVEL_UP" then
		-- With auto-switch on, a new level may select a different profile.
		local before = ns.Profiles.ActiveName()
		C_Timer.After(1.5, function()
			Tracker.Refresh()
			local now = ns.Profiles.ActiveName()
			if now and now ~= before then ns.Print("Switched rotation profile to", now) end
		end)
	end
end)

function Tracker.Init()
	events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED" }) do
		pcall(events.RegisterUnitEvent, events, e, "player")
	end
	events:RegisterEvent("PLAYER_REGEN_DISABLED")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("PLAYER_LEVEL_UP")
	pcall(events.RegisterEvent, events, "PLAYER_TARGET_CHANGED")
	pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "target", "player")
	pcall(events.RegisterEvent, events, "SPELL_UPDATE_USABLE")
	pcall(events.RegisterEvent, events, "SPELL_UPDATE_COOLDOWN")
	pcall(events.RegisterEvent, events, "UPDATE_SHAPESHIFT_FORM") -- stance changes
	pcall(events.RegisterEvent, events, "PLAYER_SPECIALIZATION_CHANGED")
	pcall(events.RegisterEvent, events, "SPELLS_CHANGED")
	pcall(events.RegisterEvent, events, "CHARACTER_POINTS_CHANGED")
	for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
		"UPDATE_BINDINGS", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do
		pcall(events.RegisterEvent, events, e)
	end
	ns.Engine.Init()
	-- melee range / shooting range (Tracker.RangeCheck)
	local acc = 0
	events:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc < 0.25 then return end
		acc = 0
		Tracker.RangeCheck()
	end)
end

-- Key binding entry points (see Bindings.xml)
function RotationBuilder_ToggleHUD() if ns.db then Tracker.Toggle() end end
function RotationBuilder_ResetSequence() if ns.db then Tracker.Reset() end end
