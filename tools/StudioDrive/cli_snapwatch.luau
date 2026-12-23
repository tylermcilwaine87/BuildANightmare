-- client: for _G.SW_SECONDS, the fastest any upper-body joint turns in one frame (deg/s), per joint,
-- and when (seconds from start); the top moments overall. Prints [SW]. A clip handing off to the next
-- shows as a spike if it pops.
local P = game.Players.LocalPlayer
local RS = game:GetService("RunService")
local m
for _, x in workspace:GetDescendants() do if x:IsA("Model") and x:GetAttribute("OwnerUserId") == P.UserId and x:GetAttribute("BodyParts") then local r = x.PrimaryPart or x:FindFirstChild("HumanoidRootPart"); if not m or (r and r.Position.Y > 500) then m = x end end end
local watch = {}
for _, j in m:GetDescendants() do
	if j:IsA("Motor6D") and (j.Name == "Joint_Core" or j.Name == "Joint_Head" or j.Name:find("Arm")) then watch[j.Name] = j end
end
local last, worst, t0, prevT = {}, {}, os.clock(), os.clock()
local starts, hand = {}, nil
m:GetAttributeChangedSignal("ActionSeq"):Connect(function()
	hand = { at = os.clock(), name = tostring(m:GetAttribute("ActionName")), peak = 0, joint = "", ends = os.clock() + (m:GetAttribute("ActionDuration") or 1), out = 0, outJoint = "" }
	table.insert(starts, hand)
end)
RS:BindToRenderStep("SnapWatch", Enum.RenderPriority.Last.Value + 54, function()
	local now = os.clock()
	local dt = now - prevT
	prevT = now
	for name, j in watch do
		local cf = j.Transform
		if last[name] and dt > 1e-3 then
			local _, a = (last[name]:Inverse() * cf):ToAxisAngle()
			local speed = math.deg(math.abs(a)) / dt
			local w = worst[name]
			if not w or speed > w[1] then worst[name] = { speed, now - t0 } end
			-- (the first 0.12 s of a clip: the hand-off from what the body was doing)
			if hand and now - hand.at < 0.12 and speed > hand.peak then hand.peak, hand.joint = speed, name end
			if hand and now > hand.ends - 0.02 and now < hand.ends + 0.35 and speed > hand.out then hand.out, hand.outJoint = speed, name end
		end
		last[name] = cf
	end
	if now - t0 > (_G.SW_SECONDS or 6) then
		RS:UnbindFromRenderStep("SnapWatch")
		local o = {}
		for name, w in worst do table.insert(o, string.format("%s %.0f@%.2f", name:gsub("Joint_", ""):gsub("Sub_", ""), w[1], w[2])) end
		table.sort(o)
		print("[SW]", _G.SW_LABEL or "", "| starts", (function() local s = {} for _, h in starts do table.insert(s, string.format("%.2f %s in %.0f %s out %.0f %s", h.at - t0, h.name, h.peak, h.joint, h.out, h.outJoint)) end return table.concat(s, ", ") end)(), "|", table.concat(o, " "))
	end
end)
