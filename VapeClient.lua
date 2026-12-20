--!nonstrict
-- VapeClient.lua
--
-- A client-only Tool that gives you an "ISRAVAPE" vape in your Backpack.
--
-- The screen on the vape is a small touch interface:
--   * Home: clock, date, battery and app tiles (GAMES, MUSIC, STATS, ABOUT).
--   * GAMES: Tic Tac Toe (you vs the CPU), Snake and Tap Challenge.
--   * STATS: your best game scores.
--   * ABOUT: ISRAVAPE art and "Made in Tel Aviv".
--   * MUSIC: turns the Hava Nagila loop on and off while the vape is equipped.
--
-- Hold left mouse button (not on the screen) while the Tool is equipped to:
--   * move the vape smoothly to your character's mouth,
--   * play a device click and inhale sound.
-- Release the button to:
--   * return the vape to your hand,
--   * exhale vapor from your character's mouth and play an exhale sound.
--
-- How to use in Roblox Studio:
--   1. Put this code in a LocalScript under StarterPlayer > StarterPlayerScripts.
--      (StarterCharacterScripts also works.)
--   2. Play the game, select "ISRAVAPE" in the hotbar, then tap the screen or
--      hold left mouse button to vape.
--
-- This runs on your client only. The server does not see the Tool.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local PULL_ANIM_TIME = 0.18 -- Seconds for the vape to move from the hand to the mouth.
local PULL_RETURN_TIME = 0.15 -- Seconds for the vape to move back to the hand.
local EXHALE_TIME = 1.8 -- Seconds the exhale vapor starts coming out.
local EXHALE_BONUS_PER_SECOND = 0.12 -- Extra exhale seconds for each second you hold.
local EXHALE_MAX_BONUS = 1.5 -- Max extra exhale seconds from a long pull.
local EXHALE_FULL_PULL_TIME = 6 -- A pull this long (in seconds) gives the most smoke.
local SMOKE_FADE_TIME = 1.9 -- Seconds the last smoke lasts after the exhale ends.

local VAPE_SCALE = 1 -- Size of the vape model. 1 is the original size.
local VAPE_TILT = CFrame.Angles(math.rad(22), 0, 0)
local VAPE_TIP_HEIGHT = 0.714 * VAPE_SCALE -- Mouthpiece tip height above the Handle center.

local TAP_TIME = 15 -- Seconds of one Tap Challenge round.
local TAP_TARGET_SIZE = 48 -- Size of the orange tap target in pixels.
local SNAKE_TICK = 0.28 -- Seconds between two snake moves.

-- Public Roblox audio. Change these IDs if you want different sounds.
local SOUNDS = {
	click = "rbxassetid://12221990", -- electronicpingshort.wav
	inhale = "rbxassetid://9125805579", -- Rising Whoosh Hissing Build Up (SFX)
	exhale = "rbxassetid://9126229255", -- Whoosh By Fast Airy Swooshing (SFX)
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

local function makeSurfaceGui(part, face, canvasSize, interactive)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvasSize
	gui.LightInfluence = 0
	if interactive then
		-- Buttons on a SurfaceGui receive clicks only when the gui is in
		-- PlayerGui and Adornee points to the part.
		gui.Adornee = part
		gui.Active = true
		gui.Parent = player:WaitForChild("PlayerGui")
	else
		gui.Parent = part
	end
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

local function addButton(parent, text, x, y, width, height, options)
	options = options or {}

	local button = Instance.new("TextButton")
	button.Name = options.name or "Button"
	button.Position = UDim2.fromOffset(x, y)
	button.Size = UDim2.fromOffset(width, height)
	button.BackgroundColor3 = options.color or Color3.fromRGB(12, 46, 112)
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = options.textColor or Color3.fromRGB(190, 240, 255)
	button.Font = options.font or Enum.Font.SourceSansBold
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = options.corner or UDim.new(0, 8)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.Color = options.strokeColor or Color3.fromRGB(0, 178, 255)
	stroke.Thickness = options.strokeThickness or 2
	stroke.Parent = button

	if options.maxTextSize then
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = options.maxTextSize
		limit.Parent = button
	end

	return button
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

-- Picture area with a blue-lit man in sunglasses, suit and smoke.
local function addVapeArt(parent, x, y)
	local photo = addRect(parent, x, y, 238, 168, Color3.fromRGB(12, 46, 110), 0, UDim.new(0, 6))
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
end

local SNAKE_COLS = 13
local SNAKE_ROWS = 15

local app = {
	page = "home",
	musicOn = true,
	musicSound = nil,
	equipped = false,
	tool = nil,
	screens = {},
	screenGuis = {},
	ttt = { cells = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }, result = "" },
	snake = {
		generation = 0,
		status = "idle",
		score = 0,
		best = 0,
		body = {},
		apple = nil,
		dir = { x = 1, y = 0 },
		nextDir = nil,
	},
	tap = { generation = 0, playing = false, score = 0, best = 0, timeLeft = TAP_TIME, x = 0, y = 0 },
}

local refreshScreens
local setPage
local toggleMusic

-- Tic Tac Toe: you are X, the CPU is O.
local TTT_WINS = {
	{ 1, 2, 3 },
	{ 4, 5, 6 },
	{ 7, 8, 9 },
	{ 1, 4, 7 },
	{ 2, 5, 8 },
	{ 3, 6, 9 },
	{ 1, 5, 9 },
	{ 3, 5, 7 },
}

local function tttWinner(cells)
	for _, line in ipairs(TTT_WINS) do
		local a, b, c = cells[line[1]], cells[line[2]], cells[line[3]]
		if a ~= 0 and a == b and b == c then
			return a
		end
	end

	return 0
end

local function tttBoardFull(cells)
	for i = 1, 9 do
		if cells[i] == 0 then
			return false
		end
	end

	return true
end

local function tttResetBoard()
	app.ttt.cells = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
	app.ttt.result = ""
end

local function tttNewRound()
	tttResetBoard()
	refreshScreens()
end

local function tttCheckResult()
	local cells = app.ttt.cells
	local winner = tttWinner(cells)
	if winner == 1 then
		app.ttt.result = "win"
	elseif winner == 2 then
		app.ttt.result = "lose"
	elseif tttBoardFull(cells) then
		app.ttt.result = "draw"
	end

	return app.ttt.result ~= ""
end

local function tttCpuMove()
	local cells = app.ttt.cells

	local function findMove(mark)
		for _, line in ipairs(TTT_WINS) do
			local count = 0
			local empty = nil
			for i = 1, 3 do
				local value = cells[line[i]]
				if value == mark then
					count += 1
				elseif value == 0 then
					empty = line[i]
				end
			end
			if count == 2 and empty then
				return empty
			end
		end

		return nil
	end

	local move = findMove(2) or findMove(1)
	if not move then
		local free = {}
		for i = 1, 9 do
			if cells[i] == 0 then
				table.insert(free, i)
			end
		end
		if #free > 0 then
			move = free[math.random(1, #free)]
		end
	end

	if move then
		cells[move] = 2
	end
end

local function tttTap(index)
	if app.page ~= "ttt" or app.ttt.result ~= "" then
		return
	end

	local cells = app.ttt.cells
	if cells[index] ~= 0 then
		return
	end

	cells[index] = 1
	if not tttCheckResult() then
		tttCpuMove()
		tttCheckResult()
	end

	refreshScreens()
end

-- Snake.
local function snakePlaceApple()
	local snake = app.snake
	local free = {}
	for y = 1, SNAKE_ROWS do
		for x = 1, SNAKE_COLS do
			local taken = false
			for _, seg in ipairs(snake.body) do
				if seg.x == x and seg.y == y then
					taken = true
					break
				end
			end
			if not taken then
				table.insert(free, { x = x, y = y })
			end
		end
	end

	if #free > 0 then
		snake.apple = free[math.random(1, #free)]
	else
		snake.apple = nil
	end
end

local function snakeReset()
	local snake = app.snake
	snake.generation += 1
	snake.status = "idle"
	snake.score = 0
	snake.dir = { x = 1, y = 0 }
	snake.nextDir = nil
	snake.body = {}

	local startY = math.floor(SNAKE_ROWS / 2) + 1
	for i = 1, 3 do
		table.insert(snake.body, { x = 4 - (i - 1), y = startY })
	end

	snakePlaceApple()
end

local function snakeStop()
	local snake = app.snake
	snake.generation += 1
	if snake.status == "playing" then
		snake.status = "idle"
	end
end

local function snakeInput(dx, dy)
	local snake = app.snake
	if snake.status ~= "playing" then
		return
	end

	local current = snake.nextDir or snake.dir
	if dx == -current.x and dy == -current.y then
		return
	end
	if dx == current.x and dy == current.y then
		return
	end

	snake.nextDir = { x = dx, y = dy }
end

local function snakeStep()
	local snake = app.snake
	if snake.status ~= "playing" then
		return
	end

	if snake.nextDir then
		if not (snake.nextDir.x == -snake.dir.x and snake.nextDir.y == -snake.dir.y) then
			snake.dir = snake.nextDir
		end
		snake.nextDir = nil
	end

	local head = snake.body[1]
	local nx = head.x + snake.dir.x
	local ny = head.y + snake.dir.y
	if nx < 1 or nx > SNAKE_COLS or ny < 1 or ny > SNAKE_ROWS then
		snake.status = "over"
		if snake.score > snake.best then
			snake.best = snake.score
		end
		return
	end

	local eating = snake.apple ~= nil and snake.apple.x == nx and snake.apple.y == ny
	local limit = eating and #snake.body or #snake.body - 1
	for i = 1, limit do
		if snake.body[i].x == nx and snake.body[i].y == ny then
			snake.status = "over"
			if snake.score > snake.best then
				snake.best = snake.score
			end
			return
		end
	end

	table.insert(snake.body, 1, { x = nx, y = ny })
	if eating then
		snake.score += 1
		if snake.score > snake.best then
			snake.best = snake.score
		end
		snakePlaceApple()
	else
		table.remove(snake.body)
	end
end

local function snakeStartGame()
	snakeReset()
	local snake = app.snake
	snake.status = "playing"
	local generation = snake.generation
	refreshScreens()

	task.spawn(function()
		while generation == snake.generation and app.page == "snake" do
			task.wait(SNAKE_TICK)
			if generation ~= snake.generation or app.page ~= "snake" then
				break
			end
			snakeStep()
			refreshScreens()
			if snake.status ~= "playing" then
				break
			end
		end
		refreshScreens()
	end)
end

-- Tap Challenge.
local function tapPlaceTarget()
	local tap = app.tap
	tap.x = math.random(0, 210 - TAP_TARGET_SIZE)
	tap.y = math.random(0, 196 - TAP_TARGET_SIZE)
end

local function tapReset()
	local tap = app.tap
	tap.generation += 1
	tap.playing = false
	tap.score = 0
	tap.timeLeft = TAP_TIME
	tapPlaceTarget()
end

local function tapStop()
	local tap = app.tap
	tap.generation += 1
	if tap.playing then
		tap.playing = false
		if tap.score > tap.best then
			tap.best = tap.score
		end
	end
end

local function tapTargetTap()
	local tap = app.tap
	if not tap.playing then
		return
	end

	tap.score += 1
	if tap.score > tap.best then
		tap.best = tap.score
	end
	tapPlaceTarget()
	refreshScreens()
end

local function tapStartGame()
	tapReset()
	local tap = app.tap
	tap.playing = true
	local generation = tap.generation
	refreshScreens()

	task.spawn(function()
		while generation == tap.generation and app.page == "tap" do
			task.wait(0.25)
			if generation ~= tap.generation or app.page ~= "tap" then
				break
			end
			tap.timeLeft = math.max(tap.timeLeft - 0.25, 0)
			if tap.timeLeft <= 0 then
				tap.playing = false
				if tap.score > tap.best then
					tap.best = tap.score
				end
				break
			end
			refreshScreens()
		end
		refreshScreens()
	end)
end

-- Music that plays in a loop while the tool is equipped and music is on.
local function stopMusicSound()
	if app.musicSound then
		app.musicSound:Stop()
		app.musicSound:Destroy()
		app.musicSound = nil
	end
end

local function startMusicSound()
	stopMusicSound()

	local tool = app.tool
	if not tool or not tool.Parent then
		return
	end

	local sound = Instance.new("Sound")
	sound.Name = "VapeMusic"
	sound.SoundId = SOUNDS.havaNagila
	sound.Volume = 0.5
	sound.Looped = true
	sound.Parent = tool
	sound:Play()

	app.musicSound = sound
end

local function setScreensEnabled(enabled)
	for _, gui in ipairs(app.screenGuis) do
		if gui.Parent then
			gui.Enabled = enabled
		end
	end
end

local function destroyScreenGuis()
	for _, gui in ipairs(app.screenGuis) do
		gui:Destroy()
	end
	table.clear(app.screenGuis)
end

local function resetApp()
	app.page = "home"
	app.equipped = false
	app.tool = nil
	stopMusicSound()
	snakeStop()
	snakeReset()
	tapStop()
	tapReset()
	tttResetBoard()
	table.clear(app.screens)
end

local function addScreen(part, face)
	local gui = makeSurfaceGui(part, face, Vector2.new(300, 460), true)
	gui.Enabled = false
	table.insert(app.screenGuis, gui)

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
	local dimText = Color3.fromRGB(120, 180, 230)
	local cyanLine = Color3.fromRGB(90, 200, 255)

	local timeLabel = addText(screen, "", 12, 6, 120, 34, cyanText, Enum.Font.Code)
	local dateLabel = addText(screen, "", 12, 40, 104, 16, Color3.fromRGB(150, 220, 255), Enum.Font.Code)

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
	local battery = addRect(screen, 176, 14, 32, 17, Color3.fromRGB(190, 240, 255), 1)
	local batteryStroke = Instance.new("UIStroke")
	batteryStroke.Color = Color3.fromRGB(190, 240, 255)
	batteryStroke.Thickness = 2
	batteryStroke.Parent = battery
	addRect(screen, 179, 17, 22, 11, Color3.fromRGB(140, 235, 255), 0)
	addRect(screen, 209, 19, 3, 7, Color3.fromRGB(190, 240, 255), 0)
	addText(screen, "69%", 214, 7, 40, 28, cyanText, Enum.Font.Code)

	addRect(screen, 10, 58, 238, 2, Color3.fromRGB(0, 130, 210), 0)

	local function makePage()
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Position = UDim2.fromOffset(0, 62)
		page.Size = UDim2.fromOffset(258, 352)
		page.BorderSizePixel = 0
		page.Visible = false
		page.Parent = screen
		return page
	end

	local function addHeader(page, title, backAction, titleWidth)
		local back = addButton(page, "< BACK", 10, 8, 62, 26, {
			font = Enum.Font.Code,
			corner = UDim.new(0, 6),
			maxTextSize = 16,
		})
		back.Activated:Connect(backAction)
		addText(page, title, 74, 8, titleWidth or 174, 26, cyanText, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
	end

	-- Home page.
	local home = makePage()
	addText(home, "ISRAVAPE", 0, 0, 258, 30, Color3.fromRGB(170, 235, 255), Enum.Font.SourceSansBold, Enum.TextXAlignment.Center, Color3.fromRGB(0, 140, 255))
	addRect(home, 30, 42, 84, 2, cyanLine, 0)
	addRect(home, 144, 42, 84, 2, cyanLine, 0)
	addStar(home, 129, 43, 10, 3, Color3.fromRGB(120, 220, 255))

	local tileOptions = {
		corner = UDim.new(0, 10),
		color = Color3.fromRGB(11, 44, 110),
		strokeColor = Color3.fromRGB(0, 178, 255),
		strokeThickness = 2,
		maxTextSize = 24,
	}
	local gamesTile = addButton(home, "GAMES", 22, 64, 102, 84, tileOptions)
	gamesTile.Activated:Connect(function()
		setPage("games")
	end)
	local musicTile = addButton(home, "MUSIC: ON", 134, 64, 102, 84, tileOptions)
	musicTile.Activated:Connect(toggleMusic)
	local statsTile = addButton(home, "STATS", 22, 160, 102, 84, tileOptions)
	statsTile.Activated:Connect(function()
		setPage("stats")
	end)
	local aboutTile = addButton(home, "ABOUT", 134, 160, 102, 84, tileOptions)
	aboutTile.Activated:Connect(function()
		setPage("about")
	end)
	addText(home, "TAP AN APP", 0, 258, 258, 14, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)
	addText(home, "Made in Tel Aviv", 118, 324, 128, 14, Color3.fromRGB(150, 210, 255), Enum.Font.SourceSans, Enum.TextXAlignment.Right)

	-- Games menu page.
	local gamesPage = makePage()
	addHeader(gamesPage, "GAMES", function()
		setPage("home")
	end)
	local tttTile = addButton(gamesPage, "TIC TAC TOE", 24, 52, 210, 52, { maxTextSize = 26 })
	tttTile.Activated:Connect(function()
		setPage("ttt")
	end)
	local snakeTile = addButton(gamesPage, "SNAKE", 24, 114, 210, 52, { maxTextSize = 26 })
	snakeTile.Activated:Connect(function()
		setPage("snake")
	end)
	local tapTile = addButton(gamesPage, "TAP CHALLENGE", 24, 176, 210, 52, { maxTextSize = 26 })
	tapTile.Activated:Connect(function()
		setPage("tap")
	end)
	addText(gamesPage, "PICK A GAME", 0, 250, 258, 14, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)

	-- Tic Tac Toe page.
	local tttPage = makePage()
	addHeader(tttPage, "TIC TAC TOE", function()
		setPage("games")
	end)
	local tttStatus = addText(tttPage, "", 10, 38, 238, 22, cyanText, Enum.Font.SourceSansBold, Enum.TextXAlignment.Center)
	local tttButtons = {}
	for index = 1, 9 do
		local row = math.floor((index - 1) / 3)
		local col = (index - 1) % 3
		local cell = addButton(tttPage, "", 31 + col * 68, 68 + row * 68, 60, 60, {
			maxTextSize = 42,
			color = Color3.fromRGB(8, 30, 84),
			corner = UDim.new(0, 8),
		})
		cell.Activated:Connect(function()
			tttTap(index)
		end)
		tttButtons[index] = cell
	end
	local tttNewButton = addButton(tttPage, "NEW ROUND", 60, 274, 138, 28, { maxTextSize = 18 })
	tttNewButton.Activated:Connect(tttNewRound)
	addText(tttPage, "YOU: X   CPU: O", 0, 310, 258, 14, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)

	-- Snake page.
	local snakePage = makePage()
	addHeader(snakePage, "SNAKE", function()
		setPage("games")
	end, 80)
	local snakeScoreLabel = addText(snakePage, "SCORE 0", 154, 8, 94, 26, cyanText, Enum.Font.Code, Enum.TextXAlignment.Right)

	local snakeCells = {}
	for y = 1, SNAKE_ROWS do
		for x = 1, SNAKE_COLS do
			snakeCells[(y - 1) * SNAKE_COLS + x] = addRect(snakePage, 38 + (x - 1) * 14, 40 + (y - 1) * 14, 13, 13, Color3.fromRGB(8, 26, 70), 0, UDim.new(0, 3))
		end
	end

	local function addSnakePad(text, x, y, width, height, dx, dy)
		local button = addButton(snakePage, text, x, y, width, height, {
			maxTextSize = 18,
			corner = UDim.new(0, 6),
		})
		button.Activated:Connect(function()
			snakeInput(dx, dy)
		end)
	end

	addSnakePad("UP", 95, 254, 68, 22, 0, -1)
	addSnakePad("LEFT", 27, 278, 68, 22, -1, 0)
	addSnakePad("DOWN", 95, 278, 68, 22, 0, 1)
	addSnakePad("RIGHT", 163, 278, 68, 22, 1, 0)
	local snakeStartButton = addButton(snakePage, "START", 69, 304, 120, 22, {
		maxTextSize = 16,
		corner = UDim.new(0, 6),
	})
	snakeStartButton.Activated:Connect(snakeStartGame)
	local snakeStatusLabel = addText(snakePage, "", 0, 330, 258, 16, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)

	-- Tap Challenge page.
	local tapPage = makePage()
	addHeader(tapPage, "TAP CHALLENGE", function()
		setPage("games")
	end)
	local tapTimeLabel = addText(tapPage, "TIME 15", 22, 38, 100, 20, cyanText, Enum.Font.Code)
	local tapScoreLabel = addText(tapPage, "SCORE 0", 136, 38, 100, 20, cyanText, Enum.Font.Code, Enum.TextXAlignment.Right)
	local tapArea = addRect(tapPage, 24, 64, 210, 196, Color3.fromRGB(6, 22, 62), 0, UDim.new(0, 8))
	local areaStroke = Instance.new("UIStroke")
	areaStroke.Color = Color3.fromRGB(0, 120, 200)
	areaStroke.Thickness = 2
	areaStroke.Parent = tapArea
	local tapTarget = addButton(tapArea, "TAP", 0, 0, TAP_TARGET_SIZE, TAP_TARGET_SIZE, {
		maxTextSize = 13,
		color = Color3.fromRGB(255, 190, 80),
		textColor = Color3.fromRGB(32, 20, 0),
		strokeColor = Color3.fromRGB(255, 235, 170),
		corner = UDim.new(1, 0),
	})
	tapTarget.Activated:Connect(tapTargetTap)
	local tapStartButton = addButton(tapPage, "START", 69, 268, 120, 28, { maxTextSize = 20 })
	tapStartButton.Activated:Connect(tapStartGame)
	local tapBestLabel = addText(tapPage, "BEST 0", 0, 304, 258, 14, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)
	addText(tapPage, "TAP THE ORANGE CIRCLE", 0, 324, 258, 14, dimText, Enum.Font.Code, Enum.TextXAlignment.Center)

	-- Stats page.
	local statsPage = makePage()
	addHeader(statsPage, "STATS", function()
		setPage("home")
	end)
	addText(statsPage, "BEST TAP SCORE", 24, 60, 150, 20, dimText, Enum.Font.Code)
	local statsTapValue = addText(statsPage, "0", 170, 54, 64, 30, cyanText, Enum.Font.SourceSansBold, Enum.TextXAlignment.Right)
	addRect(statsPage, 24, 94, 210, 1, Color3.fromRGB(0, 120, 200), 0)
	addText(statsPage, "BEST SNAKE SCORE", 24, 110, 160, 20, dimText, Enum.Font.Code)
	local statsSnakeValue = addText(statsPage, "0", 170, 104, 64, 30, cyanText, Enum.Font.SourceSansBold, Enum.TextXAlignment.Right)
	addRect(statsPage, 24, 144, 210, 1, Color3.fromRGB(0, 120, 200), 0)
	addText(statsPage, "DEVICE", 24, 160, 120, 20, dimText, Enum.Font.Code)
	addText(statsPage, "ISRAVAPE", 130, 154, 104, 30, cyanText, Enum.Font.SourceSansBold, Enum.TextXAlignment.Right)

	-- About page.
	local aboutPage = makePage()
	addHeader(aboutPage, "ABOUT", function()
		setPage("home")
	end)
	addVapeArt(aboutPage, 10, 44)
	addText(aboutPage, "ISRAVAPE", 0, 218, 258, 32, Color3.fromRGB(170, 235, 255), Enum.Font.SourceSansBold, Enum.TextXAlignment.Center, Color3.fromRGB(0, 140, 255))
	addRect(aboutPage, 30, 274, 80, 2, cyanLine, 0)
	addRect(aboutPage, 148, 274, 80, 2, cyanLine, 0)
	addStar(aboutPage, 129, 275, 10, 3, Color3.fromRGB(120, 220, 255))
	addText(aboutPage, "Made in Tel Aviv", 118, 296, 128, 14, Color3.fromRGB(150, 210, 255), Enum.Font.SourceSans, Enum.TextXAlignment.Right)

	local function refreshTtt()
		for i = 1, 9 do
			local cell = tttButtons[i]
			local value = app.ttt.cells[i]
			if value == 1 then
				cell.Text = "X"
				cell.TextColor3 = Color3.fromRGB(150, 235, 255)
			elseif value == 2 then
				cell.Text = "O"
				cell.TextColor3 = Color3.fromRGB(255, 210, 120)
			else
				cell.Text = ""
			end
		end

		local result = app.ttt.result
		if result == "win" then
			tttStatus.Text = "YOU WIN!"
			tttStatus.TextColor3 = Color3.fromRGB(150, 255, 190)
		elseif result == "lose" then
			tttStatus.Text = "CPU WINS!"
			tttStatus.TextColor3 = Color3.fromRGB(255, 160, 150)
		elseif result == "draw" then
			tttStatus.Text = "DRAW!"
			tttStatus.TextColor3 = Color3.fromRGB(255, 225, 120)
		else
			tttStatus.Text = "YOUR TURN (X)"
			tttStatus.TextColor3 = cyanText
		end
	end

	local function refreshSnake()
		local snake = app.snake
		local marks = {}
		for index, seg in ipairs(snake.body) do
			marks[(seg.y - 1) * SNAKE_COLS + seg.x] = index == 1 and 2 or 1
		end
		local appleIndex = nil
		if snake.apple then
			appleIndex = (snake.apple.y - 1) * SNAKE_COLS + snake.apple.x
		end

		for index = 1, SNAKE_COLS * SNAKE_ROWS do
			local cell = snakeCells[index]
			if marks[index] == 2 then
				cell.BackgroundColor3 = Color3.fromRGB(200, 250, 255)
			elseif marks[index] == 1 then
				cell.BackgroundColor3 = Color3.fromRGB(60, 210, 255)
			elseif index == appleIndex then
				cell.BackgroundColor3 = Color3.fromRGB(255, 190, 100)
			else
				cell.BackgroundColor3 = Color3.fromRGB(8, 26, 70)
			end
		end

		snakeScoreLabel.Text = "SCORE " .. snake.score
		if snake.status == "over" then
			snakeStatusLabel.Text = "GAME OVER - TAP START"
			snakeStatusLabel.TextColor3 = Color3.fromRGB(255, 170, 150)
			snakeStartButton.Text = "START"
		elseif snake.status == "playing" then
			snakeStatusLabel.Text = "EAT THE FRUIT"
			snakeStatusLabel.TextColor3 = dimText
			snakeStartButton.Text = "RESTART"
		else
			snakeStatusLabel.Text = "TAP START"
			snakeStatusLabel.TextColor3 = dimText
			snakeStartButton.Text = "START"
		end
	end

	local function refreshTap()
		local tap = app.tap
		tapScoreLabel.Text = "SCORE " .. tap.score
		tapTimeLabel.Text = "TIME " .. math.ceil(tap.timeLeft)
		tapBestLabel.Text = "BEST " .. tap.best
		tapStartButton.Text = tap.playing and "RESTART" or "START"
		tapTarget.Visible = tap.playing
		tapTarget.Position = UDim2.fromOffset(tap.x, tap.y)
	end

	local view = {
		refresh = function()
			local page = app.page
			home.Visible = page == "home"
			gamesPage.Visible = page == "games"
			tttPage.Visible = page == "ttt"
			snakePage.Visible = page == "snake"
			tapPage.Visible = page == "tap"
			statsPage.Visible = page == "stats"
			aboutPage.Visible = page == "about"

			musicTile.Text = app.musicOn and "MUSIC: ON" or "MUSIC: OFF"
			musicTile.TextColor3 = app.musicOn and cyanText or Color3.fromRGB(130, 150, 180)

			statsTapValue.Text = tostring(app.tap.best)
			statsSnakeValue.Text = tostring(app.snake.best)

			refreshTtt()
			refreshSnake()
			refreshTap()
		end,
	}

	table.insert(app.screens, view)
	view.refresh()
end

refreshScreens = function()
	for _, view in ipairs(app.screens) do
		view.refresh()
	end
end

setPage = function(pageName)
	if app.page == pageName then
		return
	end

	if app.page == "snake" then
		snakeStop()
	elseif app.page == "tap" then
		tapStop()
	end

	app.page = pageName
	if pageName == "snake" then
		snakeReset()
	elseif pageName == "tap" then
		tapReset()
	elseif pageName == "ttt" and app.ttt.result ~= "" then
		tttResetBoard()
	end

	refreshScreens()
end

toggleMusic = function()
	app.musicOn = not app.musicOn
	if app.musicOn then
		if app.equipped then
			startMusicSound()
		end
	else
		stopMusicSound()
	end
	refreshScreens()
end

local function buildVape()
	local tool = Instance.new("Tool")
	tool.Name = "ISRAVAPE"
	tool.ToolTip = "Tap the screen for games. Hold left mouse button to vape."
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
	-- The screen part must be queryable so the buttons receive clicks and taps.
	bezel.CanQuery = true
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

local exhaleGeneration = 0

local function stopExhale()
	exhaleGeneration += 1
	if state.exhaleHolder then
		state.exhaleHolder:Destroy()
		state.exhaleHolder = nil
	end
end

local function makeExhaleVapor(parent, sizeScale)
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

	local vapor = makeExhaleVapor(attachment, sizeScale)
	vapor.Rate = 10 + 24 * pull
	vapor:Emit(math.floor(2 + 9 * pull))

	state.exhaleHolder = holder

	-- Stop making new smoke. Smoke that is already out fades away on its own.
	task.delay(duration, function()
		if myGeneration == exhaleGeneration and vapor.Parent then
			vapor.Enabled = false
		end
	end)

	-- Remove the holder only after the last smoke has faded.
	task.delay(duration + SMOKE_FADE_TIME, function()
		if myGeneration == exhaleGeneration then
			stopExhale()
		end
	end)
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
	local alive = humanoid and humanoid.Parent and humanoid.Health > 0

	if not skipEffects and alive and head and head.Parent then
		startExhale(head, holdTime)
		playSound(head, SOUNDS.exhale, 0.55, 0.9)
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

-- True when the mouse points at the vape screen, so screen taps do not vape.
local function isPointerOnScreen(tool)
	local mouse = player:GetMouse()
	local target = mouse and mouse.Target
	return target ~= nil and target.Name == "ScreenBezel" and target:IsDescendantOf(tool)
end

local function startVape(tool)
	if state.active then
		return
	end

	if isPointerOnScreen(tool) then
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

	stopExhale()
	stopVape(true)
	cancelReturnAnimation()
	clearToolConnections()
	resetApp()
	destroyScreenGuis()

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
			app.tool = tool
			app.equipped = true
			setScreensEnabled(true)
			if app.musicOn then
				startMusicSound()
			end
		end)
	)
	table.insert(
		toolConnections,
		tool.Unequipped:Connect(function()
			app.equipped = false
			setScreensEnabled(false)
			stopMusicSound()
			stopVape(false)
		end)
	)
end

local characterAddedConnection = nil
local characterRemovingConnection = nil

local function cleanupAll()
	setupGeneration += 1
	stopExhale()
	stopVape(true)
	cancelReturnAnimation()
	clearToolConnections()
	resetApp()
	destroyScreenGuis()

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
	stopVape(true)
	cancelReturnAnimation()
	app.equipped = false
	stopMusicSound()
end)

if player.Character then
	task.spawn(setupCharacter, player.Character)
end
