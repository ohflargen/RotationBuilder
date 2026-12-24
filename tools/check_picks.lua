-- Checks RotationBuilder's own talent builds (TalentPicks.lua) against /rb dump data:
--
--   luajit tools/check_picks.lua ../../../WTF/Account/MKWALTER/SavedVariables/RotationBuilder.lua TalentPicks.lua
--
-- Each pick: talents exist, ranks <= max, and every point's row is open (5
-- points per row in that spec's column) at the level the build takes it.
dofile(arg[1])
local ns = { TalentPlans = {} }
local chunk = assert(loadfile(arg[2]))
chunk("RotationBuilder", ns)

local byClass = {}
for key, rec in pairs(RotationBuilderDump) do byClass[rec.class] = rec end

local function Column(x) if x < 4000 then return 1 elseif x < 8500 then return 2 else return 3 end end
local bad = 0
for class, plans in pairs(ns.TalentPlans) do
	local rec = byClass[class]
	if not rec then print(class .. ": no dump, skipped") else
		local tal = {}
		for _, t in ipairs(rec.talents) do tal[t.name] = t end
		for _, plan in ipairs(plans) do
			if plan.pick then
				local spent, inCol, have, point = {}, { 0, 0, 0 }, {}, 0
				for _, s in ipairs(plan.steps) do
					local t = tal[s[1]]
					if not t then print(class, plan.label, "unknown talent", s[1]); bad = bad + 1 else
						if s[2] > (t.maxRank or 0) then print(class, plan.label, s[1], "rank", s[2], "> max", t.maxRank); bad = bad + 1 end
						local row = math.floor((t.posY - 2130) / 600 + 0.5) + 1
						local col = Column(t.posX)
						for r = (have[s[1]] or 0) + 1, s[2] do
							point = point + 1
							local need = 5 * (row - 1)
							if inCol[col] < need then
								print(string.format("%s %s: %s rank %d at level %d: row %d needs %d in its tree, has %d",
									class, plan.label, s[1], r, 9 + point, row, need, inCol[col]))
								bad = bad + 1
							end
							inCol[col] = inCol[col] + 1
						end
						have[s[1]] = math.max(have[s[1]] or 0, s[2])
					end
				end
				print(string.format("%s %s: %d points (%d/%d/%d)", class, plan.label, point, inCol[1], inCol[2], inCol[3]))
				if point ~= 51 then bad = bad + 1 end
			end
		end
	end
end
print(bad == 0 and "ALL PICKS LEGAL" or (bad .. " PROBLEMS"))
