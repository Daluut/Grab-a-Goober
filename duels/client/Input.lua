--[[
	INPUT  (StarterPlayerScripts.Duels.Input)
	Turns devices into one intent the game reads each frame, so touch / gamepad controls can be added later
	by pushing into the same intent (Input.Press / Input.Release) without touching movement code.

	Input.Move()               -> -1, 0 or 1 (left / none / right; both held = none)
	Input.JumpHeld()           -> bool
	Input.TakeJump(window)     -> true once if Jump was pressed within `window` seconds (input buffer)
	Input.TakeAttack(window) / Input.TakeDodge(window)   same buffering for the attack and dodge buttons
	Input.BlockHeld()          -> bool
	Input.Press(action) / Input.Release(action)   actions: "Left", "Right", "Jump", "Attack", "Block", "Dodge"
	Keys: A/D or arrows move, Space jump, J / Z / left click attack, K / C block (hold), L / Shift dodge.
	Gamepad: d-pad move, A jump, X attack, L2 / R1 block, B dodge.
]]
local UIS = game:GetService("UserInputService")

local Input = {}
local held = { Left = false, Right = false, Jump = false, Attack = false, Block = false, Dodge = false }
local pressedAt = { Jump = -math.huge, Attack = -math.huge, Dodge = -math.huge }

local KEYS = {
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.D] = "Right",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Space] = "Jump",
	[Enum.KeyCode.J] = "Attack",
	[Enum.KeyCode.Z] = "Attack",
	[Enum.KeyCode.K] = "Block",
	[Enum.KeyCode.C] = "Block",
	[Enum.KeyCode.L] = "Dodge",
	[Enum.KeyCode.LeftShift] = "Dodge",
	[Enum.KeyCode.DPadLeft] = "Left",
	[Enum.KeyCode.DPadRight] = "Right",
	[Enum.KeyCode.ButtonA] = "Jump",
	[Enum.KeyCode.ButtonX] = "Attack",
	[Enum.KeyCode.ButtonL2] = "Block",
	[Enum.KeyCode.ButtonR1] = "Block",
	[Enum.KeyCode.ButtonB] = "Dodge",
}

function Input.Press(action)
	if pressedAt[action] and not held[action] then
		pressedAt[action] = os.clock()
	end
	held[action] = true
end

function Input.Release(action)
	held[action] = false
end

function Input.Move()
	return (held.Right and 1 or 0) - (held.Left and 1 or 0)
end

function Input.JumpHeld()
	return held.Jump
end

local function take(action, window)
	if os.clock() - pressedAt[action] <= window then
		pressedAt[action] = -math.huge
		return true
	end
	return false
end

function Input.TakeJump(window)
	return take("Jump", window)
end

function Input.TakeAttack(window)
	return take("Attack", window)
end

function Input.TakeDodge(window)
	return take("Dodge", window)
end

function Input.BlockHeld()
	return held.Block
end

function Input.Init()
	UIS.InputBegan:Connect(function(io, processed)
		local action = KEYS[io.KeyCode] or (io.UserInputType == Enum.UserInputType.MouseButton1 and "Attack")
		if action and not processed then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = KEYS[io.KeyCode] or (io.UserInputType == Enum.UserInputType.MouseButton1 and "Attack")
		if action then
			Input.Release(action) -- always release, even if the key went down while chat had focus
		end
	end)
	-- losing window focus must not leave a key stuck down
	UIS.WindowFocusReleased:Connect(function()
		for k in pairs(held) do
			held[k] = false
		end
	end)
end

return Input
