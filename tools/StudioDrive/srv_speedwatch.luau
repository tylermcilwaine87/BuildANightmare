-- server: samples the test body's planar speed every Heartbeat for _G.SW_SECONDS; counts dips (prints [SW])
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
local r = m.PrimaryPart
local rows, t0, prev, dips = {}, os.clock(), nil, 0
local c; c = game:GetService("RunService").Heartbeat:Connect(function(dt)
	local v = r.AssemblyLinearVelocity
	local sp = Vector3.new(v.X, 0, v.Z).Magnitude
	if prev and prev > 8 and sp < prev * 0.6 then dips += 1 end
	prev = sp
	if #rows < 120 and sp > 3 then table.insert(rows, string.format("%.0f", sp)) end
	if os.clock() - t0 > (_G.SW_SECONDS or 12) then
		c:Disconnect()
		print("[SW] dips", dips)
		for i = 1, #rows, 40 do print("[SW]", table.concat(rows, " ", i, math.min(i + 39, #rows))) end
	end
end)
