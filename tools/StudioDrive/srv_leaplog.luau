-- server: from each start of an action to 0.9 s on, how far apart the companion and its nearest enemy are, and how fast it
-- is going at them: does a leap arrive with its blow? [LEAP]  (with srv_playfight's ONE enemy)
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
print("[LEAP] root", m.PrimaryPart.Size, "box", m:GetExtentsSize())
local c
c = m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
	local a = m:GetAttribute("ActionName")
	if not (_G.LEAP_FOR or {})[a] then return end
	local e, near = nil, 40
	for _, x in game:GetService("CollectionService"):GetTagged("Enemy") do
		local d = x.PrimaryPart and (x.PrimaryPart.Position - m.PrimaryPart.Position).Magnitude or 99
		if d < near then e, near = x, d end
	end
	if not e then return end
	local t0, row, nextAt = os.clock(), {}, 0
	while os.clock() - t0 < 0.9 and e.Parent and m.Parent do
		local t = os.clock() - t0
		if t >= nextAt then
			nextAt += 0.1
			local to = (e.PrimaryPart.Position - m.PrimaryPart.Position) * Vector3.new(1, 0, 1)
			table.insert(row, string.format("%.1f/%.0f", to.Magnitude, m.PrimaryPart.AssemblyLinearVelocity:Dot(to.Unit)))
		end
		task.wait()
	end
	print("[LEAP]", a, "radius", e.PrimaryPart.Size.X / 2, table.concat(row, " "))
end)
task.delay(_G.LEAP_SECONDS or 40, function() c:Disconnect() end)
