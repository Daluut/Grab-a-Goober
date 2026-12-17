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
	Everything the clients show comes from workspace attributes:
	  DuelPhase ("none" | "training" | "intro" | "fight" | "ko" | "over"), DuelPhaseAt (server time),
	  DuelMatchId (new pairing), DuelRound, DuelWins1, DuelWins2, DuelRoundsToWin, DuelRoundEnd,
	  DuelRoundWinner (slot, 0 = draw), DuelResult ("KO" | "PERFECT" | "TIME" | "DRAW"), DuelWinner (match),
	  DuelMaxCombo1/2, DuelDamage1/2, DuelRematch1/2
	Combat asks Match.CanAct() before it takes any request.

	Match.Init(hooks)   hooks: Body(slot) -> model, Training() -> bool, Reset(model, slot), IsCpu(slot) -> bool
	Match.Step()   Match.OnKo(loser, winner) -> true if the match handled it   Match.CanAct() -> bool
	Match.Rematch(slot)   Match.Phase() -> name
]]
local RS = game:GetService("ReplicatedStorage")
local DuelConfig = require(RS:WaitForChild("Duels"):WaitForChild("DuelConfig"))

local Match = {}
local R = DuelConfig.Rounds
local hooks
local st = { Phase = "none", At = 0, Pair = nil, Id = 0 }

local function now()
	return DuelConfig.Now()
end

local function set(k, v)
	workspace:SetAttribute(k, v)
end

local function phase(name)
	st.Phase, st.At = name, now()
	set("DuelPhase", name)
	set("DuelPhaseAt", st.At)
end

function Match.Phase()
	return st.Phase
end

function Match.CanAct()
	return st.Phase == "fight" or st.Phase == "training" or st.Phase == "none"
end

local function bodies()
	return hooks.Body(1), hooks.Body(2)
end

local function startRound()
	set("DuelRound", st.Round)
	set("DuelRoundEnd", 0)
	set("DuelRoundWinner", -1)
	set("DuelResult", "")
	local a, b = bodies()
	for slot, m in ipairs({ a, b }) do
		if m then
			hooks.Reset(m, slot, st.Round > 1)
		end
	end
	phase("intro")
	st.IntroLen = st.Round == 1 and (R.VersusTime + R.IntroTime) or R.IntroTime
end

local function newMatch(pair)
	st.Pair = pair
	st.Id += 1
	st.Round, st.Wins = 1, { 0, 0 }
	st.MaxCombo, st.Damage = { 0, 0 }, { 0, 0 }
	st.Votes = { false, false }
	set("DuelMatchId", st.Id)
	set("DuelRoundsToWin", R.ToWin)
	set("DuelWins1", 0)
	set("DuelWins2", 0)
	set("DuelWinner", 0)
	set("DuelRematch1", false)
	set("DuelRematch2", false)
	for i = 1, 2 do
		set("DuelMaxCombo" .. i, 0)
		set("DuelDamage" .. i, 0)
	end
	startRound()
end

local function endRound(winnerSlot, result)
	set("DuelRoundEnd", 0)
	set("DuelRoundWinner", winnerSlot)
	set("DuelResult", result)
	if winnerSlot > 0 then
		st.Wins[winnerSlot] += 1
		set("DuelWins" .. winnerSlot, st.Wins[winnerSlot])
	end
	phase("ko")
end

-- a K.O. during a match round
function Match.OnKo(loser, winner)
	if st.Phase ~= "fight" then
		return st.Phase ~= "none" and st.Phase ~= "training"
	end
	local a, b = bodies()
	local ws = winner == a and 1 or (winner == b and 2 or 0)
	local hp = winner and (winner:GetAttribute("Health") or 0) or 0
	endRound(ws, hp >= (winner and winner:GetAttribute("MaxHealth") or DuelConfig.Combat.MaxHealth) and "PERFECT" or "KO")
	return true
end

function Match.Rematch(slot)
	if st.Phase ~= "over" or (slot ~= 1 and slot ~= 2) then
		return false
	end
	st.Votes[slot] = true
	set("DuelRematch" .. slot, true)
	local other = 3 - slot
	if st.Votes[other] or hooks.IsCpu(other) then
		newMatch(st.Pair)
	end
	return true
end

local function track(a, b)
	for slot, m in ipairs({ a, b }) do
		local c = m:GetAttribute("Combo") or 0
		if c > st.MaxCombo[slot] then
			st.MaxCombo[slot] = c
			set("DuelMaxCombo" .. slot, c)
		end
	end
end

function Match.Step()
	local a, b = bodies()
	if hooks.Training() then
		if st.Phase ~= "training" then
			st.Pair = nil
			set("DuelRoundEnd", 0)
			phase("training")
		end
		return
	end
	if not (a and b) then
		if st.Phase ~= "none" then
			st.Pair = nil
			set("DuelRoundEnd", 0)
			phase("none")
		end
		return
	end
	-- a new pairing starts a new match
	if not st.Pair or st.Pair[1] ~= a or st.Pair[2] ~= b then
		newMatch({ a, b })
		return
	end
	local t = now() - st.At
	if st.Phase == "intro" then
		if t >= st.IntroLen then
			phase("fight")
			st.RoundEnd = now() + R.RoundTime
			st.StartHp = { a:GetAttribute("Health") or 0, b:GetAttribute("Health") or 0 }
			set("DuelRoundEnd", st.RoundEnd)
		end
	elseif st.Phase == "fight" then
		track(a, b)
		if now() >= st.RoundEnd then
			-- TIME: more health left wins (as a share of the maximum)
			local ka = (a:GetAttribute("Health") or 0) / (a:GetAttribute("MaxHealth") or 1)
			local kb = (b:GetAttribute("Health") or 0) / (b:GetAttribute("MaxHealth") or 1)
			local w = ka > kb + 1e-6 and 1 or (kb > ka + 1e-6 and 2 or 0)
			endRound(w, w == 0 and "DRAW" or "TIME")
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
			local maxA, maxB = a:GetAttribute("MaxHealth") or 100, b:GetAttribute("MaxHealth") or 100
			st.Damage[1] += math.max(0, (st.StartHp and st.StartHp[2] or maxB) - (b:GetAttribute("Health") or 0))
			st.Damage[2] += math.max(0, (st.StartHp and st.StartHp[1] or maxA) - (a:GetAttribute("Health") or 0))
			set("DuelDamage1", st.Damage[1])
			set("DuelDamage2", st.Damage[2])
			local champ = st.Wins[1] >= R.ToWin and 1 or (st.Wins[2] >= R.ToWin and 2 or 0)
			if champ > 0 then
				set("DuelWinner", champ)
				phase("over")
				if hooks.MatchOver then
					hooks.MatchOver(champ)
				end
			else
				st.Round += 1
				startRound()
			end
		end
	end
end

function Match.Init(h)
	hooks = h
	phase("none")
end

return Match
