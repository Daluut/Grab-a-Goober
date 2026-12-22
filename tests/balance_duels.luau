-- BALANCE BOUTS (tools/duel_balance.py puts the test world and the game in front of this and fills in PAIRS, LEVEL, SEED).
-- CPU against CPU on the real server scripts: one round a bout, sides swapped every other bout, several matches at once.
-- Prints one line a bout: BOUT a b winner seconds (winner 0 = a draw)
local LIMIT = 75 -- game seconds before a bout that never ended is called a draw (a round is 60)
local CFrame, Vector3 = E.CFrame, E.Vector3
math.randomseed(SEED)
DuelConfig.Rounds.ToWin = 1
for _, k in ipairs({ "VersusTime", "IntroTime", "EntranceTime", "KoTime" }) do
	DuelConfig.Rounds[k] = 0.05
end
local over = {} -- [folder] = side that won
local MatchB = env.require(sfolder.Match)
local new = MatchB.new
MatchB.new = function(folder, hooks)
	local tell = hooks.MatchOver
	hooks.MatchOver = function(champ, ...)
		over[folder] = champ
		return tell(champ, ...)
	end
	return new(folder, hooks)
end
local MMb = env.require(sfolder.MatchManager)
local running, nextJob = {}, 1
local function start()
	local job = PAIRS[nextJob]
	if not job then
		return false
	end
	nextJob += 1
	local a, b = job[1], job[2]
	local left, right = a, b
	if job[3] % 2 == 0 then
		left, right = b, a
	end
	local inst = MMb.Group("party", nil, { { Slot = 1, Fighter = left }, { Slot = 2, Fighter = right } }, 2, { MapId = "LanternShrine", Level = LEVEL })
	assert(inst, "no room for a match")
	table.insert(running, { Inst = inst, A = a, B = b, Left = left, Right = right, T0 = E.os.clock() })
	return true
end
-- THE BODIES MOVE (the test world has no physics): walking pulls a fighter on the ground to their walking speed, a
-- push fades the way a Humanoid brings itself back, gravity and the floor; the walls are the server's own (keepHonest)
local GROUND, AIR = 260, 90 -- studs a second, each second
E.game:GetService("RunService").Heartbeat:Connect(function(dt)
	for _, r in ipairs(running) do
		for slot = 1, 2 do
			local o = r.Inst.Slots[slot]
			local m = o and o.Character
			local root = m and m.Parent and m:FindFirstChild("HumanoidRootPart")
			if root and not root.Anchored then
				local hum = m:FindFirstChildOfClass("Humanoid")
				local v, p = root.AssemblyLinearVelocity, root.Position
				local floor = r.Inst.FloorY + DuelConfig.RootHeight()
				local up = p.Y > floor + 0.02 or v.Y > 0.1
				local want = hum.MoveDirection.X * hum.WalkSpeed
				local step = (up and AIR or GROUND) * dt
				local vx = v.X + math.clamp(want - v.X, -step, step)
				local vy = up and v.Y - E.workspace.Gravity * dt or 0
				local y = p.Y + vy * dt
				if y <= floor then
					y, vy = floor, 0
				end
				root.CFrame = CFrame.new(p.X + vx * dt, y, 0)
				root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
			end
		end
	end
end)
for _ = 1, 8 do
	start()
end
while #running > 0 do
	E.__STEP(0.25)
	for i = #running, 1, -1 do
		local r = running[i]
		local t = E.os.clock() - r.T0
		local champ = over[r.Inst.Folder]
		if champ ~= nil or t > LIMIT then
			over[r.Inst.Folder] = nil
			print("BOUT", r.A, r.B, champ == 1 and r.Left or champ == 2 and r.Right or 0, string.format("%.1f", t))
			table.remove(running, i)
			MMb.Close(r.Inst)
			start()
		end
	end
end
print("ERRORS", #E.__shared.ERRORS, E.__shared.ERRORS[1] or "")
