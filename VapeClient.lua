--!nonstrict
-- VapeClient.lua
--
-- A client-only Tool that gives you a vape in your Backpack.
--
-- Hold left mouse button while the Tool is equipped to:
--   * move the vape to your character's mouth,
--   * play a device click and inhale sound.
-- Release the button to:
--   * return the vape to your hand,
--   * exhale vapor from your character's mouth and play an exhale sound,
--   * get a cyan highlight and a WalkSpeed boost for a few seconds.
-- A longer pull makes the boost and the exhale last longer.
-- The speed boost and the highlight then fade away slowly, and the smoke fades too.
-- If you hold the button too long (15 seconds), you take small damage, cough,
-- and the vape releases automatically.
--
-- How to use in Roblox Studio:
--   1. Put this code in a LocalScript under StarterPlayer > StarterPlayerScripts.
--      (StarterCharacterScripts also works.)
--   2. Play the game, select "Vape" in the hotbar, then hold left mouse button.
--
-- This runs on your client only. The server does not see the Tool or the speed
-- change. A game with its own speed controller or anti-cheat can override it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local BOOST_MULTIPLIER = 1.75
local BOOST_LINGER_TIME = 6 -- Seconds the full speed boost lasts after a short pull.
local BOOST_LINGER_PER_SECOND = 0.75 -- Extra boost seconds for each second you hold.
local BOOST_LINGER_MAX_BONUS = 12 -- Max extra boost seconds from a long pull.
local BOOST_FADE_TIME = 2.5 -- Seconds for the speed and highlight to fade away.
local EXHALE_TIME = 1.8 -- Seconds the exhale vapor starts coming out.
local EXHALE_BONUS_PER_SECOND = 0.12 -- Extra exhale seconds for each second you hold.
local EXHALE_MAX_BONUS = 1.5 -- Max extra exhale seconds from a long pull.
local EXHALE_FULL_PULL_TIME = 6 -- A pull this long (in seconds) gives the most smoke.
local SMOKE_FADE_TIME = 1.9 -- Seconds the last smoke lasts after the exhale ends.
local HOLD_DAMAGE_LIMIT = 15 -- Seconds of continuous holding before damage.
local HOLD_DAMAGE = 5 -- Health lost per damage tick.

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
	tool.Name = "Vape"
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
	exhaleHolder = nil,
}

local boost = {
	active = false,
	fading = false,
	fadeStartTime = nil,
	humanoid = nil,
	originalWalkSpeed = nil,
	boostedWalkSpeed = nil,
	expectedWalkSpeed = nil,
	highlight = nil,
	generation = 0,
	connection = nil,
}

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

local exhaleGeneration = 0

local function stopExhale()
	exhaleGeneration += 1
	if state.exhaleHolder then
		state.exhaleHolder:Destroy()
		state.exhaleHolder = nil
	end
end

local function startExhale(head, holdTime)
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

	local attachment = Instance.new("Attachment")
	attachment.Name = "ExhaleAttachment"
	attachment.Position = mouthOffset(head)
	attachment.Parent = holder

	local vapor = Instance.new("ParticleEmitter")
	vapor.Name = "ExhaleVapor"
	vapor.Texture = "rbxasset://textures/particles/smoke_main.dds"
	vapor.Color = ColorSequence.new(Color3.fromRGB(215, 245, 255))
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
	vapor.Rate = 10 + 24 * pull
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
	vapor.Parent = attachment
	vapor:Emit(math.floor(2 + 9 * pull))

	state.exhaleHolder = holder

	-- Stop making new smoke. Smoke that is already out fades away on its own.
	task.delay(duration, function()
		if myGeneration == exhaleGeneration and vapor.Parent then
			vapor.Enabled = false
		end
	end)

	-- Remove the emitter only after the last smoke has faded.
	task.delay(duration + SMOKE_FADE_TIME, function()
		if myGeneration == exhaleGeneration then
			stopExhale()
		end
	end)
end

local HIGHLIGHT_FILL_TRANSPARENCY = 0.82
local HIGHLIGHT_OUTLINE_TRANSPARENCY = 0.15

local function finishBoost()
	boost.generation += 1

	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end

	local humanoid = boost.humanoid
	if humanoid and humanoid.Parent and boost.originalWalkSpeed and boost.expectedWalkSpeed then
		-- Restore only if nothing else changed WalkSpeed while the boost was active.
		if math.abs(humanoid.WalkSpeed - boost.expectedWalkSpeed) < 0.01 then
			humanoid.WalkSpeed = boost.originalWalkSpeed
		end
	end

	if boost.highlight then
		boost.highlight:Destroy()
		boost.highlight = nil
	end

	boost.active = false
	boost.fading = false
	boost.fadeStartTime = nil
	boost.humanoid = nil
	boost.originalWalkSpeed = nil
	boost.boostedWalkSpeed = nil
	boost.expectedWalkSpeed = nil
end

local function beginBoostFade()
	if not boost.active or boost.fading then
		return
	end

	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end

	local humanoid = boost.humanoid
	if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
		finishBoost()
		return
	end

	boost.generation += 1
	boost.fading = true
	boost.fadeStartTime = os.clock()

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
			highlight.FillTransparency = HIGHLIGHT_FILL_TRANSPARENCY + (1 - HIGHLIGHT_FILL_TRANSPARENCY) * alpha
			highlight.OutlineTransparency = HIGHLIGHT_OUTLINE_TRANSPARENCY
				+ (1 - HIGHLIGHT_OUTLINE_TRANSPARENCY) * alpha
		end

		if alpha >= 1 then
			finishBoost()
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

local function ensureBoost(humanoid, character)
	if boost.active and boost.humanoid ~= humanoid then
		finishBoost()
	end

	if not boost.active then
		boost.active = true
		boost.humanoid = humanoid
		boost.originalWalkSpeed = humanoid.WalkSpeed
		boost.boostedWalkSpeed = humanoid.WalkSpeed * BOOST_MULTIPLIER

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
	end

	-- Cancel any pending fade or linger timer and use the full boost again.
	if boost.connection then
		boost.connection:Disconnect()
		boost.connection = nil
	end
	boost.generation += 1
	boost.fading = false
	boost.fadeStartTime = nil

	if boost.highlight then
		boost.highlight.FillTransparency = HIGHLIGHT_FILL_TRANSPARENCY
		boost.highlight.OutlineTransparency = HIGHLIGHT_OUTLINE_TRANSPARENCY
	end

	boost.expectedWalkSpeed = boost.boostedWalkSpeed
	humanoid.WalkSpeed = boost.boostedWalkSpeed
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
	weld.C0 = weld.Part0.CFrame:Inverse() * targetHandleCFrame * weld.C1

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
		weld.C0 = state.originalC0
	end

	local head = state.head
	local humanoid = state.humanoid
	local character = state.character
	local alive = humanoid and humanoid.Parent and humanoid.Health > 0

	if not skipEffects and alive and head and head.Parent then
		-- Exhale vapor and sound only after you let go.
		startExhale(head, holdTime)
		playSound(head, SOUNDS.exhale, 0.55, 0.9)
	end

	if not skipEffects and alive and humanoid and character then
		-- The speed boost starts only after you let go.
		ensureBoost(humanoid, character)
		scheduleBoostEnd(getBoostDuration(holdTime))
	end

	state.tool = nil
	state.character = nil
	state.humanoid = nil
	state.head = nil
	state.handle = nil
	state.weld = nil
	state.originalC0 = nil
	state.holdStartTime = nil
end

local function startVape(tool)
	if state.active then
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
	state.originalC0 = weld.C0
	state.holdStartTime = os.clock()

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
				if child:IsA("Tool") and child.Name == "Vape" and child:GetAttribute("VapeClientTool") == true then
					child:Destroy()
				end
			end
		end
	end
end

local function setupCharacter(character)
	setupGeneration += 1
	local myGeneration = setupGeneration

	stopExhale()
	stopEquipMusic()
	stopVape(true)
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
	stopExhale()
	stopEquipMusic()
	stopVape(true)
	finishBoost()
	clearToolConnections()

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
	stopExhale()
	stopEquipMusic()
	stopVape(true)
	finishBoost()
end)

if player.Character then
	task.spawn(setupCharacter, player.Character)
end
