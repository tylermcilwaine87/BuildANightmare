-- client: plays _G.CLIPS on the first Lab_<_G.LEGS> body and prints each frame a leg piece is over _G.LEAST (0.12) under the
-- floor (601, real outline): time, piece, depth, how far that leg's foot is off the floor, the middle's height. [SH]
local PS = game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local P, Outline = require(PS.NightmarePoses), require(PS.Outline)
local body for _, m in workspace:GetDescendants() do if m:IsA("Model") and m.Name == "Lab_" .. _G.LEGS and m.PrimaryPart then body = m break end end
local lib = P[body:GetAttribute("Archetype") or "Biped"] or {}
local legs, core = {}, body:FindFirstChild("Core_Root", true)
for _, p in body:GetDescendants() do
	if p:IsA("BasePart") and p.Name:find("^Legs_%d") and p.Transparency < 1 then
		local on for _, w in body:GetDescendants() do if (w:IsA("Weld") or w:IsA("WeldConstraint")) and (w.Part0 == p or w.Part1 == p) then on = (w.Part0 == p and w.Part1 or w.Part0).Name end end
		legs[p] = { Tips = Outline.Of(body, p), On = on }
	end
end
task.spawn(function()
	for _, name in _G.CLIPS do
		local d = lib[name] or P.Common[name]
		local hit = d.Duration * 0.45
		for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
		body:SetAttribute("ActionName", name) body:SetAttribute("ActionWindup", hit) body:SetAttribute("ActionDuration", d.Duration)
		body:SetAttribute("ActionSeq", (body:GetAttribute("ActionSeq") or 0) + 1)
		local t0, o = os.clock(), {}
		while os.clock() - t0 < d.Duration + 0.1 do
			local dt = game:GetService("RunService").RenderStepped:Wait()
			local worst, who = -(_G.LEAST or 0.12), nil
			for p, x in legs do local y = 99 for _, v in x.Tips do y = math.min(y, (p.CFrame * v).Y - 601) end x.Y = y if y < worst then worst, who = y, p end end
			if who then table.insert(o, string.format("%.2f %s(%s)%.2f mid%.2f dt%.0f", os.clock() - t0, who.Name, tostring(legs[who].On), worst, core.Position.Y - 601, dt * 1000)) end
		end
		print("[SH]", name, "hit", hit, #o, "frames:", table.concat(o, " | "):sub(1, 900))
	end
	print("[SH] done")
end)
