-- client: plays _G.CLIPS (names) on _G.BODY and, at the frame its shins go deepest under the floor (601), says where that leg's
-- hip, knee and ankle joints were over the floor, and the shin's lean. [KNEE]
local P = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.NightmarePoses)
local m = workspace:FindFirstChild(_G.BODY, true)
local lib = P[m:GetAttribute("Archetype") or "Biped"] or {}
local mot, shins, legsNow = {}, {}, nil
local function y(j) return j and (j.Part0.CFrame * j.C0).Position.Y - 601 or -9 end
for _, j in m:GetDescendants() do if j:IsA("Motor6D") then mot[j.Name] = j end end
for _, s in { "R", "L", "FR", "FL", "BR", "BL" } do
	local k = mot["Knee_" .. s]
	if k then
		local piece, big = nil, 0
		for _, w in m:GetDescendants() do if (w:IsA("WeldConstraint") or w:IsA("Weld")) and (w.Part0 == k.Part1 or w.Part1 == k.Part1) then local o = w.Part0 == k.Part1 and w.Part1 or w.Part0 if o and o.Size.Magnitude > big and o.Transparency < 1 then piece, big = o, o.Size.Magnitude end end end
		shins[s] = piece
	end
end
task.spawn(function()
	for _, n in _G.CLIPS do
		local d = lib[n] or P.Common[n]
		local hit = d.Duration * 0.45
		for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
		m:SetAttribute("ActionName", n) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, best, say = os.clock(), 0, "clean"
		while os.clock() - t0 < d.Duration + 0.2 do
			game:GetService("RunService").RenderStepped:Wait()
			for s, p in shins do
				local c, z = p.CFrame, p.Size
				local a, b, e = c.RightVector.Y * z.X, c.UpVector.Y * z.Y, c.LookVector.Y * z.Z
				local low = c.Position.Y - ((math.abs(a) + math.abs(b) + math.abs(e)) + math.sqrt(a * a + b * b + e * e)) / 4 - 601
				if low < best then
					best = low
					local all = {}
					for _, q in { "R", "L", "FR", "FL", "BR", "BL" } do if mot["Knee_" .. q] then
						local h, a = (mot["Sub_Legs_" .. q].Part0.CFrame * mot["Sub_Legs_" .. q].C0).Position, mot["Ankle_" .. q] and (mot["Ankle_" .. q].Part0.CFrame * mot["Ankle_" .. q].C0).Position or Vector3.zero
						table.insert(all, string.format("%s hip %.2f knee %.2f ankle %.2f out %.2f", q, h.Y - 601, y(mot["Knee_" .. q]), a.Y - 601, ((a - h) * Vector3.new(1, 0, 1)).Magnitude))
					end end
					legsNow = table.concat(all, " | ") .. string.format(" || core pitch %.0f deg", math.deg(math.asin(mot.Joint_Core.Part1.CFrame.LookVector.Y)))
					say = string.format("shin %s %.2f at %.2f s: hip %.2f knee %.2f ankle %.2f, long axis %.0f deg off level, its middle %.2f, core drop %.2f, keys legs %s", s, low, os.clock() - t0, y(mot["Sub_Legs_" .. s]), y(mot["Knee_" .. s]), y(mot["Ankle_" .. s]), math.deg(math.asin(math.clamp(math.abs(c.UpVector.Y), 0, 1))), c.Position.Y - 601, mot.Joint_Core.Transform.Y, tostring(d.Legs))
				end
			end
		end
		print("[KNEE]", m.Name, n, say)
		if _G.ALL_LEGS and legsNow then print("[KNEE] Lab    ", legsNow) end
	end
	print("[KNEE] done")
end)
