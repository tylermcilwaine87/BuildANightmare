-- server: the test body's yaw each Heartbeat, facing-align toggles and AutoRotate (prints [YW])
local P = game.Players:GetPlayers()[1]
local m = game.ServerStorage.DevBridge:Invoke("NightmareSpawnService", "GetNightmare", P)
local r = m.PrimaryPart
local h = m:FindFirstChildOfClass("Humanoid")
local align = r:FindFirstChild("FacingAlign")
local rows, t0, prevYaw, prevD, flips, toggles, prevEn = {}, os.clock(), nil, 0, 0, 0, nil
local c; c = game:GetService("RunService").Heartbeat:Connect(function()
	local l = r.CFrame.LookVector
	local yaw = math.deg(math.atan2(-l.X, -l.Z))
	if prevYaw then
		local d = (yaw - prevYaw + 540) % 360 - 180
		if math.abs(d) > 3 and math.abs(prevD) > 3 and math.sign(d) ~= math.sign(prevD) then flips += 1 end
		prevD = d
		if #rows < 160 and math.abs(d) > 2 then table.insert(rows, string.format("%.0f%s%s", d, align.Enabled and "A" or "", h.AutoRotate and "R" or "")) end
	end
	prevYaw = yaw
	if prevEn ~= nil and prevEn ~= align.Enabled then toggles += 1 end
	prevEn = align.Enabled
	if os.clock() - t0 > (_G.YW_SECONDS or 12) then
		c:Disconnect()
		print("[YW] sign flips", flips, "align toggles", toggles)
		for i = 1, #rows, 40 do print("[YW]", table.concat(rows, " ", i, math.min(i + 39, #rows))) end
	end
end)
