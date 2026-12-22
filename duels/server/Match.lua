--[[
	MATCH  (ServerScriptService.Duels.Match)   the MatchController: rounds, clock, results, rematch
	Runs whenever two fighters stand in the arena and it is not TRAINING (online duels and VS CPU).
	  intro  both are put on their marks, healed (the meter carries between rounds); the clients play the
	         versus screen (first round) and "ROUND n" / "FIGHT!"; nobody may act yet
	  fight  the clock runs (RoundTime). A K.O. or the clock running out ends the round: on time the fighter
	         with more health left wins it (equal = a draw: the round is played again)
	  ko     the loser is down, the winner celebrates; then the next round, or
	  over   someone has RoundsToWin: the results (winner, max combo, damage dealt) until a REMATCH (VS CPU:
	         yours is enough; online: both players) or someone leaves
	Every match instance (MatchManager) has its own Match. Everything its clients show comes from attributes
	on that instance's folder, workspace.DuelMatches.<id>:
	  DuelPhase ("none" | "training" | "intro" | "fight" | "ko" | "over"), DuelPhaseAt (server time),
	  DuelMatchId (new pairing), DuelRound, DuelWins1, DuelWins2, DuelRoundsToWin, DuelRoundEnd,
	  DuelRoundWinner (slot, 0 = draw), DuelResult ("KO" | "PERFECT" | "TIME" | "DRAW"), DuelWinner (match),
	  DuelMaxCombo1/2, DuelDamage1/2, DuelRematch1/2
	Combat asks Match.CanAct() before it takes any request.
	KNOCKOUT (hooks.Rules() == "Knockout"): one long round (DuelConfig.Knockout.Time) with Lives each. A body
	past a blast line loses a life (RingOut) and comes back on a lantern (hooks.Respawn); the last life lost
	ends the match. At time: more lives wins, then lower damage; level: SUDDEN DEATH (one life each from
	SuddenDeath.Percent damage), and still level after its time: the lower damage, level again: another.
	Attributes: DuelRules, DuelLives1/2, DuelSudden, DuelRingOutAt, DuelRingOutSlot; each body's Percent.

	Match.new(folder, hooks) -> match   hooks: Body(slot) -> model, Training() -> bool, Reset(model, slot),
	  IsCpu(slot) -> bool, MatchOver(champ, seconds, forfeit), Started() a new match begins
	match:Feats(team) -> perfect rounds, came back from nearly out
	match:Step()   match:OnKo(loser, winner) -> true if the match handled it   match:CanAct() -> bool
	match:Pause(untilTime | nil)   match:Forfeit(winningTeam)   match:Replace(slot, model)   match:Rematch(slot)   match:Phase() -> name   match:RingOut(model, slot) -> true if the match took the life
	more hooks: Rules() -> "Duel" | "Knockout", Respawn(model, slot), Count() -> slots (2, or 4 for 2V2)
	2V2 (Count() == 4): slots 1 and 3 are team 1, 2 and 4 team 2 (DuelConfig.TeamOf). Wins, damage, max combo
	and rematch votes are per team (attributes ...1 / ...2 are the teams). A K.O.'d fighter stays down while a
	teammate stands; the round ends when a whole team is down. At time: the team with more health left (as a
	share of its maximum) wins. Rematch: every player votes.
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Match = {}
Match.__index = Match
local R = DuelConfig.Rounds
local K = DuelConfig.Knockout
local Reward = require(RS.Duels:WaitForChild("RewardConfig"))
local KnockoutLeader = require(RS.Duels:WaitForChild("Knockout")).Leader

local function now()
	return DuelConfig.Now()
end

local function set(self, k, v)
	self.Folder:SetAttribute(k, v)
end

local function phase(self, name)
	local st = self.st
	st.Phase, st.At = name, now()
	set(self, "DuelPhase", name)
	set(self, "DuelPhaseAt", st.At)
end

function Match:Phase()
	return self.st.Phase
end

function Match:CanAct()
	local st = self.st
	return not st.PausedAt and (st.Phase == "fight" or st.Phase == "training" or st.Phase == "none")
end

local function bodies(self)
	return self.hooks.Body(1), self.hooks.Body(2)
end

local function count(self)
	return self.hooks.Count and self.hooks.Count() or 2
end

local function teamOf(slot)
	return DuelConfig.TeamOf(slot)
end

-- every slot's body, 1 .. count (holes are nil)
local function all(self)
	local out = {}
	for i = 1, count(self) do
		out[i] = self.hooks.Body(i)
	end
	return out
end

local function slotOfBody(self, m)
	for i = 1, count(self) do
		if m ~= nil and self.hooks.Body(i) == m then
			return i
		end
	end
	return 0
end

local function act(m, name)
	if m then
		m:SetAttribute("Action", name)
		m:SetAttribute("ActionAt", now())
	end
end

local function knockout(self)
	return self.hooks.Rules ~= nil and self.hooks.Rules() == "Knockout"
end

-- the damage a body took this life (sudden death starts everyone at SuddenDeath.Percent: not dealt by anyone)
local function taken(self, m)
	return math.max(0, (m:GetAttribute("Percent") or 0) - (self.st.Sudden and K.SuddenDeath.Percent or 0))
end

local function setLives(self, slot, n)
	self.st.Lives[slot] = n
	set(self, "DuelLives" .. slot, n)
end

local function startRound(self)
	local st, hooks = self.st, self.hooks
	set(self, "DuelRound", st.Round)
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelRoundWinner", -1)
	set(self, "DuelResult", "")
	st.Low = { false, false } -- (was a side nearly out, and behind, this round? a comeback if they win the match)
	for slot, m in pairs(all(self)) do
		hooks.Reset(m, slot, st.Round > 1)
	end
	phase(self, "intro")
	-- round 1: the versus screen, each fighter's entrance (DuelConfig.Entrances), then ROUND 1 ... FIGHT!
	st.IntroLen = st.Round == 1 and (R.VersusTime + (R.EntranceTime or 0) + R.IntroTime) or R.IntroTime
end

local function newMatch(self, pair)
	local st = self.st
	st.Pair = pair
	st.Id += 1
	st.Round, st.Wins = 1, { 0, 0 }
	st.MaxCombo, st.Damage = { 0, 0 }, { 0, 0 }
	st.Votes = {}
	st.StartedAt = now()
	set(self, "DuelMatchId", st.Id)
	st.PausedAt = nil
	set(self, "DuelPausedUntil", 0)
	set(self, "DuelForfeit", false)
	local ko = knockout(self)
	st.Knockout = ko
	set(self, "DuelRules", ko and "Knockout" or "Duel")
	set(self, "DuelRoundsToWin", ko and 1 or R.ToWin)
	st.Perfects, st.Low = { 0, 0 }, { false, false }
	st.Lives, st.Sudden = {}, false
	set(self, "DuelSudden", false)
	set(self, "DuelRingOutSlot", 0)
	for i = 1, 2 do
		setLives(self, i, ko and K.Lives or 0)
	end
	set(self, "DuelWins1", 0)
	set(self, "DuelWins2", 0)
	set(self, "DuelWinner", 0)
	set(self, "DuelRematch1", false)
	set(self, "DuelRematch2", false)
	for i = 1, 2 do
		set(self, "DuelMaxCombo" .. i, 0)
		set(self, "DuelDamage" .. i, 0)
	end
	startRound(self)
	if self.hooks.Started then
		self.hooks.Started()
	end
end

local function endRound(self, winnerSlot, result)
	local st = self.st
	st.Ended, st.RoundWinner, st.Result = now(), winnerSlot, result
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelRoundWinner", winnerSlot)
	set(self, "DuelResult", result)
	if winnerSlot > 0 then
		st.Wins[winnerSlot] += 1
		st.Perfects[winnerSlot] += result == "PERFECT" and 1 or 0
		set(self, "DuelWins" .. winnerSlot, st.Wins[winnerSlot])
	end
	phase(self, "ko")
end

-- a K.O. in the very same instant as the one that just ended the round: the winning side is down too, so nobody won
-- it. A draw, played again
function Match:BothDown(loser)
	local st = self.st
	local w = teamOf(slotOfBody(self, loser))
	if w ~= st.RoundWinner then
		return
	end
	for i, m in pairs(all(self)) do
		if teamOf(i) == w and m ~= loser and (m:GetAttribute("Health") or 0) > 0 then
			return -- (2V2: a teammate still stands)
		end
	end
	st.Wins[w] -= 1
	st.Perfects[w] -= st.Result == "PERFECT" and 1 or 0
	st.RoundWinner, st.Result = 0, "DRAW"
	set(self, "DuelWins" .. w, st.Wins[w])
	set(self, "DuelRoundWinner", 0)
	set(self, "DuelResult", "DRAW")
end

-- a K.O. during a match round
function Match:OnKo(loser, winner)
	local st = self.st
	if st.Phase == "ko" and not st.Knockout and now() - st.Ended < 0.008 then
		self:BothDown(loser)
	end
	if st.Phase ~= "fight" then
		return st.Phase ~= "none" and st.Phase ~= "training"
	end
	if count(self) > 2 then
		-- 2V2: the round goes on while a teammate of the fallen stands
		local lt = teamOf(slotOfBody(self, loser))
		for i, m in pairs(all(self)) do
			if teamOf(i) == lt and m ~= loser and (m:GetAttribute("Health") or 0) > 0 then
				return true
			end
		end
		local wt = 3 - lt
		local perfect = true
		for i, m in pairs(all(self)) do
			if teamOf(i) == wt then
				perfect = perfect and (m:GetAttribute("Health") or 0) >= (m:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth)
				if (m:GetAttribute("Health") or 0) > 0 then
					task.delay(DuelConfig.Combat.VictoryDelay or 0.4, act, m, "victory")
				end
			end
		end
		endRound(self, wt, perfect and "PERFECT" or "KO")
		return true
	end
	local a, b = bodies(self)
	local ws = winner == a and 1 or (winner == b and 2 or 0)
	local hp = winner and (winner:GetAttribute("Health") or 0) or 0
	endRound(self, ws, hp >= (winner and winner:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth) and "PERFECT" or "KO")
	return true
end

-- another body took over a slot (2V2: a CPU for a player who left): the same match goes on
function Match:Replace(slot, model)
	if self.st.Pair then
		self.st.Pair[slot] = model
	end
end

-- an ultimate scene: the round clock stands still for this long (less, when its cut-in is skipped)
function Match:HoldClock(seconds)
	local st = self.st
	if st.Phase == "fight" and st.RoundEnd then
		st.RoundEnd += seconds
		st.HeldUntil = math.max(now(), seconds > 0 and now() + seconds or (st.HeldUntil or 0) + seconds)
		set(self, "DuelHoldUntil", st.HeldUntil)
		set(self, "DuelRoundEnd", st.RoundEnd)
	end
end

-- the scene playing now, if it can be skipped: its name, seconds since it began, and the time it ends at
function Match:Scene()
	local st = self.st
	local t = now() - (st.At or 0)
	if st.PausedAt then
		return nil
	end
	if st.Phase == "intro" and st.Round == 1 and t < R.VersusTime then
		return "versus" .. st.At, t, R.VersusTime
	elseif st.Phase == "intro" and st.Round == 1 and t < R.VersusTime + R.EntranceTime then
		return "entrance" .. st.At, t - R.VersusTime, R.VersusTime + R.EntranceTime
	elseif st.Phase == "ko" and t < R.KoTime then
		return "ko" .. st.At, t, R.KoTime
	end
	return nil
end

function Match:SkipScene()
	local scene, _, ends = self:Scene()
	if scene then
		self.st.At -= ends - (now() - self.st.At)
		set(self, "DuelPhaseAt", self.st.At)
	end
end

-- hold everything while a dropped player has a chance to come back (ranked); untilT is shown as a countdown
function Match:Pause(untilT)
	local st = self.st
	if untilT and not st.PausedAt then
		st.PausedAt = now()
	elseif not untilT and st.PausedAt then
		local gone = now() - st.PausedAt
		st.PausedAt = nil
		st.At += gone
		set(self, "DuelPhaseAt", st.At)
		if st.RoundEnd and st.Phase == "fight" then
			st.RoundEnd += gone
			set(self, "DuelRoundEnd", st.RoundEnd)
		end
	end
	set(self, "DuelPausedUntil", untilT or 0)
end

-- one side left for good: the other wins the match here and now
function Match:Forfeit(winner)
	local st = self.st
	if st.Phase ~= "intro" and st.Phase ~= "fight" and st.Phase ~= "ko" then
		return false
	end
	self:Pause(nil)
	set(self, "DuelForfeit", true)
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelWinner", winner)
	for slot, m in pairs(all(self)) do
		if (m:GetAttribute("Health") or 0) > 0 then
			act(m, teamOf(slot) == winner and "victory" or "ko")
		end
	end
	phase(self, "over")
	if self.hooks.MatchOver then
		self.hooks.MatchOver(winner, now() - (st.StartedAt or now()), true)
	end
	return true
end

-- what a side did, for its rewards
function Match:Feats(team)
	return self.st.Perfects[team], self.st.Low[team]
end

function Match:Rematch(slot)
	local st, hooks = self.st, self.hooks
	if st.Phase ~= "over" or type(slot) ~= "number" or slot < 1 or slot > count(self) then
		return false
	end
	st.Votes[slot] = true
	set(self, "DuelRematch" .. teamOf(slot), true)
	for i = 1, count(self) do -- every player must want it (CPU fighters always do)
		if not st.Votes[i] and not hooks.IsCpu(i) and hooks.Body(i) then
			return true
		end
	end
	newMatch(self, st.Pair)
	return true
end

local function track(self)
	local st = self.st
	for slot, m in pairs(all(self)) do
		local t = teamOf(slot)
		local c = m:GetAttribute("Combo") or 0
		if c > st.MaxCombo[t] then
			st.MaxCombo[t] = c
			set(self, "DuelMaxCombo" .. t, c)
		end
	end
end

-- a team's health left as a share of its maximum
local function teamShare(self, team)
	local hp, max = 0, 0
	for slot, m in pairs(all(self)) do
		if teamOf(slot) == team then
			hp += math.max(0, m:GetAttribute("Health") or 0)
			max += m:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth
		end
	end
	return max > 0 and hp / max or 0
end

function Match:Step()
	local st, hooks = self.st, self.hooks
	local a, b = bodies(self)
	if hooks.Training() then
		if st.Phase ~= "training" then
			st.Pair = nil
			set(self, "DuelRoundEnd", 0)
			phase(self, "training")
		end
		return
	end
	local list = all(self)
	local full = true
	for i = 1, count(self) do
		full = full and list[i] ~= nil
	end
	if st.PausedAt then
		return
	end
	if not full then
		if st.Phase == "over" then
			return -- the results stay up for whoever is still reading them
		end
		if st.Phase ~= "none" then
			st.Pair = nil
			set(self, "DuelRoundEnd", 0)
			phase(self, "none")
		end
		return
	end
	-- a new pairing starts a new match
	local same = st.Pair ~= nil
	for i = 1, count(self) do
		same = same and st.Pair[i] == list[i]
	end
	if not same then
		newMatch(self, list)
		return
	end
	local t = now() - st.At
	if st.Phase == "intro" then
		if t >= st.IntroLen then
			phase(self, "fight")
			st.RoundEnd = now() + (st.Knockout and K.Time or R.RoundTime)
			st.StartHp = {}
			for i, m in pairs(list) do
				st.StartHp[i] = m:GetAttribute("Health") or 0
			end
			set(self, "DuelRoundEnd", st.RoundEnd)
		end
	elseif st.Phase == "fight" then
		track(self)
		if not st.Knockout then
			local s1, s2 = teamShare(self, 1), teamShare(self, 2)
			st.Low[1] = st.Low[1] or (s1 < Reward.ComebackBelow and s2 > s1)
			st.Low[2] = st.Low[2] or (s2 < Reward.ComebackBelow and s1 > s2)
		end
		if st.Knockout then
			if now() >= st.RoundEnd then
				self:KnockoutTime(a, b)
			end
		elseif now() >= st.RoundEnd then
			-- TIME: more health left wins (as a share of the maximum; 2V2: of the team's)
			local ka, kb = teamShare(self, 1), teamShare(self, 2)
			local w = ka > kb + 1e-6 and 1 or (kb > ka + 1e-6 and 2 or 0)
			endRound(self, w, w == 0 and "DRAW" or "TIME")
			-- the losers on time drop; the winners celebrate
			if w > 0 then
				for slot, m in pairs(list) do
					if (m:GetAttribute("Health") or 0) > 0 then
						act(m, teamOf(slot) == w and "victory" or "ko")
					end
				end
			end
		end
	elseif st.Phase == "ko" then
		if t >= R.KoTime then
			-- damage dealt this round counts toward the results
			if st.Knockout then -- (damage dealt: every life's percent, counted as each life ends, plus what is left)
				st.Damage[1] += taken(self, b)
				st.Damage[2] += taken(self, a)
			else -- each team is credited what the other team lost this round
				for slot, m in pairs(list) do
					local max = m:GetAttribute("MaxHealth") or 100
					local lost = math.max(0, (st.StartHp and st.StartHp[slot] or max) - math.max(0, m:GetAttribute("Health") or 0))
					local by = 3 - teamOf(slot)
					st.Damage[by] += lost
				end
			end
			set(self, "DuelDamage1", st.Damage[1])
			set(self, "DuelDamage2", st.Damage[2])
			local champ = st.Wins[1] >= (st.Knockout and 1 or R.ToWin) and 1 or (st.Wins[2] >= (st.Knockout and 1 or R.ToWin) and 2 or 0)
			if champ > 0 then
				set(self, "DuelWinner", champ)
				phase(self, "over")
				if hooks.MatchOver then
					hooks.MatchOver(champ, now() - (st.StartedAt or now()))
				end
			else
				st.Round += 1
				startRound(self)
			end
		end
	end
end

-- KNOCKOUT: a body crossed a blast line
function Match:RingOut(model, slot)
	local st = self.st
	if not st.Knockout or st.Phase ~= "fight" then
		return false -- not a match life (between rounds, training): the manager just puts it back
	end
	local other = 3 - slot
	st.Damage[other] += taken(self, model)
	setLives(self, slot, math.max(0, (st.Lives[slot] or 0) - 1))
	set(self, "DuelRingOutAt", now())
	set(self, "DuelRingOutSlot", slot)
	self.hooks.Respawn(model, slot) -- (the last life too: back on the stage for the results)
	if st.Lives[slot] <= 0 then
		endRound(self, other, "KO")
		local w = self.hooks.Body(other)
		if w then
			w:SetAttribute("Action", "victory")
			w:SetAttribute("ActionAt", now())
		end
		model:SetAttribute("Action", "ko")
		model:SetAttribute("ActionAt", now())
	end
	return true
end

-- KNOCKOUT at time: more lives, then lower damage; level: sudden death
function Match:KnockoutTime(a, b)
	local st = self.st
	local w = KnockoutLeader(st.Lives[1], st.Lives[2], a:GetAttribute("Percent") or 0, b:GetAttribute("Percent") or 0)
	if w > 0 then
		local loser, winner = w == 1 and b or a, w == 1 and a or b
		endRound(self, w, "TIME")
		loser:SetAttribute("Action", "ko")
		loser:SetAttribute("ActionAt", now())
		winner:SetAttribute("Action", "victory")
		winner:SetAttribute("ActionAt", now())
		return
	end
	-- SUDDEN DEATH: one life each, already badly hurt, a short clock
	st.Sudden = true
	set(self, "DuelSudden", true)
	for slot, m in ipairs({ a, b }) do
		st.Damage[3 - slot] += taken(self, m)
		setLives(self, slot, 1)
		self.hooks.Respawn(m, slot)
		m:SetAttribute("Percent", K.SuddenDeath.Percent)
	end
	st.RoundEnd = now() + K.SuddenDeath.Time
	set(self, "DuelRoundEnd", st.RoundEnd)
end

function Match.new(folder, hooks)
	local self = setmetatable({ Folder = folder, hooks = hooks, st = { Phase = "none", At = 0, Pair = nil, Id = 0 } }, Match)
	phase(self, "none")
	return self
end

return Match
