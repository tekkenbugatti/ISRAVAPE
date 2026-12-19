--!nonstrict
-- VapeClient.lua
--
-- A client-only Tool that gives you a vape in your Backpack.
--
-- Hold left mouse button while the Tool is equipped to:
--   * move the vape smoothly to your character's mouth,
--   * play a device click and inhale sound.
-- Release the button to:
--   * return the vape to your hand,
--   * exhale vapor from your character's mouth and play an exhale sound,
--   * get a boost for a few seconds: faster run, higher jumps, one double jump,
--     slow falling, a pulsing cyan highlight, a speed trail, a body aura,
--     a small field of view kick and a light cyan screen tint.
--   * start a short cooldown before you can pull again.
-- A longer pull makes the boost stronger and longer, and the exhale longer.
-- All boost effects then fade away slowly, and the smoke fades too.
-- Each release does a vape trick based on the pull length:
--   * short pull: smoke ring,
--   * medium pull: ghost inhale,
--   * long pull: French inhale.
-- Do smoke ring, then ghost inhale, then French inhale within 20 seconds
-- to complete the combo: more speed, a longer boost, and a vapor burst.
-- If you hold the button too long (15 seconds), you take small damage, cough,
-- and the vape releases automatically.
--
-- How to use in Roblox Studio:
--   1. Put this code in a LocalScript under StarterPlayer > StarterPlayerScripts.
--      (StarterCharacterScripts also works.)
--   2. Play the game, select "ISRAVAPE" in the hotbar, then hold left mouse button.
--
-- This runs on your client only. The server does not see the Tool or the speed
-- change. A game with its own speed controller or anti-cheat can override it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local BOOST_MIN_MULTIPLIER = 1.5 -- WalkSpeed factor after a short pull.
local BOOST_MAX_MULTIPLIER = 2.25 -- WalkSpeed factor after a full pull.
local BOOST_FULL_PULL_TIME = 6 -- A pull this long gives the max WalkSpeed factor.
local BOOST_LINGER_TIME = 6 -- Seconds the full speed boost lasts after a short pull.
local BOOST_LINGER_PER_SECOND = 0.75 -- Extra boost seconds for each second you hold.
local BOOST_LINGER_MAX_BONUS = 12 -- Max extra boost seconds from a long pull.
local BOOST_FADE_TIME = 2.5 -- Seconds for the speed, highlight, FOV and tint to fade away.
local BOOST_COOLDOWN = 4 -- Seconds after a boost ends before the next boost can start.
local JUMP_BOOST_MULTIPLIER = 1.4 -- Jump power or height factor while the boost runs.
local FOV_KICK = 12 -- Extra field of view at the start of the boost.
local FOV_RECOVER_TIME = 1.6 -- Seconds for the field of view to ease back.
local TINT_FADE_IN_TIME = 0.35 -- Seconds for the screen tint to fade in.
local TINT_BRIGHTNESS = 0.06
local TINT_SATURATION = 0.12
local SLOW_FALL_FACTOR = 0.65 -- Part of gravity removed while boosted. 0.65 falls at 35% speed.
local HIGHLIGHT_PULSE_SPEED = 6
local AURA_RATE = 16 -- Aura particles per second while the boost is strong.
local AURA_MAX_LIFETIME = 0.85 -- Longest life of one aura particle in seconds.
local AURA_ALPHA_START = 0.55 -- Aura particle transparency when it is born.
local AURA_ALPHA_MID = 0.7 -- Aura particle transparency at half of its life.
local PULL_ANIM_TIME = 0.18 -- Seconds for the vape to move from the hand to the mouth.
local PULL_RETURN_TIME = 0.15 -- Seconds for the vape to move back to the hand.
local EXHALE_TIME = 1.8 -- Seconds the exhale vapor starts coming out.
local EXHALE_BONUS_PER_SECOND = 0.12 -- Extra exhale seconds for each second you hold.
local EXHALE_MAX_BONUS = 1.5 -- Max extra exhale seconds from a long pull.
local EXHALE_FULL_PULL_TIME = 6 -- A pull this long (in seconds) gives the most smoke.
local SMOKE_FADE_TIME = 1.9 -- Seconds the last smoke lasts after the exhale ends.
local HOLD_DAMAGE_LIMIT = 15 -- Seconds of continuous holding before damage.
local HOLD_DAMAGE = 5 -- Health lost per damage tick.

-- Vape trick combo. A short pull does a smoke ring, a medium pull does a
-- ghost inhale, and a long pull does a French inhale.
local TRICK_RING_MAX_HOLD = 0.55 -- Pulls shorter than this make a smoke ring.
local TRICK_GHOST_MAX_HOLD = 2 -- Pulls shorter than this make a ghost inhale. Longer pulls make a French inhale.
local COMBO_WINDOW = 20 -- Seconds to start the next trick in the combo.
local COMBO_BOOST_MULTIPLIER = 1.2 -- Extra WalkSpeed factor when the combo is complete.
local COMBO_DURATION_BONUS = 3 -- Extra boost seconds when the combo is complete.
local COMBO_MESSAGE_TIME = 2 -- Seconds the trick message stays on the screen.
local RING_POINTS = 12 -- Smoke puffs around the smoke ring.
local RING_RADIUS = 0.34 -- Size of the smoke ring in studs.
local RING_TIME = 0.85 -- Seconds the smoke ring keeps blowing.
local GHOST_FORWARD_TIME = 0.4 -- Seconds the ghost inhale puff goes forward.
local GHOST_BACK_TIME = 0.55 -- Seconds the ghost inhale cloud comes back in.
local GHOST_DISTANCE = 2.6 -- Studs in front of the mouth where the cloud starts.
local FRENCH_TIME = 1.25 -- Seconds the French inhale stream blows.

local VAPE_SCALE = 1 -- Size of the vape model. 1 is the original size.
local VAPE_TILT = CFrame.Angles(math.rad(22), 0, 0)
local VAPE_TIP_HEIGHT = 0.714 * VAPE_SCALE -- Mouthpiece tip height above the Handle center.

-- Public Roblox audio. Change these IDs if you want different sounds.
local SOUNDS = {
	click = "rbxassetid://12221990", -- electronicpingshort.wav
	inhale = "rbxassetid://9125805579", -- Rising Whoosh Hissing Build Up (SFX)
	exhale = "rbxassetid://9126229255", -- Whoosh By Fast Airy Swooshing (SFX)
	cough = "rbxassetid://9114558177", -- Gasp Wheeze 5 (male coughing) (SFX)
	havaNagila = "rbxassetid://1845924914", -- Hava Nagila (APM Music)
}

local function makePart(tool, handle, name, size, offset, color, material, options)
	options = options or {}

	local part = Instance.new("Part")
	part.Name = name
	part.Size = size * VAPE_SCALE
	part.CFrame = CFrame.new(offset * VAPE_SCALE) * (options.rotation or CFrame.new())
	part.Color = color
	part.Material = material
	part.Transparency = options.transparency or 0
	part.Shape = options.shape or Enum.PartType.Block
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = tool

	if handle then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end

	return part
end

local function makeSurfaceGui(part, face, canvasSize)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvasSize
	gui.LightInfluence = 0
	gui.Parent = part
	return gui
end

local function addRect(parent, x, y, width, height, color, transparency, cornerRadius)
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	frame.Parent = parent

	if cornerRadius then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = cornerRadius
		corner.Parent = frame
	end

	return frame
end

local function addText(parent, text, x, y, width, height, color, font, xAlign, strokeColor)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, height)
	label.Text = text
	label.TextColor3 = color
	label.Font = font
	label.TextScaled = true
	label.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	label.Parent = parent

	if strokeColor then
		label.TextStrokeColor3 = strokeColor
		label.TextStrokeTransparency = 0.2
	end

	return label
end

local function addStar(parent, centerX, centerY, radius, thickness, color)
	local side = radius * math.sqrt(3)

	local function bar(midX, midY, angle)
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromOffset(centerX + midX, centerY + midY)
		frame.Size = UDim2.fromOffset(side + thickness, thickness)
		frame.Rotation = angle
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Parent = parent
		return frame
	end

	-- One triangle points up.
	bar(0, radius / 2, 0)
	bar(-side / 4, -radius / 4, 120)
	bar(side / 4, -radius / 4, 60)
	-- The other triangle points down.
	bar(0, -radius / 2, 0)
	bar(side / 4, radius / 4, 300)
	bar(-side / 4, radius / 4, 240)
end

local function addFlagBand(part, face, canvasSize, starRadius)
	local gui = makeSurfaceGui(part, face, canvasSize)
	addStar(gui, canvasSize.X / 2, canvasSize.Y / 2, starRadius, 10, Color3.fromRGB(22, 62, 175))
end

local function addScreen(part, face)
	local gui = makeSurfaceGui(part, face, Vector2.new(300, 460))

	local screen = addRect(gui, 21, 23, 258, 414, Color3.fromRGB(7, 22, 68), 0, UDim.new(0, 14))
	local glow = Instance.new("UIGradient")
	glow.Color = ColorSequence.new(Color3.fromRGB(30, 110, 215), Color3.fromRGB(5, 16, 52))
	glow.Rotation = 90
	glow.Parent = screen
	local border = Instance.new("UIStroke")
	border.Color = Color3.fromRGB(0, 178, 255)
	border.Thickness = 3
	border.Parent = screen

	local cyanText = Color3.fromRGB(190, 240, 255)
	local timeLabel = addText(screen, "", 12, 10, 120, 38, cyanText, Enum.Font.Code)
	local dateLabel = addText(screen, "", 12, 50, 104, 18, Color3.fromRGB(150, 220, 255), Enum.Font.Code)

	-- Keep the clock on the local system time. This stops when the tool is removed.
	task.spawn(function()
		local lastStamp = nil

		while gui.Parent do
			local now = DateTime.now():ToLocalTime()
			local stamp = string.format("%02d:%02d %02d.%02d.%04d", now.Hour, now.Minute, now.Day, now.Month, now.Year)

			if stamp ~= lastStamp then
				lastStamp = stamp
				timeLabel.Text = string.format("%02d:%02d", now.Hour, now.Minute)
				dateLabel.Text = string.format("%02d.%02d.%04d", now.Day, now.Month, now.Year)
			end

			task.wait(0.25)
		end
	end)

	-- Battery icon and charge.
	local battery = addRect(screen, 176, 17, 32, 17, Color3.fromRGB(190, 240, 255), 1)
	local batteryStroke = Instance.new("UIStroke")
	batteryStroke.Color = Color3.fromRGB(190, 240, 255)
	batteryStroke.Thickness = 2
	batteryStroke.Parent = battery
	addRect(screen, 179, 20, 22, 11, Color3.fromRGB(140, 235, 255), 0)
	addRect(screen, 209, 22, 3, 7, Color3.fromRGB(190, 240, 255), 0)
	addText(screen, "69%", 214, 10, 40, 30, cyanText, Enum.Font.Code)

	-- Picture area with a blue-lit man in sunglasses, suit and smoke.
	local photo = addRect(screen, 10, 84, 238, 168, Color3.fromRGB(12, 46, 110), 0, UDim.new(0, 6))
	local photoShade = Instance.new("UIGradient")
	photoShade.Color = ColorSequence.new(Color3.fromRGB(26, 104, 200), Color3.fromRGB(4, 12, 40))
	photoShade.Rotation = 90
	photoShade.Parent = photo

	for _, light in ipairs({
		{ 30, 26, 24 },
		{ 72, 16, 14 },
		{ 204, 34, 28 },
		{ 178, 86, 12 },
		{ 40, 112, 20 },
		{ 88, 66, 10 },
	}) do
		addRect(photo, light[1], light[2], light[3], light[3], Color3.fromRGB(130, 225, 255), 0.62, UDim.new(1, 0))
	end

	-- Smoke cloud on the left side.
	local smoke = Color3.fromRGB(225, 246, 255)
	addRect(photo, 36, 82, 38, 38, smoke, 0.55, UDim.new(1, 0))
	addRect(photo, 58, 64, 34, 34, smoke, 0.5, UDim.new(1, 0))
	addRect(photo, 80, 76, 34, 34, smoke, 0.45, UDim.new(1, 0))
	addRect(photo, 98, 62, 30, 30, smoke, 0.42, UDim.new(1, 0))
	addRect(photo, 118, 72, 24, 24, smoke, 0.35, UDim.new(1, 0))

	-- Suit, shirt, tie, head and sunglasses.
	local suit = Color3.fromRGB(10, 20, 48)
	local shoulderLeft = addRect(photo, 96, 90, 46, 24, suit, 0, UDim.new(0, 6))
	shoulderLeft.Rotation = -22
	local shoulderRight = addRect(photo, 166, 90, 46, 24, suit, 0, UDim.new(0, 6))
	shoulderRight.Rotation = 22
	addRect(photo, 108, 100, 92, 68, suit, 0, UDim.new(0, 4))
	addRect(photo, 146, 98, 16, 70, Color3.fromRGB(185, 215, 245), 0)
	addRect(photo, 150, 104, 8, 62, Color3.fromRGB(32, 62, 150), 0, UDim.new(0, 2))
	addRect(photo, 146, 86, 16, 16, Color3.fromRGB(140, 170, 200), 0)
	addRect(photo, 133, 40, 42, 48, Color3.fromRGB(170, 190, 210), 0, UDim.new(0, 18))
	addRect(photo, 134, 39, 40, 11, Color3.fromRGB(72, 88, 112), 0, UDim.new(0, 5))
	addRect(photo, 138, 57, 14, 10, Color3.fromRGB(6, 10, 18), 0, UDim.new(0, 3))
	addRect(photo, 156, 57, 14, 10, Color3.fromRGB(6, 10, 18), 0, UDim.new(0, 3))
	addRect(photo, 152, 60, 4, 3, Color3.fromRGB(6, 10, 18), 0)
	addRect(photo, 149, 80, 10, 2, Color3.fromRGB(90, 100, 120), 0)

	addText(
		screen,
		"ISRAVAPE",
		0,
		262,
		258,
		40,
		Color3.fromRGB(170, 235, 255),
		Enum.Font.SourceSansBold,
		Enum.TextXAlignment.Center,
		Color3.fromRGB(0, 140, 255)
	)

	local cyanLine = Color3.fromRGB(90, 200, 255)
	addRect(screen, 26, 317, 80, 2, cyanLine, 0)
	addRect(screen, 152, 317, 80, 2, cyanLine, 0)
	addStar(screen, 129, 318, 12, 4, Color3.fromRGB(120, 220, 255))
	addText(
		screen,
		"Made in Tel Aviv",
		118,
		340,
		128,
		14,
		Color3.fromRGB(150, 210, 255),
		Enum.Font.SourceSans,
		Enum.TextXAlignment.Right
	)
end

local function buildVape()
	local tool = Instance.new("Tool")
	tool.Name = "ISRAVAPE"
	tool.ToolTip = "Hold left mouse button to vape and move faster."
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, 0, 0)
	tool.GripForward = Vector3.new(0, 0, -1)
	tool.GripUp = Vector3.new(0, 1, 0)
	tool.GripRight = Vector3.new(1, 0, 0)
	tool:SetAttribute("VapeClientTool", true)

	-- Shape and colors of the ISRAVAPE model. All parts are welded to the Handle.
	local blueMetal = Color3.fromRGB(18, 52, 140)
	local silver = Color3.fromRGB(225, 232, 242)
	local stripeBlue = Color3.fromRGB(20, 58, 170)
	local bezelBlack = Color3.fromRGB(8, 10, 16)
	local mouthBlack = Color3.fromRGB(14, 16, 22)
	local steel = Color3.fromRGB(176, 182, 192)
	local glassTint = Color3.fromRGB(190, 232, 255)
	local liquid = Color3.fromRGB(70, 185, 245)
	local bubble = Color3.fromRGB(215, 245, 255)
	local vertical = CFrame.Angles(0, 0, math.rad(90))
	local cylinder = Enum.PartType.Cylinder
	local smooth = Enum.Material.SmoothPlastic
	local metal = Enum.Material.Metal

	local handle = makePart(
		tool,
		nil,
		"Handle",
		Vector3.new(0.36, 0.80, 0.26),
		Vector3.new(0, -0.04, 0),
		blueMetal,
		metal
	)

	-- Two silver flag bands with blue stripes and a blue Star of David.
	local topBand = makePart(
		tool,
		handle,
		"TopBand",
		Vector3.new(0.374, 0.115, 0.274),
		Vector3.new(0, 0.3225, 0),
		silver,
		smooth
	)

	local bottomBand = makePart(
		tool,
		handle,
		"BottomBand",
		Vector3.new(0.374, 0.12, 0.274),
		Vector3.new(0, -0.28, 0),
		silver,
		smooth
	)

	for _, stripe in ipairs({ { -1, "Left" }, { 1, "Right" } }) do
		makePart(
			tool,
			handle,
			"TopStripe" .. stripe[2],
			Vector3.new(0.115, 0.042, 0.279),
			Vector3.new(stripe[1] * 0.125, 0.3225, 0),
			stripeBlue,
			smooth
		)
		makePart(
			tool,
			handle,
			"BottomStripe" .. stripe[2],
			Vector3.new(0.115, 0.042, 0.279),
			Vector3.new(stripe[1] * 0.125, -0.28, 0),
			stripeBlue,
			smooth
		)
	end

	addFlagBand(topBand, Enum.NormalId.Front, Vector2.new(374, 115), 42)
	addFlagBand(topBand, Enum.NormalId.Back, Vector2.new(374, 115), 42)
	addFlagBand(bottomBand, Enum.NormalId.Front, Vector2.new(374, 120), 44)
	addFlagBand(bottomBand, Enum.NormalId.Back, Vector2.new(374, 120), 44)

	-- Glossy black screen bezel with the display on the front and the back.
	local bezel = makePart(
		tool,
		handle,
		"ScreenBezel",
		Vector3.new(0.30, 0.46, 0.268),
		Vector3.new(0, 0.0225, 0),
		bezelBlack,
		smooth
	)
	addScreen(bezel, Enum.NormalId.Front)
	addScreen(bezel, Enum.NormalId.Back)

	-- Clear glass pod with light blue liquid and bubbles.
	makePart(
		tool,
		handle,
		"PodCollar",
		Vector3.new(0.026, 0.30, 0.22),
		Vector3.new(0, 0.393, 0),
		blueMetal,
		metal,
		{ shape = cylinder, rotation = vertical }
	)

	makePart(
		tool,
		handle,
		"PodGlass",
		Vector3.new(0.215, 0.29, 0.21),
		Vector3.new(0, 0.492, 0),
		glassTint,
		Enum.Material.Glass,
		{ shape = cylinder, rotation = vertical, transparency = 0.65 }
	)

	makePart(
		tool,
		handle,
		"PodLiquid",
		Vector3.new(0.155, 0.255, 0.18),
		Vector3.new(0, 0.461, 0),
		Color3.fromRGB(110, 205, 250),
		Enum.Material.Neon,
		{ shape = cylinder, rotation = vertical }
	)

	for _, item in ipairs({
		{ 0.048, 0.522, 0.02, 0.046 },
		{ -0.05, 0.512, -0.02, 0.038 },
		{ 0.008, 0.532, -0.028, 0.03 },
		{ -0.022, 0.498, 0.032, 0.028 },
		{ 0.066, 0.492, -0.012, 0.024 },
	}) do
		makePart(
			tool,
			handle,
			"Bubble",
			Vector3.new(item[4], item[4], item[4]),
			Vector3.new(item[1], item[2], item[3]),
			bubble,
			smooth,
			{ shape = Enum.PartType.Ball, transparency = 0.1 }
		)
	end

	-- Black mouthpiece with a small steel dot on top.
	makePart(
		tool,
		handle,
		"MouthpieceBase",
		Vector3.new(0.022, 0.165, 0.15),
		Vector3.new(0, 0.604, 0),
		mouthBlack,
		smooth,
		{ shape = cylinder, rotation = vertical }
	)

	makePart(
		tool,
		handle,
		"Mouthpiece",
		Vector3.new(0.105, 0.15, 0.145),
		Vector3.new(0, 0.6575, 0),
		mouthBlack,
		smooth,
		{ shape = cylinder, rotation = vertical }
	)

	makePart(
		tool,
		handle,
		"MouthpieceLip",
		Vector3.new(0.024, 0.172, 0.162),
		Vector3.new(0, 0.694, 0),
		mouthBlack,
		smooth,
		{ shape = cylinder, rotation = vertical }
	)

	makePart(
		tool,
		handle,
		"MouthpieceTop",
		Vector3.new(0.022, 0.07, 0.07),
		Vector3.new(0, 0.703, 0),
		steel,
		metal,
		{ shape = cylinder, rotation = vertical }
	)

	return tool
end

local state = {
	active = false,
	tool = nil,
	character = nil,
	humanoid = nil,
	head = nil,
	handle = nil,
	weld = nil,
	originalC0 = nil,
	renderConnection = nil,
	holdStartTime = nil,
	pullStartTime = nil,
	exhaleHolder = nil,
}

local boost = {
	active = false,
	fading = false,
	fadeStartTime = nil,
	startTime = nil,
	humanoid = nil,
	originalWalkSpeed = nil,
	boostedWalkSpeed = nil,
	expectedWalkSpeed = nil,
	highlight = nil,
	generation = 0,
	connection = nil,
	liveConnection = nil,
	tint = nil,
	extraInstances = {},
	originalFov = nil,
	expectedFov = nil,
	fadeStartFov = nil,
	fadeStartFill = nil,
	fadeStartOutline = nil,
	originalJumpPower = nil,
	boostedJumpPower = nil,
	expectedJumpPower = nil,
	originalJumpHeight = nil,
	boostedJumpHeight = nil,
	expectedJumpHeight = nil,
	doubleJumpUsed = false,
	cooldownEndsAt = 0,
	trail = nil,
	aura = nil,
	slowFallForce = nil,
	slowFallBaseY = nil,
}

local combo = {
	step = 0,
	expiresAt = 0,
	messageToken = 0,
	gui = nil,
	label = nil,
}

local function addBoostHolder(character, basePart, offset)
	local holder = Instance.new("Part")
	holder.Name = "VapeBoostHolder"
	holder.Size = Vector3.new(0.05, 0.05, 0.05)
	holder.Transparency = 1
	holder.Anchored = false
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CastShadow = false
	holder.Massless = true
	holder.CFrame = basePart.CFrame * CFrame.new(offset)
	holder.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = basePart
	weld.Part1 = holder
	weld.Parent = holder

	local attachment = Instance.new("Attachment")
	attachment.Parent = holder

	table.insert(boost.extraInstances, holder)
	return attachment
end

local TRAIL_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})

-- Aura particle transparency. fade 0 is the strong aura, fade 1 is invisible.
local function makeAuraTransparency(fade)
	local function mix(base)
		return base + (1 - base) * fade
	end

	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, mix(AURA_ALPHA_START)),
		NumberSequenceKeypoint.new(0.5, mix(AURA_ALPHA_MID)),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local TINT_COLOR = Color3.fromRGB(120, 225, 255)
local NO_TINT_COLOR = Color3.new(1, 1, 1)

-- Screen tint color. strength 0 is no tint (white), strength 1 is the full cyan tint.
local function makeTintColor(strength)
	return NO_TINT_COLOR:Lerp(TINT_COLOR, math.clamp(strength, 0, 1))
end

local function createBoostExtras(character)
	-- Light cyan screen tint. It starts with no color and fades in.
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "VapeBoostTint"
	tint.Brightness = 0
	tint.Contrast = 0
	tint.Saturation = 0
	tint.TintColor = makeTintColor(0)
	tint.Parent = Lighting
	boost.tint = tint
	table.insert(boost.extraInstances, tint)

	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	-- Cyan speed trail between the top and the bottom of the body.
	local trailTop = addBoostHolder(character, root, Vector3.new(0, 1.3, 0))
	local trailBottom = addBoostHolder(character, root, Vector3.new(0, -1.3, 0))
	local trail = Instance.new("Trail")
	trail.Name = "VapeSpeedTrail"
	trail.Attachment0 = trailTop
	trail.Attachment1 = trailBottom
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 215, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 240, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 250, 255)),
	})
	trail.Transparency = TRAIL_TRANSPARENCY
	trail.Lifetime = 0.35
	trail.MinLength = 0
	trail.FaceCamera = true
	trail.LightEmission = 0.6
	trail.Parent = trailTop.Parent
	boost.trail = trail
	table.insert(boost.extraInstances, trail)

	-- Soft cyan aura around the body.
	local auraAttachment = addBoostHolder(character, root, Vector3.new(0, 0.4, 0))
	local aura = Instance.new("ParticleEmitter")
	aura.Name = "VapeBodyAura"
	aura.Texture = "rbxasset://textures/particles/smoke_main.dds"
	aura.Color = ColorSequence.new(Color3.fromRGB(80, 225, 255), Color3.fromRGB(200, 250, 255))
	aura.Transparency = makeAuraTransparency(0)
	aura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	aura.Lifetime = NumberRange.new(0.45, AURA_MAX_LIFETIME)
	aura.Rate = AURA_RATE
	aura.Speed = NumberRange.new(0.3, 1.1)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.Acceleration = Vector3.new(0, 0.6, 0)
	aura.LightEmission = 0.35
	aura.LightInfluence = 0.5
	aura.Rotation = NumberRange.new(0, 360)
	aura.RotSpeed = NumberRange.new(-60, 60)
	aura.Enabled = true
	aura.Parent = auraAttachment
	boost.aura = aura
	table.insert(boost.extraInstances, aura)

	-- Slow fall: an upward force cancels part of gravity on your character.
	if workspace.Gravity > 0 then
		local forceAttachment = Instance.new("Attachment")
		forceAttachment.Name = "VapeSlowFallAttachment"
		forceAttachment.Parent = root
		local force = Instance.new("VectorForce")
		force.Name = "VapeSlowFallForce"
		force.Attachment0 = forceAttachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * SLOW_FALL_FACTOR, 0)
		force.Parent = root
		boost.slowFallForce = force
		boost.slowFallBaseY = force.Force.Y
		table.insert(boost.extraInstances, force)
		table.insert(boost.extraInstances, forceAttachment)
	end
end

local function destroyBoostExtras()
	for _, instance in ipairs(boost.extraInstances) do
		if instance and instance.Parent then
			instance:Destroy()
		end
	end
	table.clear(boost.extraInstances)
	boost.tint = nil
	boost.trail = nil
	boost.aura = nil
	boost.slowFallForce = nil
	boost.slowFallBaseY = nil
end

local function tryDoubleJump()
	if not boost.active then
		return
	end

	local humanoid = boost.humanoid
	local character = humanoid and humanoid.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	-- Only in the air, and only one extra jump per boost.
	if humanoid.FloorMaterial ~= Enum.Material.Air or boost.doubleJumpUsed then
		return
	end

	boost.doubleJumpUsed = true

	local jumpVelocity
	if humanoid.UseJumpPower then
		jumpVelocity = humanoid.JumpPower
	else
		jumpVelocity = math.sqrt(2 * math.max(workspace.Gravity, 1) * math.max(humanoid.JumpHeight, 1))
	end
	jumpVelocity = math.clamp(jumpVelocity, 40, 130)

	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, jumpVelocity, velocity.Z)
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
end

local inputConnection = UserInputService.JumpRequest:Connect(tryDoubleJump)

local function mouthOffset(head)
	return Vector3.new(0, -head.Size.Y * 0.26, -(head.Size.Z * 0.5 + 0.06))
end

local function playSound(parent, soundId, volume, playbackSpeed)
	if not parent or not parent.Parent then
		return nil
	end

	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = playbackSpeed or 1
	sound.Parent = parent
	sound:Play()

	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)

	return sound
end

-- Music that plays in a loop while the tool is equipped.
local equipMusic = nil

local function stopEquipMusic()
	if equipMusic then
		equipMusic:Stop()
		equipMusic:Destroy()
		equipMusic = nil
	end
end

local function startEquipMusic(tool)
	stopEquipMusic()

	local sound = Instance.new("Sound")
	sound.Name = "VapeMusic"
	sound.SoundId = SOUNDS.havaNagila
	sound.Volume = 0.5
	sound.Looped = true
	sound.Parent = tool
	sound:Play()

	equipMusic = sound
end

local TRICK_NAMES = {
	ring = "SMOKE RING",
	ghost = "GHOST INHALE",
	french = "FRENCH INHALE",
}

local TRICK_COLORS = {
	ring = Color3.fromRGB(190, 240, 255),
	ghost = Color3.fromRGB(205, 255, 230),
	french = Color3.fromRGB(225, 210, 255),
}

local COMBO_ORDER = { "ring", "ghost", "french" }
local COMBO_COLOR = Color3.fromRGB(255, 225, 120)

local function getTrick(holdTime)
	if holdTime < TRICK_RING_MAX_HOLD then
		return "ring"
	elseif holdTime < TRICK_GHOST_MAX_HOLD then
		return "ghost"
	end
	return "french"
end

local function getComboLabel()
	if combo.gui and combo.gui.Parent and combo.label and combo.label.Parent then
		return combo.label
	end

	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "VapeComboGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Parent = playerGui

	local label = Instance.new("TextLabel")
	label.Name = "ComboLabel"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.8)
	label.Size = UDim2.fromOffset(700, 48)
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.TextSize = 28
	label.TextColor3 = COMBO_COLOR
	label.TextStrokeColor3 = Color3.fromRGB(4, 12, 40)
	label.TextStrokeTransparency = 0.25
	label.Visible = false
	label.Parent = gui

	combo.gui = gui
	combo.label = label
	return label
end

local function showComboText(text, color, duration)
	local label = getComboLabel()
	if not label then
		return
	end

	combo.messageToken += 1
	local token = combo.messageToken
	label.Text = text
	label.TextColor3 = color or COMBO_COLOR
	label.Visible = true

	task.delay(duration or COMBO_MESSAGE_TIME, function()
		if token == combo.messageToken and combo.label then
			combo.label.Visible = false
		end
	end)
end

local function resetCombo()
	combo.step = 0
	combo.expiresAt = 0
	combo.messageToken += 1
	if combo.label then
		combo.label.Visible = false
	end
end

-- Returns true when the combo is complete, and the new combo step.
local function registerTrick(trick)
	local now = os.clock()
	if combo.step > 0 and now > combo.expiresAt then
		combo.step = 0
	end

	if COMBO_ORDER[combo.step + 1] == trick then
		combo.step += 1
		if combo.step >= #COMBO_ORDER then
			combo.step = 0
			combo.expiresAt = 0
			return true, #COMBO_ORDER
		end
		combo.expiresAt = now + COMBO_WINDOW
		return false, combo.step
	end

	-- A smoke ring always starts a new combo. A wrong trick breaks it.
	if trick == COMBO_ORDER[1] then
		combo.step = 1
		combo.expiresAt = now + COMBO_WINDOW
		return false, 1
	end

	combo.step = 0
	combo.expiresAt = 0
	return false, 0
end

local exhaleGeneration = 0

local function stopExhale()
	exhaleGeneration += 1
	if state.exhaleHolder then
		state.exhaleHolder:Destroy()
		state.exhaleHolder = nil
	end
end

local function makeExhaleVapor(parent, sizeScale, color)
	local vapor = Instance.new("ParticleEmitter")
	vapor.Name = "ExhaleVapor"
	vapor.Texture = "rbxasset://textures/particles/smoke_main.dds"
	vapor.Color = ColorSequence.new(color or Color3.fromRGB(215, 245, 255))
	vapor.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.4, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	vapor.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25 * sizeScale),
		NumberSequenceKeypoint.new(0.4, 0.65 * sizeScale),
		NumberSequenceKeypoint.new(1, 1.35 * sizeScale),
	})
	vapor.Lifetime = NumberRange.new(0.7, 1.4)
	vapor.Speed = NumberRange.new(2.0, 3.2)
	vapor.SpreadAngle = Vector2.new(16, 16)
	vapor.Acceleration = Vector3.new(0, 1.4, 0)
	vapor.EmissionDirection = Enum.NormalId.Front
	vapor.Rotation = NumberRange.new(0, 360)
	vapor.RotSpeed = NumberRange.new(-40, 40)
	vapor.LightEmission = 0.12
	vapor.LightInfluence = 0.85
	vapor.ZOffset = 0.15
	vapor.Enabled = true
	vapor.Parent = parent
	return vapor
end

local function playComboBurst(character)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local holder = Instance.new("Part")
	holder.Name = "VapeComboBurst"
	holder.Size = Vector3.new(0.05, 0.05, 0.05)
	holder.Transparency = 1
	holder.Anchored = false
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Massless = true
	holder.CFrame = root.CFrame
	holder.Parent = workspace

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = holder
	weld.Parent = holder

	for i = 1, 14 do
		local angle = (i - 1) / 14 * math.pi * 2
		local outX = math.cos(angle)
		local outZ = math.sin(angle)
		local startPos = Vector3.new(outX * 1.1, 0.2, outZ * 1.1)
		local endPos = Vector3.new(outX * 2.4, 0.5, outZ * 2.4)

		local attachment = Instance.new("Attachment")
		attachment.Name = "ComboBurstAttachment"
		attachment.CFrame = CFrame.lookAt(startPos, endPos)
		attachment.Parent = holder

		local vapor = Instance.new("ParticleEmitter")
		vapor.Name = "ComboBurstVapor"
		vapor.Texture = "rbxasset://textures/particles/smoke_main.dds"
		vapor.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 245, 255)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 225, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 245, 255)),
		})
		vapor.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.6, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		vapor.Size = NumberSequence.new(0.35, 0.9)
		vapor.Lifetime = NumberRange.new(0.5, 0.9)
		vapor.Speed = NumberRange.new(5, 7)
		vapor.SpreadAngle = Vector2.new(8, 8)
		vapor.Acceleration = Vector3.new(0, 0.6, 0)
		vapor.EmissionDirection = Enum.NormalId.Front
		vapor.Rotation = NumberRange.new(0, 360)
		vapor.RotSpeed = NumberRange.new(-40, 40)
		vapor.LightEmission = 0.2
		vapor.LightInfluence = 0.85
		vapor.Rate = 0
		vapor.Enabled = true
		vapor.Parent = attachment
		vapor:Emit(3)
	end

	task.delay(1.5, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
end

local function startExhale(head, holdTime, trick)
	stopExhale()
	local myGeneration = exhaleGeneration
	local duration = EXHALE_TIME + math.min(holdTime * EXHALE_BONUS_PER_SECOND, EXHALE_MAX_BONUS)
	-- A longer pull makes more smoke and slightly bigger smoke.
	local pull = math.clamp(holdTime / EXHALE_FULL_PULL_TIME, 0, 1)
	local sizeScale = 1 + 0.5 * pull

	-- The smoke lives on a workspace part that is welded to the head, because
	-- parts of your own character (and their smoke) are hidden in first person.
	local holder = Instance.new("Part")
	holder.Name = "VapeExhale"
	holder.Size = Vector3.new(0.05, 0.05, 0.05)
	holder.Transparency = 1
	holder.Anchored = false
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Massless = true
	holder.CFrame = head.CFrame
	holder.Parent = workspace

	local headWeld = Instance.new("WeldConstraint")
	headWeld.Part0 = head
	headWeld.Part1 = holder
	headWeld.Parent = holder

	local mouth = mouthOffset(head)
	local emitters = {}
	local activeTime = duration

	if trick == "ring" then
		-- Smoke ring: small puffs around a circle, all blowing forward.
		activeTime = RING_TIME
		for i = 1, RING_POINTS do
			local angle = (i - 1) / RING_POINTS * math.pi * 2
			local outX = math.cos(angle)
			local outY = math.sin(angle)
			local point = mouth + Vector3.new(outX * RING_RADIUS, outY * RING_RADIUS, 0)
			local dir = Vector3.new(outX * 0.23, outY * 0.23, -1).Unit

			local pointAttachment = Instance.new("Attachment")
			pointAttachment.Name = "SmokeRingAttachment"
			pointAttachment.CFrame = CFrame.lookAt(point, point + dir)
			pointAttachment.Parent = holder

			local vapor = makeExhaleVapor(pointAttachment, 0.8, TRICK_COLORS.ring)
			vapor.Rate = 15
			vapor.Lifetime = NumberRange.new(0.55, 0.8)
			vapor.Speed = NumberRange.new(8.5, 10.5)
			vapor.SpreadAngle = Vector2.new(3, 3)
			vapor.Acceleration = Vector3.new(0, 0.2, 0)
			vapor.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.24 * sizeScale),
				NumberSequenceKeypoint.new(0.5, 0.36 * sizeScale),
				NumberSequenceKeypoint.new(1, 0.55 * sizeScale),
			})
			vapor.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(0.55, 0.5),
				NumberSequenceKeypoint.new(1, 1),
			})
			table.insert(emitters, vapor)
		end
	elseif trick == "ghost" then
		-- Ghost inhale: a puff goes forward, then a cloud in front falls back in.
		activeTime = GHOST_FORWARD_TIME + GHOST_BACK_TIME

		local outAttachment = Instance.new("Attachment")
		outAttachment.Name = "GhostOutAttachment"
		outAttachment.Position = mouth
		outAttachment.Parent = holder
		local outVapor = makeExhaleVapor(outAttachment, sizeScale, TRICK_COLORS.ghost)
		outVapor.Rate = 42
		outVapor.Lifetime = NumberRange.new(0.3, 0.45)
		outVapor.Speed = NumberRange.new(5.5, 7)
		outVapor.SpreadAngle = Vector2.new(8, 8)
		outVapor.Acceleration = Vector3.new(0, 0, 0)
		outVapor:Emit(9)
		table.insert(emitters, outVapor)

		local backPos = mouth + Vector3.new(0, 0.1, -GHOST_DISTANCE)
		local backAttachment = Instance.new("Attachment")
		backAttachment.Name = "GhostInAttachment"
		backAttachment.CFrame = CFrame.lookAt(backPos, backPos + Vector3.new(0, 0, 1))
		backAttachment.Parent = holder
		local inVapor = makeExhaleVapor(backAttachment, sizeScale, TRICK_COLORS.ghost)
		inVapor.Rate = 55
		inVapor.Lifetime = NumberRange.new(0.28, 0.38)
		inVapor.Speed = NumberRange.new(11, 13)
		inVapor.SpreadAngle = Vector2.new(4, 4)
		inVapor.Acceleration = Vector3.new(0, 0, 0)
		inVapor.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5 * sizeScale),
			NumberSequenceKeypoint.new(1, 0.15 * sizeScale),
		})
		inVapor.Enabled = false
		table.insert(emitters, inVapor)

		task.delay(GHOST_FORWARD_TIME, function()
			if myGeneration ~= exhaleGeneration then
				return
			end
			if outVapor.Parent then
				outVapor.Enabled = false
			end
			if inVapor.Parent then
				inVapor.Enabled = true
				inVapor:Emit(14)
			end
			if head.Parent then
				playSound(head, SOUNDS.inhale, 0.35, 0.85)
			end
		end)
	elseif trick == "french" then
		-- French inhale: a thin stream that goes out and curves up.
		activeTime = FRENCH_TIME
		local mouthAttachment = Instance.new("Attachment")
		mouthAttachment.Name = "FrenchAttachment"
		mouthAttachment.Position = mouth
		mouthAttachment.Parent = holder
		local vapor = makeExhaleVapor(mouthAttachment, sizeScale * 0.85, TRICK_COLORS.french)
		vapor.Rate = 30
		vapor.Lifetime = NumberRange.new(0.8, 1.2)
		vapor.Speed = NumberRange.new(3.0, 4.2)
		vapor.SpreadAngle = Vector2.new(7, 7)
		vapor.Acceleration = Vector3.new(0, 7.5, 0)
		vapor:Emit(4)
		table.insert(emitters, vapor)
	else
		-- Normal exhale: one cloud from the mouth.
		local attachment = Instance.new("Attachment")
		attachment.Name = "ExhaleAttachment"
		attachment.Position = mouth
		attachment.Parent = holder
		local vapor = makeExhaleVapor(attachment, sizeScale)
		vapor.Rate = 10 + 24 * pull
		vapor:Emit(math.floor(2 + 9 * pull))
		table.insert(emitters, vapor)
	end

	state.exhaleHolder = holder

	-- Stop making new smoke. Smoke that is already out fades away on its own.
	task.delay(activeTime, function()
		if myGeneration == exhaleGeneration then
			for _, emitter in ipairs(emitters) do
				if emitter.Parent then
					emitter.Enabled = false
				end
			end
		end
	end)

	-- Remove the emitter only after the last smoke has faded.
	task.delay(activeTime + SMOKE_FADE_TIME, function()
		if myGeneration == exhaleGeneration then
			stopExhale()
		end
	end)
end

local HIGHLIGHT_FILL_TRANSPARENCY = 0.82
local HIGHLIGHT_OUTLINE_TRANSPARENCY = 0.15

local function finishBoost(applyCooldown)
	boost.generation += 1

	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end

	if boost.liveConnection then
		boost.liveConnection:Disconnect()
		boost.liveConnection = nil
	end

	local humanoid = boost.humanoid
	if humanoid and humanoid.Parent then
		-- Restore only if nothing else changed a value while the boost was active.
		if boost.originalWalkSpeed and boost.expectedWalkSpeed and math.abs(humanoid.WalkSpeed - boost.expectedWalkSpeed) < 0.01 then
			humanoid.WalkSpeed = boost.originalWalkSpeed
		end
		if boost.originalJumpPower and boost.expectedJumpPower and math.abs(humanoid.JumpPower - boost.expectedJumpPower) < 0.01 then
			humanoid.JumpPower = boost.originalJumpPower
		end
		if boost.originalJumpHeight and boost.expectedJumpHeight and math.abs(humanoid.JumpHeight - boost.expectedJumpHeight) < 0.01 then
			humanoid.JumpHeight = boost.originalJumpHeight
		end
	end

	local camera = workspace.CurrentCamera
	if camera and boost.originalFov and boost.expectedFov and math.abs(camera.FieldOfView - boost.expectedFov) < 0.05 then
		camera.FieldOfView = boost.originalFov
	end

	if boost.highlight then
		boost.highlight:Destroy()
		boost.highlight = nil
	end

	destroyBoostExtras()

	if boost.active and applyCooldown then
		boost.cooldownEndsAt = os.clock() + BOOST_COOLDOWN
	end

	boost.active = false
	boost.fading = false
	boost.fadeStartTime = nil
	boost.startTime = nil
	boost.humanoid = nil
	boost.originalWalkSpeed = nil
	boost.boostedWalkSpeed = nil
	boost.expectedWalkSpeed = nil
	boost.originalFov = nil
	boost.expectedFov = nil
	boost.fadeStartFov = nil
	boost.fadeStartFill = nil
	boost.fadeStartOutline = nil
			boost.originalJumpPower = nil
		boost.boostedJumpPower = nil
		boost.expectedJumpPower = nil
		boost.originalJumpHeight = nil
		boost.boostedJumpHeight = nil
		boost.expectedJumpHeight = nil
		boost.doubleJumpUsed = false
	end

local function beginBoostFade()
	if not boost.active or boost.fading then
		return
	end

	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end

	if boost.liveConnection then
		boost.liveConnection:Disconnect()
		boost.liveConnection = nil
	end

	local humanoid = boost.humanoid
	if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		finishBoost()
		return
	end

	boost.generation += 1
	boost.fading = true
	boost.fadeStartTime = os.clock()

	local camera = workspace.CurrentCamera
	boost.fadeStartFov = camera and camera.FieldOfView or nil
	if boost.highlight then
		boost.fadeStartFill = boost.highlight.FillTransparency
		boost.fadeStartOutline = boost.highlight.OutlineTransparency
	end

	boost.connection = RunService.RenderStepped:Connect(function()
		if not boost.active or not boost.fading then
			return
		end

		local currentHumanoid = boost.humanoid
		if not currentHumanoid or not currentHumanoid.Parent or currentHumanoid.Health <= 0 then
			finishBoost()
			return
		end

		local alpha = math.clamp((os.clock() - boost.fadeStartTime) / BOOST_FADE_TIME, 0, 1)
		local speed = boost.boostedWalkSpeed + (boost.originalWalkSpeed - boost.boostedWalkSpeed) * alpha
		boost.expectedWalkSpeed = speed
		currentHumanoid.WalkSpeed = speed

		local highlight = boost.highlight
		if highlight then
			local fillStart = boost.fadeStartFill or HIGHLIGHT_FILL_TRANSPARENCY
			local outlineStart = boost.fadeStartOutline or HIGHLIGHT_OUTLINE_TRANSPARENCY
			highlight.FillTransparency = fillStart + (1 - fillStart) * alpha
			highlight.OutlineTransparency = outlineStart + (1 - outlineStart) * alpha
		end

		local currentCamera = workspace.CurrentCamera
		if currentCamera and boost.originalFov and boost.fadeStartFov then
			local fov = boost.originalFov + (boost.fadeStartFov - boost.originalFov) * (1 - alpha)
			boost.expectedFov = fov
			currentCamera.FieldOfView = fov
		end

		local tint = boost.tint
		if tint then
			tint.Brightness = TINT_BRIGHTNESS * (1 - alpha)
			tint.Saturation = TINT_SATURATION * (1 - alpha)
			tint.TintColor = makeTintColor(1 - alpha)
		end

		-- Jump boost fades back to the normal jump.
		if boost.originalJumpPower and boost.boostedJumpPower then
			local jumpPower = boost.boostedJumpPower + (boost.originalJumpPower - boost.boostedJumpPower) * alpha
			boost.expectedJumpPower = jumpPower
			currentHumanoid.JumpPower = jumpPower
		end
		if boost.originalJumpHeight and boost.boostedJumpHeight then
			local jumpHeight = boost.boostedJumpHeight + (boost.originalJumpHeight - boost.boostedJumpHeight) * alpha
			boost.expectedJumpHeight = jumpHeight
			currentHumanoid.JumpHeight = jumpHeight
		end

		-- Speed trail fades out.
		if boost.trail then
			boost.trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2 + 0.8 * alpha),
				NumberSequenceKeypoint.new(1, 1),
			})
		end

		-- Body aura makes fewer particles and each particle fades out.
		if boost.aura then
			boost.aura.Rate = AURA_RATE * (1 - alpha)
			boost.aura.Transparency = makeAuraTransparency(alpha)
		end

		-- Slow fall fades back to normal gravity.
		if boost.slowFallForce and boost.slowFallBaseY then
			boost.slowFallForce.Force = Vector3.new(0, boost.slowFallBaseY * (1 - alpha), 0)
		end

		if alpha >= 1 then
			-- Keep the last aura particles alive for a moment so they fade fully.
			local aura = boost.aura
			if aura then
				aura.Enabled = false
				local holder = aura.Parent and aura.Parent.Parent
				boost.aura = nil
				for i = #boost.extraInstances, 1, -1 do
					local instance = boost.extraInstances[i]
					if instance == aura or instance == holder then
						table.remove(boost.extraInstances, i)
					end
				end
				if holder and holder.Parent then
					task.delay(AURA_MAX_LIFETIME, function()
						if holder.Parent then
							holder:Destroy()
						end
					end)
				end
			end
			finishBoost(true)
		end
	end)
end

local function getBoostDuration(holdTime)
	return BOOST_LINGER_TIME + math.min(holdTime * BOOST_LINGER_PER_SECOND, BOOST_LINGER_MAX_BONUS)
end

local function scheduleBoostEnd(duration)
	boost.generation += 1
	local myGeneration = boost.generation

	task.delay(duration, function()
		if myGeneration == boost.generation and boost.active and not state.active then
			beginBoostFade()
		end
	end)
end

local function ensureBoost(humanoid, character, holdTime, comboBonus)
	if boost.active and boost.humanoid ~= humanoid then
		finishBoost()
	end

	local wasActive = boost.active
	if not wasActive then
		if os.clock() < boost.cooldownEndsAt then
			return false
		end

		boost.active = true
		boost.humanoid = humanoid
		boost.originalWalkSpeed = humanoid.WalkSpeed
		boost.startTime = os.clock()
		boost.doubleJumpUsed = false
		boost.fadeStartFill = nil
		boost.fadeStartOutline = nil

		local camera = workspace.CurrentCamera
		boost.originalFov = camera and camera.FieldOfView or nil
		boost.expectedFov = boost.originalFov

		local highlight = Instance.new("Highlight")
		highlight.Name = "VapeBoostHighlight"
		highlight.Adornee = character
		highlight.FillColor = Color3.fromRGB(0, 210, 255)
		highlight.OutlineColor = Color3.fromRGB(150, 245, 255)
		highlight.FillTransparency = HIGHLIGHT_FILL_TRANSPARENCY
		highlight.OutlineTransparency = HIGHLIGHT_OUTLINE_TRANSPARENCY
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = character
		boost.highlight = highlight

		-- Jump boost while the boost runs.
		if humanoid.UseJumpPower then
			boost.originalJumpPower = humanoid.JumpPower
			boost.boostedJumpPower = humanoid.JumpPower * JUMP_BOOST_MULTIPLIER
			boost.expectedJumpPower = boost.boostedJumpPower
			humanoid.JumpPower = boost.boostedJumpPower
		else
			boost.originalJumpHeight = humanoid.JumpHeight
			boost.boostedJumpHeight = humanoid.JumpHeight * JUMP_BOOST_MULTIPLIER
			boost.expectedJumpHeight = boost.boostedJumpHeight
			humanoid.JumpHeight = boost.boostedJumpHeight
		end

		createBoostExtras(character)
	end

	-- Scale the speed with the pull time: a short tap is small, a full pull is max.
	local pull = math.clamp(holdTime / BOOST_FULL_PULL_TIME, 0, 1)
	local multiplier = BOOST_MIN_MULTIPLIER + (BOOST_MAX_MULTIPLIER - BOOST_MIN_MULTIPLIER) * pull
	if comboBonus then
		multiplier *= COMBO_BOOST_MULTIPLIER
	end
	boost.boostedWalkSpeed = boost.originalWalkSpeed * multiplier

	-- Cancel any pending fade or linger timer and use the full boost again.
	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end
	if boost.liveConnection then
		boost.liveConnection:Disconnect()
		boost.liveConnection = nil
	end
	boost.generation += 1
	boost.fading = false
	boost.fadeStartTime = nil
	boost.startTime = os.clock()

	if boost.highlight then
		boost.highlight.FillTransparency = HIGHLIGHT_FILL_TRANSPARENCY
		boost.highlight.OutlineTransparency = HIGHLIGHT_OUTLINE_TRANSPARENCY
	end
	if boost.trail then
		boost.trail.Transparency = TRAIL_TRANSPARENCY
	end
	if boost.aura then
		boost.aura.Enabled = true
		boost.aura.Rate = AURA_RATE
		boost.aura.Transparency = makeAuraTransparency(0)
	end
	if boost.slowFallForce and boost.slowFallBaseY then
		boost.slowFallForce.Force = Vector3.new(0, boost.slowFallBaseY, 0)
	end

	if boost.originalJumpPower and boost.boostedJumpPower then
		boost.expectedJumpPower = boost.boostedJumpPower
		humanoid.JumpPower = boost.boostedJumpPower
	end
	if boost.originalJumpHeight and boost.boostedJumpHeight then
		boost.expectedJumpHeight = boost.boostedJumpHeight
		humanoid.JumpHeight = boost.boostedJumpHeight
	end

	boost.expectedWalkSpeed = boost.boostedWalkSpeed
	humanoid.WalkSpeed = boost.boostedWalkSpeed

	boost.liveConnection = RunService.RenderStepped:Connect(function()
		if not boost.active or boost.fading then
			return
		end

		local currentHumanoid = boost.humanoid
		if not currentHumanoid or not currentHumanoid.Parent or currentHumanoid.Health <= 0 then
			finishBoost()
			return
		end

		local now = os.clock()

		-- Pulse the highlight while the boost is strong.
		local highlight = boost.highlight
		if highlight then
			local wave = 0.5 + 0.5 * math.sin(now * HIGHLIGHT_PULSE_SPEED)
			highlight.FillTransparency = 0.88 - 0.12 * wave
			highlight.OutlineTransparency = 0.30 - 0.20 * wave
		end

		-- FOV kick: jump up at the start, then ease back to the normal view.
		local camera = workspace.CurrentCamera
		if camera and boost.originalFov then
			local t = math.clamp((now - boost.startTime) / FOV_RECOVER_TIME, 0, 1)
			local eased = 1 - (1 - t) * (1 - t)
			local fov = boost.originalFov + FOV_KICK * (1 - eased)
			boost.expectedFov = fov
			camera.FieldOfView = fov
		end

		-- Fade the cyan screen tint in.
		local tint = boost.tint
		if tint then
			local t = math.clamp((now - boost.startTime) / TINT_FADE_IN_TIME, 0, 1)
			tint.Brightness = TINT_BRIGHTNESS * t
			tint.Saturation = TINT_SATURATION * t
			tint.TintColor = makeTintColor(t)
		end

		-- Allow one extra jump again after you land.
		if boost.doubleJumpUsed and currentHumanoid.FloorMaterial ~= Enum.Material.Air then
			boost.doubleJumpUsed = false
		end
	end)

	return true
end

local function findRightGrip(character, handle)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if hand then
		local grip = hand:FindFirstChild("RightGrip")
		if grip and grip:IsA("Weld") and (grip.Part0 == hand or grip.Part1 == hand) and grip.Part1 == handle then
			return grip
		end
	end

	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("Weld") and descendant.Name == "RightGrip" and descendant.Part1 == handle then
			return descendant
		end
	end

	return nil
end

local stopVape

local returnAnim = nil -- { connection, weld, originalC0 }

local function cancelReturnAnimation()
	if returnAnim then
		returnAnim.connection:Disconnect()
		returnAnim = nil
	end
end

local function startReturnAnimation(weld, originalC0)
	cancelReturnAnimation()

	local startC0 = weld.C0
	local startTime = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		if not weld.Parent or not weld.Part0 or not weld.Part1 then
			connection:Disconnect()
			if returnAnim and returnAnim.connection == connection then
				returnAnim = nil
			end
			return
		end

		local alpha = math.clamp((os.clock() - startTime) / PULL_RETURN_TIME, 0, 1)
		local eased = 1 - (1 - alpha) * (1 - alpha)
		weld.C0 = startC0:Lerp(originalC0, eased)

		if alpha >= 1 then
			connection:Disconnect()
			if returnAnim and returnAnim.connection == connection then
				returnAnim = nil
			end
		end
	end)

	returnAnim = { connection = connection, weld = weld, originalC0 = originalC0 }
end

local function updateVapePosition()
	if not state.active then
		return
	end

	local tool = state.tool
	local character = state.character
	local head = state.head
	local handle = state.handle
	local weld = state.weld
	local humanoid = state.humanoid

	if
		not tool
		or not character
		or tool.Parent ~= character
		or not head
		or head.Parent ~= character
		or not handle
		or not weld
		or not weld.Parent
		or weld.Part1 ~= handle
		or not weld.Part0
		or not humanoid
		or humanoid.Health <= 0
	then
		stopVape(true)
		return
	end

	-- Front of the head is -Z. Put the mouthpiece tip at the lower front of the head.
	local mouthCFrame = head.CFrame * CFrame.new(mouthOffset(head))
	local targetHandleCFrame = mouthCFrame * VAPE_TILT * CFrame.new(0, -VAPE_TIP_HEIGHT, 0)

	-- RightGrip keeps: Part0.CFrame * C0 = Part1.CFrame * C1
	-- Part0 is the hand and Part1 is the Handle, so set C0 to reach the mouth.
	local targetC0 = weld.Part0.CFrame:Inverse() * targetHandleCFrame * weld.C1
	local alpha = 1
	if state.pullStartTime and state.originalC0 then
		alpha = math.clamp((os.clock() - state.pullStartTime) / PULL_ANIM_TIME, 0, 1)
		-- Ease out: fast at the start, slow at the mouth.
		alpha = 1 - (1 - alpha) * (1 - alpha)
	end
	if alpha < 1 and state.originalC0 then
		weld.C0 = state.originalC0:Lerp(targetC0, alpha)
	else
		weld.C0 = targetC0
	end

	-- Holding too long causes damage, a cough, and releases the vape.
	if state.holdStartTime then
		local elapsed = os.clock() - state.holdStartTime
		if elapsed >= HOLD_DAMAGE_LIMIT then
			humanoid:TakeDamage(HOLD_DAMAGE)
			playSound(head, SOUNDS.cough, 0.9, 1)

			if humanoid.Health <= 0 then
				stopVape(true)
			else
				stopVape(false)
			end
			return
		end
	end
end

stopVape = function(skipEffects)
	if not state.active then
		return
	end

	local holdTime = 0
	if state.holdStartTime then
		holdTime = math.max(os.clock() - state.holdStartTime, 0)
	end

	state.active = false

	if state.renderConnection then
		state.renderConnection:Disconnect()
		state.renderConnection = nil
	end

	local weld = state.weld
	local handle = state.handle
	if weld and weld.Parent and handle and weld.Part1 == handle and state.originalC0 then
		startReturnAnimation(weld, state.originalC0)
	end

	local head = state.head
	local humanoid = state.humanoid
	local character = state.character
	local alive = humanoid and humanoid.Parent and humanoid.Health > 0

	local comboBonus = false
	if not skipEffects and alive and head and head.Parent then
		-- Exhale a vape trick and sound only after you let go.
		local trick = getTrick(holdTime)
		local completed, step = registerTrick(trick)
		comboBonus = completed

		startExhale(head, holdTime, trick)
		playSound(head, SOUNDS.exhale, 0.55, 0.9)

		if comboBonus then
			showComboText("COMBO COMPLETE!  SPEED BOOST", COMBO_COLOR, COMBO_MESSAGE_TIME + 0.6)
			playSound(head, SOUNDS.inhale, 0.6, 1.5)
			playComboBurst(character)
		elseif step > 0 then
			showComboText(string.format("COMBO %d/3: %s", step, TRICK_NAMES[trick]), TRICK_COLORS[trick], COMBO_MESSAGE_TIME)
		else
			showComboText(TRICK_NAMES[trick], TRICK_COLORS[trick], 1.5)
		end
	end

	if not skipEffects and alive and humanoid and character then
		-- The speed boost starts only after you let go.
		if ensureBoost(humanoid, character, holdTime, comboBonus) then
			local extraTime = comboBonus and COMBO_DURATION_BONUS or 0
			scheduleBoostEnd(getBoostDuration(holdTime) + extraTime)
		end
	end

	state.tool = nil
	state.character = nil
	state.humanoid = nil
	state.head = nil
	state.handle = nil
	state.weld = nil
	state.originalC0 = nil
	state.holdStartTime = nil
	state.pullStartTime = nil
end

local function startVape(tool)
	if state.active then
		return
	end

	-- The pull has the same cooldown as the boost effects.
	if os.clock() < boost.cooldownEndsAt then
		return
	end

	local character = tool.Parent
	if not character or character ~= player.Character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	local handle = tool:FindFirstChild("Handle")
	if not humanoid or not head or not head:IsA("BasePart") or not handle or humanoid.Health <= 0 then
		return
	end

	local weld = findRightGrip(character, handle)
	if not weld then
		return
	end

	stopExhale()
	beginBoostFade()

	state.active = true
	state.tool = tool
	state.character = character
	state.humanoid = humanoid
	state.head = head
	state.handle = handle
	state.weld = weld
	if returnAnim and returnAnim.weld == weld then
		state.originalC0 = returnAnim.originalC0
		cancelReturnAnimation()
	else
		state.originalC0 = weld.C0
	end
	state.holdStartTime = os.clock()
	state.pullStartTime = state.holdStartTime

	playSound(handle, SOUNDS.click, 0.25, 1.3)
	playSound(handle, SOUNDS.inhale, 0.5, 1.1)

	state.renderConnection = RunService.RenderStepped:Connect(updateVapePosition)
	updateVapePosition()
end

local currentTool = nil
local toolConnections = {}
local setupGeneration = 0

local function clearToolConnections()
	for _, connection in ipairs(toolConnections) do
		connection:Disconnect()
	end
	table.clear(toolConnections)
end

local function destroyCreatedVapes()
	local containers = { player:FindFirstChild("Backpack"), player.Character }
	for _, container in ipairs(containers) do
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") and child:GetAttribute("VapeClientTool") == true then
					child:Destroy()
				end
			end
		end
	end
end

local function setupCharacter(character)
	setupGeneration += 1
	local myGeneration = setupGeneration

	resetCombo()
	stopExhale()
	stopEquipMusic()
	stopVape(true)
	cancelReturnAnimation()
	finishBoost()
	clearToolConnections()

	if currentTool then
		currentTool:Destroy()
		currentTool = nil
	end

	local backpack = player:WaitForChild("Backpack", 10)
	if myGeneration ~= setupGeneration or not backpack then
		return
	end

	-- Remove any extra Vape tools made by an earlier run of this script.
	destroyCreatedVapes()

	local tool = buildVape()
	currentTool = tool
	tool.Parent = backpack

	table.insert(
		toolConnections,
		tool.Activated:Connect(function()
			startVape(tool)
		end)
	)
	table.insert(
		toolConnections,
		tool.Deactivated:Connect(function()
			stopVape(false)
		end)
	)
	table.insert(
		toolConnections,
		tool.Equipped:Connect(function()
			startEquipMusic(tool)
		end)
	)
	table.insert(
		toolConnections,
		tool.Unequipped:Connect(function()
			stopEquipMusic()
			stopVape(false)
		end)
	)
end

local characterAddedConnection = nil
local characterRemovingConnection = nil

local function cleanupAll()
	setupGeneration += 1
	resetCombo()
	stopExhale()
	stopEquipMusic()
	stopVape(true)
	cancelReturnAnimation()
	finishBoost()
	clearToolConnections()

	if combo.gui then
		combo.gui:Destroy()
		combo.gui = nil
		combo.label = nil
	end

	if currentTool then
		currentTool:Destroy()
		currentTool = nil
	end

	if characterAddedConnection then
		characterAddedConnection:Disconnect()
		characterAddedConnection = nil
	end

	if characterRemovingConnection then
		characterRemovingConnection:Disconnect()
		characterRemovingConnection = nil
	end

	if inputConnection then
		inputConnection:Disconnect()
		inputConnection = nil
	end

	destroyCreatedVapes()
end

-- In an executor, running this script again first removes the previous copy.
if type(getgenv) == "function" then
	local env = getgenv()
	if type(env.VapeClientCleanup) == "function" then
		pcall(env.VapeClientCleanup)
	end
	env.VapeClientCleanup = function()
		cleanupAll()
		env.VapeClientCleanup = nil
	end
end

characterAddedConnection = player.CharacterAdded:Connect(function(character)
	task.spawn(setupCharacter, character)
end)

characterRemovingConnection = player.CharacterRemoving:Connect(function()
	resetCombo()
	stopExhale()
	stopEquipMusic()
	stopVape(true)
	cancelReturnAnimation()
	finishBoost()
end)

if player.Character then
	task.spawn(setupCharacter, player.Character)
end
