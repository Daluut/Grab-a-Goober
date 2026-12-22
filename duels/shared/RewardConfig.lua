--[[
	REWARD CONFIG  (ReplicatedStorage.Duels.RewardConfig)   what every match pays: all the numbers, one place
	The server works a match out with Reward.Lines and pays exactly that (Duels.Rewards); the results screen
	shows the same lines. A client never sends an amount. Training and private matches pay nothing.
	Amounts are { coins, account XP }; account XP also counts for the season.

	Reward.Lines(c) -> { Lines = { { Id, Text, Coins, Xp } }, Coins, Xp, Rate }      the lines add up to the total
	  c = { Mode = "Casual1" | ... | "Cpu" | "Arcade", Won, Cpu = CPU level,
	        Forfeit (the match ended because someone left), Seconds,
	        Streak = wins in a row with this one, FirstWin = first win today, Perfects = perfect rounds won,
	        Comeback, Same = matches in a row against this same opponent (this one counted), Today = coins from
	        matches so far today, Vip, Clear = the arcade ladder is done, FirstClear = first time with this fighter }
]]
local Reward = {}

Reward.Modes = {
	Casual1 = { Win = { 50, 100 }, Loss = { 15, 40 } },
	Casual2 = { Win = { 50, 100 }, Loss = { 15, 40 } },
	Ranked1 = { Win = { 80, 150 }, Loss = { 20, 50 } },
	Ranked2 = { Win = { 80, 150 }, Loss = { 20, 50 } },
}
Reward.Cpu = { Easy = { 20, 60 }, Normal = { 35, 90 }, Hard = { 60, 120 }, Loss = { 5, 30 } }
Reward.Arcade = { Stage = { 30, 60 }, Loss = { 0, 30 }, Clear = { 300, 250 }, FirstClear = { 500, 0 } }
Reward.Tutorial = { 100, 150 }

Reward.FirstWin = 150 -- the first win of the day (UTC)
Reward.StreakStep = 0.1 -- each win in a row after the first: +10% of the win's coins
Reward.StreakMax = 0.5
Reward.Perfect = 20 -- each perfect round won
Reward.Comeback = 25 -- won the match after being this low, and behind, in its last round:
Reward.ComebackBelow = 0.2
Reward.Vip = 1.5

-- against farming
Reward.SameFree = 5 -- matches in a row against one opponent at the full rate
Reward.SameStep = 0.25 -- then this much less each time, down to SameMin
Reward.SameMin = 0.25
Reward.ShortSeconds = 30 -- a match shorter than this that ended because someone left pays nothing
Reward.DailyCap = 3000 -- coins from matches in a day; after that OverCap of the coins (XP never slows)
Reward.OverCap = 0.25

local function round(x)
	return math.floor(x + 0.5)
end

function Reward.SameRate(n)
	return math.max(Reward.SameMin, 1 - Reward.SameStep * math.max(0, (n or 1) - Reward.SameFree))
end

local function base(c)
	if c.Mode == "Cpu" then
		return c.Won and (Reward.Cpu[c.Cpu or ""] or Reward.Cpu.Normal) or Reward.Cpu.Loss
	elseif c.Mode == "Arcade" then
		return c.Won and Reward.Arcade.Stage or Reward.Arcade.Loss
	end
	local m = Reward.Modes[c.Mode]
	return m and (c.Won and m.Win or m.Loss)
end

function Reward.Lines(c)
	local out = { Lines = {}, Coins = 0, Xp = 0, Rate = 0 }
	local function add(id, text, coins, xp)
		table.insert(out.Lines, { Id = id, Text = text, Coins = coins, Xp = xp or 0 })
		out.Coins += coins
		out.Xp += xp or 0
	end
	local b = base(c)
	if not b then
		return out
	end
	if c.Forfeit and (c.Seconds or 0) < Reward.ShortSeconds then
		add("Short", "ENDED TOO SOON: NO REWARD", 0, 0)
		return out
	end
	out.Rate = Reward.SameRate(c.Same)
	add(c.Won and "Win" or "Loss", c.Won and (c.Mode == "Arcade" and "STAGE CLEARED" or "MATCH WON") or "MATCH PLAYED", b[1], b[2])
	if c.Won then
		local pct = math.min(Reward.StreakMax, Reward.StreakStep * math.max(0, (c.Streak or 1) - 1))
		if pct > 0 then
			add("Streak", "WIN STREAK x" .. c.Streak, round(b[1] * pct))
		end
		if (c.Perfects or 0) > 0 then
			add("Perfect", c.Perfects > 1 and ("PERFECT ROUNDS x" .. c.Perfects) or "PERFECT ROUND", Reward.Perfect * c.Perfects)
		end
		if c.Comeback then
			add("Comeback", "COMEBACK", Reward.Comeback)
		end
	end
	if c.Clear then
		add("Clear", "ARCADE CLEAR", Reward.Arcade.Clear[1], Reward.Arcade.Clear[2])
		if c.FirstClear then
			add("FirstClear", "FIRST CLEAR WITH THIS FIGHTER", Reward.Arcade.FirstClear[1], Reward.Arcade.FirstClear[2])
		end
	end
	if c.Vip and out.Coins > 0 then
		add("Vip", "VIP +" .. round((Reward.Vip - 1) * 100) .. "%", round(out.Coins * (Reward.Vip - 1)))
	end
	if out.Rate < 1 then
		add("Same", "SAME OPPONENT AGAIN: LESS", round(out.Coins * out.Rate) - out.Coins, round(out.Xp * out.Rate) - out.Xp)
	end
	if c.Won and c.FirstWin then
		add("FirstWin", "FIRST WIN TODAY", Reward.FirstWin)
	end
	local room = math.max(0, Reward.DailyCap - (c.Today or 0))
	if out.Coins > room then
		add("Cap", "DAILY COIN LIMIT: LESS UNTIL TOMORROW", room + math.floor((out.Coins - room) * Reward.OverCap) - out.Coins)
	end
	return out
end

return Reward
