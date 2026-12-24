-- client: for 9 s, at each damage event on the player's Nightmare: how many degrees its body and head turned in the 0.2 s
-- after it, and in the 0.2 s before (srv_tick.luau). [TICK]
local P, RS = game.Players.LocalPlayer, game:GetService("RunService")
local m for _, x in game:GetService("CollectionService"):GetTagged("Nightmare") do if x:GetAttribute("OwnerUserId") == P.UserId then m = x end end
local core, head for _, j in m:GetDescendants() do if j:IsA("Motor6D") then if j.Name == "Joint_Core" then core = j elseif j.Name == "Joint_Head" then head = j end end end
local log, events = {}, {}
local function turn(a, b) local _, t = a:ToObjectSpace(b):ToAxisAngle() return math.deg(math.abs(t)) end
RS:BindToRenderStep("TickWatch", Enum.RenderPriority.Last.Value + 60, function() table.insert(log, { os.clock(), core.Transform, head.Transform }) end)
local c = require(game.ReplicatedStorage.Shared.Net).Get("CombatFeedback").OnClientEvent:Connect(function(k, d) if k == "Damage" and d.Target == m then table.insert(events, { os.clock(), d.Source, d.Amount }) end end)
task.delay(9, function()
	RS:UnbindFromRenderStep("TickWatch") c:Disconnect()
	local function most(from, to)
		local first, big, big2
		for _, r in log do if r[1] >= from and r[1] <= to then first = first or r big = math.max(big or 0, turn(first[2], r[2])) big2 = math.max(big2 or 0, turn(first[3], r[3])) end end
		return big or 0, big2 or 0
	end
	for _, e in events do
		local a, b = most(e[1] - 0.2, e[1] - 0.001) local c1, d1 = most(e[1] - 0.001, e[1] + 0.2)
		print(string.format("[TICK] %s for %s: body %.1f deg, head %.1f (just before: %.1f, %.1f)", tostring(e[2]), tostring(e[3]), c1, d1, a, b))
	end
	print("[TICK] done,", #events, "events")
end)
