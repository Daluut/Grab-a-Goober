--[[
	TUTORIAL CONFIG  (ReplicatedStorage.Duels.TutorialConfig)   the 90-second tutorial, as data
	Five short steps and a practice fight. The server (Duels.Lessons) watches what really happens and ticks the
	goals; the client (Duels.Tutorial) shows them. A goal = { Id, action whose key is shown, its words }.
	Text: eight words at most. Dummy: what the training dummy does in the step ("stand", "swing", "fight").
]]
return {
	Steps = {
		{ Id = "Move", Title = "MOVE", Text = "WALK BOTH WAYS, THEN JUMP", Dummy = "stand", Goals = { { "Left", "Left", "WALK LEFT" }, { "Right", "Right", "WALK RIGHT" }, { "Jump", "Jump", "JUMP" } } },
		{ Id = "Attack", Title = "ATTACK", Text = "GET CLOSE AND HIT THEM", Dummy = "stand", Goals = { { "Light", "Light", "LIGHT" }, { "Heavy", "Heavy", "HEAVY" } } },
		{ Id = "Defend", Title = "DEFEND", Text = "BLOCK A HIT, THEN GRAB THEM", Dummy = "swing", Goals = { { "Block", "Block", "HOLD TO BLOCK" }, { "Grab", "Grab", "GRAB" } } },
		{ Id = "Abilities", Title = "ABILITIES", Text = "TRY YOUR TWO ABILITIES", Dummy = "stand", Goals = { { "Ability1", "Ability1", "ABILITY 1" }, { "Ability2", "Ability2", "ABILITY 2" } } },
		{ Id = "Ultimate", Title = "ULTIMATE", Text = "YOUR ULTIMATE IS READY!", Dummy = "stand", Goals = { { "Ultimate", "Ultimate", "GET CLOSE AND PRESS" } } },
		{ Id = "Fight", Title = "PRACTICE FIGHT", Text = "NOW FIGHT! YOU CANNOT FAIL", Dummy = "fight", Fight = 30, Goals = {} },
	},
	Pause = 1.1, -- seconds between a finished step and the next
	Walk = 3, -- studs each way
	JumpHeight = 1.5,
	BlockTime = 0.6, -- seconds the guard is held (or one blocked hit)
	Tries = 3, -- an attack that keeps missing counts after this many tries: nobody gets stuck
	Refill = 0.7, -- seconds after a missed ultimate until the meter is full again
}
