--[[
	INPUT  (StarterPlayerScripts.Duels.Input)
	Turns devices into one intent the game reads each frame, so touch / gamepad controls can be added later
	by pushing into the same intent (Input.Press / Input.Release) without touching movement code.

	Input.Move()               -> -1, 0 or 1 (left / none / right; both held = none)
	Input.JumpHeld()           -> bool
	Input.TakeJump(window)     -> true once if Jump was pressed within `window` seconds (input buffer)
	Input.Press(action) / Input.Release(action)   actions: "Left", "Right", "Jump"
]]
local UIS = game:GetService("UserInputService")

local Input = {}
local held = { Left = false, Right = false, Jump = false }
local jumpPressedAt = -math.huge

local KEYS = {
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.D] = "Right",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Space] = "Jump",
}

function Input.Press(action)
	if action == "Jump" and not held.Jump then
		jumpPressedAt = os.clock()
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

function Input.TakeJump(window)
	if os.clock() - jumpPressedAt <= window then
		jumpPressedAt = -math.huge
		return true
	end
	return false
end

function Input.Init()
	UIS.InputBegan:Connect(function(io, processed)
		local action = KEYS[io.KeyCode]
		if action and not processed then
			Input.Press(action)
		end
	end)
	UIS.InputEnded:Connect(function(io)
		local action = KEYS[io.KeyCode]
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
