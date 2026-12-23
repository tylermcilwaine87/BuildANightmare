-- client: plays _G.SNAP = { MirrorWarden = { "Combo3", ... }, ... } on each LabBoss_<id>_1 and prints, for the wrists, heads, tails and arms the
-- floor step may lift (FightAim.Clear / Trail / Rest), the biggest turn in one frame, per clip, and when. [SNAP]
local RS = game:GetService("RunService")
local lib = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.BossPoses)
local left = 0
for id, names in _G.SNAP do
	local m = workspace:FindFirstChild("LabBoss_" .. id .. "_1")
	local joints = {}
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") and (d.Name:find("_Hand$") or d.Name == "Joint_Head" or d.Name:find("Tail") or d.Name:find("^Joint_%a+Arm$") or d.Name:find("Ankle")) then table.insert(joints, d) end end
	left += 1
	task.spawn(function()
		for _, name in names do
			local d = lib[id][name]
			local hit = d.Duration * 0.45
			for _, k in d.Markers or {} do if k[2] == "Hit" then hit = k[1] break end end
			m:SetAttribute("ActionName", name) m:SetAttribute("ActionWindup", hit) m:SetAttribute("ActionDuration", d.Duration) m:SetAttribute("ActionSeq", (m:GetAttribute("ActionSeq") or 0) + 1)
			local last, most, t0 = {}, {}, os.clock()
			for _, j in joints do last[j] = j.Transform.Rotation end
			while os.clock() - t0 < d.Duration do
				local dt = RS.RenderStepped:Wait()
				for _, j in joints do
					local _, a = (last[j]:Inverse() * j.Transform.Rotation):ToAxisAngle()
					a = math.deg(math.abs(a)) * math.min(1, (1 / 60) / dt)
					if a > (most[j] and most[j][1] or 0) then most[j] = { a, os.clock() - t0 } end
					last[j] = j.Transform.Rotation
				end
			end
			local o = {} for j, v in most do if v[1] > 20 then table.insert(o, string.format("%s %.0f@%.2f", j.Name, v[1], v[2])) end end table.sort(o)
			print("[SNAP]", id, name, #o > 0 and table.concat(o, " ") or "none over 20 deg") task.wait(0.4)
		end
		left -= 1 if left == 0 then print("[SNAP] done") end
	end)
end
