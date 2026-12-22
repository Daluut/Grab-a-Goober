--[[
	REWARDS  (ServerScriptService.Duels.Rewards)   pays a finished match (RewardConfig has every number)
	Rewards.Match(player, c) -> result     c = RewardConfig's fields that belong to the match (Mode, Won, Cpu, Forfeit,
	  Seconds, Perfects, Comeback, Clear) plus Fighter (name), Online and Opponent (a text naming who they
	  fought: the same text again and again pays less). The rest (streak, first win today, coins today, VIP) is
	  read from the player's own profile.
	Rewards.Tutorial(player) -> coins      once per profile
	The client gets Net "Rewards" { Lines, Coins, Xp, Won } for the results screen.
	Saved in the profile: Day = { D (UTC day), Coins, Won }, Same = { Key, N }, Clears = { [fighter] = true }.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))
local RewardConfig = require(RS.Duels:WaitForChild("RewardConfig"))
local Profile = require(script.Parent:WaitForChild("Profile"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))

local Rewards = { Now = os.time }
local net

local function today(d)
	local day = math.floor(Rewards.Now() / 86400)
	if d.Day.D ~= day then
		d.Day = { D = day, Coins = 0, Won = false }
	end
	return d.Day
end

function Rewards.Match(player, c)
	local d = Profile.Get(player)
	if not d then
		return nil
	end
	local day = today(d)
	local st = d.Prog.Stats
	if c.Opponent then
		if d.Same.Key == c.Opponent then
			d.Same.N += 1
		else
			d.Same = { Key = c.Opponent, N = 1 }
		end
	end
	local calc = table.clone(c)
	calc.Streak = c.Won and st.Streak + 1 or 0
	calc.FirstWin = c.Won and not day.Won
	calc.Same = c.Opponent and d.Same.N or 1
	calc.Today = day.Coins
	calc.Vip = d.Passes.Vip == true
	calc.FirstClear = c.Clear and c.Fighter ~= nil and not d.Clears[c.Fighter]
	local r = RewardConfig.Lines(calc)
	if c.Won and c.Online and c.Mode:sub(1, 6) == "Casual" then -- (the weekly casual board)
		local week = Leaderboard.Week()
		d.Week = d.Week.W == week and d.Week or { W = week, N = 0 }
		d.Week.N += 1
	end
	if c.Won then
		d.Wins += 1
	else
		d.Losses += 1
	end
	if r.Rate > 0 then
		day.Won = day.Won or c.Won == true
		if calc.FirstClear then
			d.Clears[c.Fighter] = true
		end
	end
	day.Coins += r.Coins
	if r.Coins > 0 then
		Profile.Grant(player, r.Coins, "match:" .. tostring(c.Mode))
	end
	Progress.Match(player, { Won = c.Won, Fighter = c.Fighter, Rate = r.Rate, Online = c.Online, Xp = r.Xp })
	Profile.Changed(player)
	r.Won = c.Won == true
	if net and player.Parent then
		net:FireClient(player, "Rewards", r)
	end
	return r
end

function Rewards.Tutorial(player)
	local d = Profile.Get(player)
	if not d or d.TutorialDone then
		return 0
	end
	d.TutorialDone = true
	local coins = RewardConfig.Tutorial[1]
	Profile.Grant(player, coins, "tutorial")
	if net then
		net:FireClient(player, "Coins", coins, "Tutorial")
	end
	Progress.Tutorial(player, RewardConfig.Tutorial[2])
	return coins
end

function Rewards.Init(remote)
	net = remote
end

return Rewards
