-- client: plays _G.CLIPS on the _G.LEGS lab body, one after another, and prints for each frame its lowest arm is more than
-- _G.LEAST in the test floor (601), or (_G.GAP) round each hit: arm low L/R, shoulder and elbow heights L/R, body pitch. [AT] (_G.PAWS: front feet and back feet instead.)
local PS = game.Players.LocalPlayer.PlayerScripts.Client.Controllers
local P, Outline = require(PS.NightmarePoses), require(PS.Outline)
local pool = {}
for _, m in workspace:GetDescendants() do
	if m:IsA("Model") and m.Name:find("^Lab_") and m.Name:find(_G.LEGS) and m.PrimaryPart then table.insert(pool, m) end
end
for i, clip in _G.CLIPS do
	task.spawn(function()
		task.wait(math.floor((i - 1) / #pool) * 3.2)
		local m = pool[(i - 1) % #pool + 1]
		local lib = P[m:GetAttribute("Archetype") or "Biped"] or {}
		local d = lib[clip] or P.Common[clip]
		local hit = d.Duration * 0.45
		for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
		local arms = { L = {}, R = {} }
		for _, p in m:GetDescendants() do
			local side = not _G.PAWS and p:IsA("BasePart") and p.Transparency < 1 and p.Name:match("^(%a)%a+Arm_%d")
			if side then arms[side][p] = Outline.Of(m, p) end
			if _G.PAWS and p:IsA("BasePart") and p.Transparency < 1 and p.Name:find("^Legs_%d") then -- (front feet as L, back as R)
				local ahead = (p.Position - m.PrimaryPart.Position):Dot(m.PrimaryPart.CFrame.LookVector) > 0
				arms[ahead and "L" or "R"][p] = Outline.Of(m, p)
			end
		end
		local js = {}
		for _, n in { "Joint_LeftArm", "Elbow_Left", "Joint_RightArm", "Elbow_Right" } do
			for _, j in m:GetDescendants() do if j:IsA("Motor6D") and j.Name:find(n) then js[n] = j break end end
		end
		m:SetAttribute("ActionName", clip) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration)
		m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
		local t0, o = os.clock(), {}
		while os.clock() - t0 < d.Duration + 0.1 do
			game:GetService("RunService").RenderStepped:Wait()
			local t, low, who = os.clock() - t0, { L = 99, R = 99 }, {}
			for s, list in arms do for p, pts in list do for _, v in pts do
				local y = (p.CFrame * v).Y - 601
				if y < low[s] then low[s] = y who[s] = p.Name:match("%d+$") end
			end end end
			local near = false
			for _, b in d.Ground or { { T = hit } } do if math.abs(t - b.T - 0.07) < 0.13 then near = true end end
			if _G.GAP and near or not _G.GAP and math.min(low.L, low.R) < -(_G.LEAST or 0.13) then
				local h = {}
				for _, n in { "Joint_LeftArm", "Elbow_Left", "Joint_RightArm", "Elbow_Right" } do
					local j = js[n] table.insert(h, j and string.format("%.1f", (j.Part0.CFrame * j.C0).Position.Y - 601) or "?")
				end
				table.insert(o, string.format("%.2f:%.2f(%s)/%.2f(%s) %s", t, low.L, who.L or "", low.R, who.R or "", table.concat(h, ",")))
			end
		end
		local g = {}
		for _, b in d.Ground or {} do table.insert(g, string.format("%.2f%s%s", b.T, b.Left and "L" or "", b.Right and "R" or "")) end
		for k = 1, math.max(#o, 1), 5 do print("[AT]", _G.LEGS, clip, "Ground", table.concat(g, " "), "|", table.concat(o, " | ", k, math.min(k + 4, #o))) end
	end)
end
