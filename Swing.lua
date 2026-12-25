local ADDON, ns = ...

-- Swing bar: a thin line under the tracker that shows whether your auto
-- attack is running (/rb swing).
--
--   green, filling   attacking: full = the next hit lands
--   orange           attacking, but the target is out of reach
--   red, pulsing     an enemy is in melee reach and auto attack is OFF
--   hidden           nothing to attack, or a caster who isn't using a wand
--
-- Casting a spell doesn't start auto attack in this game, so a shaman or
-- paladin can shock and judge a whole fight without a single swing.
--
-- Forever fires PLAYER_SWING (seconds, hand) at each swing. It has no event
-- for haste gained mid-swing or for a spell with a cast time restarting the
-- swing, so those two are worked out here; the next swing corrects them.

local S = { melee = false, ranged = false }
ns.Swing = S

local AUTO_ATTACK, AUTO_SHOT, SHOOT = 6603, 75, 5019
local HEIGHT = 12

local bar, driver
local swing -- { start, dur, ranged } of the running swing
local hardCast -- the spell with a cast time being cast

local function Read(v) if v ~= nil and ns.Readable(v) then return v end end
local function Ask(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return Read(v) end
end

local function Speed(ranged)
	local ok, main, _, shot = pcall(UnitAttackSpeed, "player")
	local v = ok and Read(ranged and shot or main) or nil
	return type(v) == "number" and v > 0 and v or nil
end

local function Enemy()
	return Ask(UnitExists, "target") and Ask(UnitCanAttack, "player", "target")
		and not Ask(UnitIsDead, "target") and true or false
end

-- Is the target in reach of the attack? true, false, or nil (no answer).
-- (C_SwingTimer.IsTargetWithinSwingRange answers nil on Forever; the
-- spellbook's Auto Attack does answer.)
local function InReach(ranged)
	local v = Ask(C_Spell and C_Spell.IsSpellInRange, ranged and (S.class == "HUNTER" and AUTO_SHOT or SHOOT) or AUTO_ATTACK, "target")
	if v == 1 then return true elseif v == 0 then return false end
	return v
end

-- Should this character be swinging at an enemy next to it? Casters aren't
-- nagged; a druid only in a form that fights in melee.
local function Fights()
	local c = S.class
	if c == "DRUID" then
		local form = Ask(GetShapeshiftFormID)
		return form == 1 or form == 5 or form == 8 -- Cat, Bear, Dire Bear
	end
	if c == "SHAMAN" or c == "PALADIN" then
		local spec = tostring((ns.PlaySpec and ns.PlaySpec()) or ""):lower()
		return not (spec:find("elemental") or spec:find("restoration") or spec:find("holy"))
	end
	return c == "WARRIOR" or c == "ROGUE" or c == "HUNTER"
end

-- What the bar shows now: "swing", "ready", "far", "off" or nil (hidden),
-- and how full it is (0-1) with the seconds left.
function S.State(now)
	now = now or GetTime()
	if not Enemy() then return nil end
	if S.melee or S.ranged then
		if S.reach == false then return "far", 1 end
		if swing and now < swing.start + swing.dur then
			return "swing", (now - swing.start) / swing.dur, swing.start + swing.dur - now
		end
		return "ready", 1
	end
	if S.fights and S.reach == true then return "off", 1 end
	return nil
end

local LOOKS = {
	swing = { 0.25, 0.75, 0.3, "Attacking" },
	ready = { 0.25, 0.75, 0.3, "Attacking" },
	far = { 0.95, 0.55, 0.1, "Attacking: too far away" },
	off = { 0.9, 0.12, 0.1, "AUTO ATTACK IS OFF" },
}

local function Draw()
	local state, fill, left = nil, nil, nil
	if ns.db.hud.swing ~= false then state, fill, left = S.State() end
	if not state then
		if bar:IsShown() then bar:Hide() end
		S.shown = nil
		return
	end
	if state ~= S.shown then
		S.shown = state
		local l = LOOKS[state]
		bar:SetStatusBarColor(l[1], l[2], l[3])
		bar.text:SetText(l[4])
		if state == "off" then bar.pulse:Play() else bar.pulse:Stop() end
		bar:Show()
	end
	bar:SetValue(fill)
	bar.time:SetText(left and string.format("%.1f", left) or "")
end

local function Begin(ranged, dur)
	dur = Read(dur) or Speed(ranged)
	swing = type(dur) == "number" and dur > 0 and { start = GetTime(), dur = dur, ranged = ranged } or nil
end

-- Haste changed mid-swing: the time left shrinks or grows with it.
local function Rescale()
	local new = swing and Speed(swing.ranged)
	if not new or math.abs(new - swing.dur) < 0.001 then return end
	local now = GetTime()
	local done = math.min(1, (now - swing.start) / swing.dur)
	swing.start, swing.dur = now - done * new, new
end

-- After a login or /reload the game doesn't repeat the "attack started" event.
local function Seed()
	S.melee = Ask(C_Spell and C_Spell.IsCurrentSpell, AUTO_ATTACK) and true or false
	S.ranged = (Ask(C_Spell and C_Spell.IsAutoRepeatSpell, AUTO_SHOT) or Ask(C_Spell and C_Spell.IsAutoRepeatSpell, SHOOT)) and true or false
end

local function OnEvent(_, event, a, b, c)
	if event == "PLAYER_ENTER_COMBAT" then S.melee = true
	elseif event == "PLAYER_LEAVE_COMBAT" then S.melee = false
	elseif event == "START_AUTOREPEAT_SPELL" then S.ranged = true
	elseif event == "STOP_AUTOREPEAT_SPELL" then S.ranged = false
	elseif event == "PLAYER_DEAD" then S.melee, S.ranged, swing = false, false, nil
	elseif event == "PLAYER_ENTERING_WORLD" then Seed()
	elseif event == "PLAYER_SWING" then
		local hands = Enum and Enum.PlayerSwingType or {}
		local hand = Read(b)
		if hand ~= nil and hand == hands.OffHand then return end
		Begin(hand ~= nil and hand == hands.Ranged, a)
	elseif event == "UNIT_ATTACK_SPEED" then Rescale()
	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		if swing and (a == 16 or a == 18) then Begin(swing.ranged) end
	elseif event == "UNIT_SPELLCAST_START" then hardCast = Read(c)
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" then hardCast = nil
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local id = Read(c)
		if id and id == hardCast and id ~= AUTO_SHOT and swing then Begin(swing.ranged) end
		if id == hardCast then hardCast = nil end
	end
end

-- hud: the tracker's window; the bar hangs under it and hides with it.
function S.Attach(hud)
	if bar then return end
	bar = CreateFrame("StatusBar", nil, hud)
	bar:SetPoint("TOPLEFT", hud, "BOTTOMLEFT", 0, -3)
	bar:SetPoint("TOPRIGHT", hud, "BOTTOMRIGHT", 0, -3)
	bar:SetHeight(HEIGHT)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetMinMaxValues(0, 1)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.text:SetPoint("LEFT", 4, 0)
	bar.time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.time:SetPoint("RIGHT", -4, 0)
	bar.pulse = bar:CreateAnimationGroup()
	bar.pulse:SetLooping("BOUNCE")
	local fade = bar.pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.45)
	fade:SetDuration(0.4)
	bar:Hide()
	S.bar = bar

	-- (its own frame: a hidden bar gets no OnUpdate; this one stops with the tracker)
	driver = CreateFrame("Frame", nil, hud)
	local acc = 1
	driver:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc >= 0.2 then -- there's no event for moving in and out of reach
			acc = 0
			S.reach = nil
			if Enemy() then S.reach, S.fights = InReach(S.ranged), Fights() end
		end
		Draw()
	end)
	S.driver = driver
end

function S.Toggle(want)
	if want == nil then want = ns.db.hud.swing == false end
	ns.db.hud.swing = want
	return want
end

function S.Init()
	local _, class = UnitClass("player")
	S.class = class
	local events = CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	for _, e in ipairs({ "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL",
		"PLAYER_DEAD", "PLAYER_ENTERING_WORLD", "PLAYER_SWING", "PLAYER_EQUIPMENT_CHANGED" }) do
		pcall(events.RegisterEvent, events, e)
	end
	for _, e in ipairs({ "UNIT_ATTACK_SPEED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED" }) do
		pcall(events.RegisterUnitEvent, events, e, "player")
	end
end
