-- client: plays _G.CLIP on the Lab_ bodies of each leg type and prints, every 0.1 s, how high its middle is, how much
-- of the body's drop is used, and its lowest arm, leg and tail pieces over the test floor (601), by their real outline. [ST]
local PS = game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local P, Outline = require(PS.NightmarePoses), require(PS.Outline)
local seen = {}
for _, m in workspace:GetDescendants() do
	if not (m:IsA("Model") and m.Name:find("^Lab_") and m.PrimaryPart) or seen[m.Name] then continue end
	seen[m.Name] = true
	task.spawn(function()
		local lib = P[m:GetAttribute("Archetype") or "Biped"] or {}
		local d = lib[_G.CLIP] or P.Common[_G.CLIP]
		local hit = d.Duration * 0.45
		for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
		local all, core, joint = {}, m:FindFirstChild("Core_Root", true), m:FindFirstChild("Joint_Core", true)
		for _, p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then all[p] = Outline.Of(m, p) end end
		m:SetAttribute("ActionName", _G.CLIP) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, last, o = os.clock(), -1, {}
		while os.clock() - t0 < d.Duration + 0.1 do
			game:GetService("RunService").RenderStepped:Wait()
			local t = os.clock() - t0
			if t - last < 0.1 then continue end
			last = t
			local low = { Arm = 99, Legs = 99 }
			for p, list in all do
				local kind = p.Name:find("Arm_%d") and "Arm" or p.Name:find("^Legs_%d") and "Legs"
				if kind then for _, v in list do low[kind] = math.min(low[kind], (p.CFrame * v).Y - 601) end end
			end
			table.insert(o, string.format("%.1f:%.2f/%.2f/%.2f", t, core.Position.Y - 601, low.Arm, low.Legs))
		end
		print("[ST]", m.Name, _G.CLIP, "hit", hit, "Ground", d.Ground and #d.Ground or "none", "(t: middle/arm/legs)", table.concat(o, " "))
	end)
end
