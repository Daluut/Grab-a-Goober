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
	  IsCpu(slot) -> bool, MatchOver(champ, seconds)
	match:Step()   match:OnKo(loser, winner) -> true if the match handled it   match:CanAct() -> bool
	match:Rematch(slot)   match:Phase() -> name   match:RingOut(model, slot) -> true if the match took the life
	more hooks: Rules() -> "Duel" | "Knockout", Respawn(model, slot)
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Match = {}
Match.__index = Match
local R = DuelConfig.Rounds
local K = DuelConfig.Knockout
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
	return st.Phase == "fight" or st.Phase == "training" or st.Phase == "none"
end

local function bodies(self)
	return self.hooks.Body(1), self.hooks.Body(2)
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
	local a, b = bodies(self)
	for slot, m in ipairs({ a, b }) do
		if m then
			hooks.Reset(m, slot, st.Round > 1)
		end
	end
	phase(self, "intro")
	st.IntroLen = st.Round == 1 and (R.VersusTime + R.IntroTime) or R.IntroTime
end

local function newMatch(self, pair)
	local st = self.st
	st.Pair = pair
	st.Id += 1
	st.Round, st.Wins = 1, { 0, 0 }
	st.MaxCombo, st.Damage = { 0, 0 }, { 0, 0 }
	st.Votes = { false, false }
	st.StartedAt = now()
	set(self, "DuelMatchId", st.Id)
	local ko = knockout(self)
	st.Knockout = ko
	set(self, "DuelRules", ko and "Knockout" or "Duel")
	set(self, "DuelRoundsToWin", ko and 1 or R.ToWin)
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
end

local function endRound(self, winnerSlot, result)
	local st = self.st
	set(self, "DuelRoundEnd", 0)
	set(self, "DuelRoundWinner", winnerSlot)
	set(self, "DuelResult", result)
	if winnerSlot > 0 then
		st.Wins[winnerSlot] += 1
		set(self, "DuelWins" .. winnerSlot, st.Wins[winnerSlot])
	end
	phase(self, "ko")
end

-- a K.O. during a match round
function Match:OnKo(loser, winner)
	local st = self.st
	if st.Phase ~= "fight" then
		return st.Phase ~= "none" and st.Phase ~= "training"
	end
	local a, b = bodies(self)
	local ws = winner == a and 1 or (winner == b and 2 or 0)
	local hp = winner and (winner:GetAttribute("Health") or 0) or 0
	endRound(self, ws, hp >= (winner and winner:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth) and "PERFECT" or "KO")
	return true
end

function Match:Rematch(slot)
	local st, hooks = self.st, self.hooks
	if st.Phase ~= "over" or (slot ~= 1 and slot ~= 2) then
		return false
	end
	st.Votes[slot] = true
	set(self, "DuelRematch" .. slot, true)
	local other = 3 - slot
	if st.Votes[other] or hooks.IsCpu(other) then
		newMatch(self, st.Pair)
	end
	return true
end

local function track(self, a, b)
	local st = self.st
	for slot, m in ipairs({ a, b }) do
		local c = m:GetAttribute("Combo") or 0
		if c > st.MaxCombo[slot] then
			st.MaxCombo[slot] = c
			set(self, "DuelMaxCombo" .. slot, c)
		end
	end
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
	if not (a and b) then
		if st.Phase ~= "none" then
			st.Pair = nil
			set(self, "DuelRoundEnd", 0)
			phase(self, "none")
		end
		return
	end
	-- a new pairing starts a new match
	if not st.Pair or st.Pair[1] ~= a or st.Pair[2] ~= b then
		newMatch(self, { a, b })
		return
	end
	local t = now() - st.At
	if st.Phase == "intro" then
		if t >= st.IntroLen then
			phase(self, "fight")
			st.RoundEnd = now() + (st.Knockout and K.Time or R.RoundTime)
			st.StartHp = { a:GetAttribute("Health") or 0, b:GetAttribute("Health") or 0 }
			set(self, "DuelRoundEnd", st.RoundEnd)
		end
	elseif st.Phase == "fight" then
		track(self, a, b)
		if st.Knockout then
			if now() >= st.RoundEnd then
				self:KnockoutTime(a, b)
			end
		elseif now() >= st.RoundEnd then
			-- TIME: more health left wins (as a share of the maximum)
			local ka = (a:GetAttribute("Health") or 0) / (a:GetAttribute("MaxHealth") or 1)
			local kb = (b:GetAttribute("Health") or 0) / (b:GetAttribute("MaxHealth") or 1)
			local w = ka > kb + 1e-6 and 1 or (kb > ka + 1e-6 and 2 or 0)
			endRound(self, w, w == 0 and "DRAW" or "TIME")
			-- the loser on time drops; the winner celebrates
			if w > 0 then
				local loser, winner = w == 1 and b or a, w == 1 and a or b
				loser:SetAttribute("Action", "ko")
				loser:SetAttribute("ActionAt", now())
				winner:SetAttribute("Action", "victory")
				winner:SetAttribute("ActionAt", now())
			end
		end
	elseif st.Phase == "ko" then
		if t >= R.KoTime then
			-- damage dealt this round counts toward the results
			if st.Knockout then -- (damage dealt: every life's percent, counted as each life ends, plus what is left)
				st.Damage[1] += taken(self, b)
				st.Damage[2] += taken(self, a)
			else
				local maxA, maxB = a:GetAttribute("MaxHealth") or 100, b:GetAttribute("MaxHealth") or 100
				st.Damage[1] += math.max(0, (st.StartHp and st.StartHp[2] or maxB) - (b:GetAttribute("Health") or 0))
				st.Damage[2] += math.max(0, (st.StartHp and st.StartHp[1] or maxA) - (a:GetAttribute("Health") or 0))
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
