local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local RushRemote = RemotesFolder:WaitForChild("Rush")
local RaidRemote = RemotesFolder:WaitForChild("Raid")
local RamenRemote = RemotesFolder:WaitForChild("Ramen")
local WorldBossRemote = RemotesFolder:WaitForChild("WorldBoss")

-- ล้าง UI เก่า
for _, name in ipairs({ "FluxLib", "KimmyFloatingIcon", "KimmyCrimsonUI" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then old:Destroy() end
end

local ACCENT = Color3.fromRGB(255, 28, 66)
local BG_DARK = Color3.fromRGB(16, 10, 14)
local PANEL_DARK = Color3.fromRGB(26, 13, 19)
local CARD_DARK = Color3.fromRGB(36, 15, 24)
local TEXT_MAIN = Color3.fromRGB(248, 244, 246)
local TEXT_MUTED = Color3.fromRGB(190, 165, 175)
local TOGGLE_KEY = Enum.KeyCode.RightControl
local RUSH_POLL_INTERVAL = 120

-- Config / Auto Re-execute
local CONFIG_FILE = "KimmyCrimsonConfig.json"
local SCRIPT_CACHE_FILE = "KimmyCrimsonScript.lua"
local SCRIPT_URL = "https://raw.githubusercontent.com/thaiw/TEST/refs/heads/main/Anime-Pixel-Legends.lua"

local function getQueueOnTeleportFn()
	if typeof(queue_on_teleport) == "function" then return queue_on_teleport end
	if syn and typeof(syn.queue_on_teleport) == "function" then return syn.queue_on_teleport end
	if fluxus and typeof(fluxus.queue_on_teleport) == "function" then return fluxus.queue_on_teleport end
	return nil
end

local function isGuiVisibleChain(inst)
	local cur = inst
	while cur and cur ~= LocalPlayer do
		if cur:IsA("ScreenGui") then
			if not cur.Enabled then return false end
		elseif cur:IsA("GuiObject") then
			if not cur.Visible then return false end
		end
		cur = cur.Parent
	end
	return true
end

local function getTabPlayInstance()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	local menu = hud and hud:FindFirstChild("Menu")
	return menu and menu:FindFirstChild("Tab_play") or nil
end

local function getHubPlayCloseInstance()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	local hub = hud and hud:FindFirstChild("Hub_play")
	local panel = hub and hub:FindFirstChild("panel")
	return panel and panel:FindFirstChild("Close") or nil
end

local function isHubPlayVisible()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	local hub = hud and hud:FindFirstChild("Hub_play")
	return hub ~= nil and isGuiVisibleChain(hub)
end

local function getRaidResultInstance()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	return hud and hud:FindFirstChild("RaidResult") or nil
end

local function isRaidResultVisible()
	local raidResult = getRaidResultInstance()
	return raidResult ~= nil and isGuiVisibleChain(raidResult)
end

local function getWorldBossTimerInstance()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	return hud and hud:FindFirstChild("WorldBossTimer") or nil
end

local function isWorldBossTimerVisible()
	local timer = getWorldBossTimerInstance()
	return timer ~= nil and isGuiVisibleChain(timer)
end

local function getWorldBossFightInstance()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local rb = pg and pg:FindFirstChild("RollBrawl")
	local hud = rb and rb:FindFirstChild("HUD")
	local win = hud and hud:FindFirstChild("WorldBossWin")
	local panel = win and win:FindFirstChild("panel")
	return panel and panel:FindFirstChild("WbFight") or nil
end

local function fireButtonSignals(btn)
	local fired = false
	if btn:IsA("GuiButton") then
		pcall(function()
			if typeof(getconnections) == "function" then
				for _, conn in ipairs(getconnections(btn.MouseButton1Click)) do
					conn:Fire()
					fired = true
				end
				for _, conn in ipairs(getconnections(btn.MouseButton1Down)) do
					conn:Fire()
					fired = true
				end
				for _, conn in ipairs(getconnections(btn.Activated)) do
					conn:Fire()
					fired = true
				end
			end
		end)
		if not fired then
			pcall(function()
				if typeof(firesignal) == "function" then
					firesignal(btn.MouseButton1Click)
					fired = true
				end
			end)
		end
		if not fired then
			pcall(function()
				btn:Activate()
				fired = true
			end)
		end
	end

	if btn:IsA("GuiObject") then
		local pos = btn.AbsolutePosition
		local size = btn.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			local cx = pos.X + size.X * 0.5
			local cy = pos.Y + size.Y * 0.5
			pcall(function()
				VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
				task.wait(0.05)
				VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
				fired = true
			end)
		end
	end
	return fired
end

local function isWorldBossDeadOrClosed(viewRes)
	if type(viewRes) == "table" then
		if viewRes.dead == true or viewRes.alive == false or viewRes.ended == true or viewRes.canRetry == false then
			return true
		end
	elseif type(viewRes) == "string" then
		local low = string.lower(viewRes)
		if string.find(low, "dead", 1, true) or string.find(low, "defeat", 1, true) or string.find(low, "end", 1, true) then
			return true
		end
	end
	return false
end

local function canWorldBossRetry()
	local wbFight = getWorldBossFightInstance()
	if wbFight and isGuiVisibleChain(wbFight) then
		if wbFight:IsA("GuiButton") then
			return wbFight.Active and wbFight.Visible
		end
		return true
	end
	return false
end

local function pollWorldBossView()
	local ok, res = pcall(function()
		return WorldBossRemote:InvokeServer("view")
	end)
	if not ok or res == nil or res == false then
		return false, res
	end
	if type(res) == "table" and (res.active == false or res.spawned == false or res.open == false or res.dead == true) then
		return false, res
	end
	return true, res
end

local function triggerTargetsAndWait(rootInst, timeout, expectedVisibleState)
	if not rootInst then
		return false, "Target not found"
	end
	if isHubPlayVisible() == expectedVisibleState then
		return true, expectedVisibleState and "Hub_play already visible" or "Hub_play already closed"
	end

	local targets = {}
	if rootInst:IsA("GuiObject") then
		table.insert(targets, rootInst)
	end
	for _, d in ipairs(rootInst:GetDescendants()) do
		if d:IsA("GuiButton") then
			table.insert(targets, d)
		end
	end

	local anyFired = false
	for _, target in ipairs(targets) do
		if fireButtonSignals(target) then
			anyFired = true
		end
		local deadline = os.clock() + (timeout / math.max(1, #targets))
		while os.clock() < deadline do
			if isHubPlayVisible() == expectedVisibleState then
				return true, (expectedVisibleState and "Opened" or "Closed") .. " Hub_play via " .. target:GetFullName()
			end
			task.wait(0.1)
		end
	end

	if isHubPlayVisible() == expectedVisibleState then
		return true, expectedVisibleState and "Opened Hub_play" or "Closed Hub_play"
	end
	return false, anyFired and "Fired signals but Hub_play state did not change" or "No clickable target"
end

local function clickPlayTabAndVerify(timeout)
	return triggerTargetsAndWait(getTabPlayInstance(), timeout or 1.5, true)
end

local function closeHubPlayAndVerify(timeout)
	return triggerTargetsAndWait(getHubPlayCloseInstance(), timeout or 1.5, false)
end

local function getRushTileText()
	local ok, text = pcall(function()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local rb = pg and pg:FindFirstChild("RollBrawl")
		local hud = rb and rb:FindFirstChild("HUD")
		local hub = hud and hud:FindFirstChild("Hub_play")
		local panel = hub and hub:FindFirstChild("panel")
		local modes = panel and panel:FindFirstChild("Modes")
		local tile = modes and modes:FindFirstChild("Tile_rush")
		local sub = tile and tile:FindFirstChild("TileSub")
		if sub and sub:IsA("TextLabel") then
			return sub.Text
		end
		return ""
	end)
	return ok and tostring(text or "") or ""
end

local function getRushResultLabelText()
	local ok, result = pcall(function()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local rb = pg and pg:FindFirstChild("RollBrawl")
		local hud = rb and rb:FindFirstChild("HUD")
		local rushResult = hud and hud:FindFirstChild("RushResult")
		if not rushResult or not isGuiVisibleChain(rushResult) then
			return ""
		end

		local panel = rushResult:FindFirstChild("panel")
		if not panel then
			return ""
		end

		local children = panel:GetChildren()
		local slot10 = children[10]
		if slot10 then
			local subChildren = slot10:GetChildren()
			local slot4 = subChildren[4]
			local lbl = slot4 and slot4:FindFirstChild("Label")
			if lbl and (lbl:IsA("TextLabel") or lbl:IsA("TextButton")) and lbl.Text ~= "" then
				return lbl.Text
			end
		end

		for _, desc in ipairs(panel:GetDescendants()) do
			if desc.Name == "Label" and (desc:IsA("TextLabel") or desc:IsA("TextButton")) then
				local txt = tostring(desc.Text or "")
				local low = string.lower(txt)
				if string.find(low, "infinite", 1, true) or string.find(txt, "อินฟินิตี้", 1, true) then
					return txt
				end
			end
		end

		return ""
	end)
	return ok and tostring(result or "") or ""
end

local function isRushInfiniteFinished()
	local raw = getRushResultLabelText()
	if raw == "" then
		return false
	end
	local low = string.lower(raw)
	return string.find(low, "infinite", 1, true) ~= nil or string.find(raw, "อินฟินิตี้", 1, true) ~= nil
end

local function isRushReady()
	if isRushInfiniteFinished() then
		return false
	end

	local raw = string.lower(getRushTileText())
	if raw == "" then
		return false
	end
	if string.find(raw, "cleared", 1, true) or string.find(raw, "back in", 1, true) then
		return false
	end
	return true
end

-- State
local AutoWorldBossEnabled = false
local isWorldBossRunning = false
local worldBossSession = 0
local lastWorldBossClick = 0

local AutoRushEnabled = false
local isRushRunning = false
local isInsideRush = false
local rushSession = 0
local rushCooldownUntil = 0
local lastRushTileRefresh = 0

local selectedRaidBoss = "raid_gun"
local selectedRaidTier = 1
local difficultyMap = {
	["Normal"] = 1,
	["Nightmare"] = 2,
	["Abyss"] = 3,
}
local difficultyReverseMap = {
	[1] = "Normal",
	[2] = "Nightmare",
	[3] = "Abyss",
}

local AutoRaidBossEnabled = false
local raidBossSession = 0
local raidConfigVersion = 0
local raidWakeEvent = Instance.new("BindableEvent")
local isInsideRaid = false

local AutoEatEnabled = false
local autoEatSession = 0
local selectedFood = "taiyaki"
local autoEatDelay = 2

local AutoCookEnabled = false
local autoCookSession = 0
local selectedCookAmount = 1
local autoCookDelay = 2

local AntiAfkEnabled = false
local antiAfkConn = nil
local antiAfkSession = 0

local AutoSaveEnabled = false
local AutoReexecEnabled = false
local reexecQueued = false

local isDestroyed = false
local isMinimized = false
local isLoadingConfig = false

-- World Boss Real-life Schedule (01:00, 07:00, 13:00, 19:00)
local WORLD_BOSS_HOURS = { 1, 7, 13, 19 }
local WB_USE_UTC = false -- true ถ้าเซิร์ฟเวอร์อิง UTC, false ถ้าใช้เวลาเครื่อง
local WB_OFFSET_SEC = -3600 -- ลบ 1 ชั่วโมง (-3600 วินาที)
local WB_DISPLAY_LAG_SEC = 1 -- หน่วง/บวกเพิ่มกี่วินาที (เช่น 1 = ช้ากว่าของจริง 1 วิ)
local WB_READY_WINDOW_SEC = 10 -- ถือว่าเข้าหน้าต่างเวลาเกิดก่อน/หลังรอบได้กี่วินาที

local function getDateTable(epochSec)
	return WB_USE_UTC and os.date("!*t", epochSec) or os.date("*t", epochSec)
end

local function getNextWorldBossEpoch(nowEpoch)
	local t = getDateTable(nowEpoch)

	for _, h in ipairs(WORLD_BOSS_HOURS) do
		local candidate = os.time({
			year = t.year,
			month = t.month,
			day = t.day,
			hour = h,
			min = 0,
			sec = 0,
			isdst = false,
		})
		if candidate > nowEpoch then
			return candidate
		end
	end

	local tomorrow = getDateTable(nowEpoch + 86400)
	return os.time({
		year = tomorrow.year,
		month = tomorrow.month,
		day = tomorrow.day,
		hour = WORLD_BOSS_HOURS[1],
		min = 0,
		sec = 0,
		isdst = false,
	})
end

local function getWorldBossScheduleRemaining()
	local nowEpoch = os.time()
	local nextEpoch = getNextWorldBossEpoch(nowEpoch) + WB_OFFSET_SEC
	local remaining = math.max(0, (nextEpoch - nowEpoch) + WB_DISPLAY_LAG_SEC)
	local nextInfo = getDateTable(nextEpoch)
	local nextClock = string.format("%02d:%02d", nextInfo.hour, nextInfo.min)
	return remaining, nextClock
end

local function isWorldBossScheduleReady()
	local remaining = getWorldBossScheduleRemaining()
	return remaining <= WB_READY_WINDOW_SEC
end

local function formatHMS(sec)
	sec = math.max(0, math.floor(sec))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

local function getWorldBossRealtimeLine()
	local remaining, nextClock = getWorldBossScheduleRemaining()
	if remaining <= 0 then
		return string.format("ready (รอบ %s)", nextClock)
	end
	return string.format("%s (รอบ %s)", formatHMS(remaining), nextClock)
end

local function isWorldBossFightReady()
	if isWorldBossTimerVisible() then
		return true
	end
	local viewOk, viewRes = pollWorldBossView()
	if viewOk and not isWorldBossDeadOrClosed(viewRes) then
		return true
	end
	local wbFight = getWorldBossFightInstance()
	if wbFight and isGuiVisibleChain(wbFight) then
		if wbFight:IsA("GuiButton") then
			return wbFight.Active
		end
		return true
	end
	return false
end

local function verifyWorldBossEntered(timeoutSec)
	local deadline = os.clock() + (timeoutSec or 3.0)
	while os.clock() < deadline and not isDestroyed do
		if isWorldBossTimerVisible() then
			return true
		end
		local vOk, vRes = pollWorldBossView()
		if vOk and not isWorldBossDeadOrClosed(vRes) then
			return true
		end
		task.wait(0.25)
	end
	return false
end

local function refreshRushTileViaPlayClose()
	if isDestroyed or isInsideRush or isRushRunning or isWorldBossRunning then
		return
	end
	local openedPlay, playReason = clickPlayTabAndVerify(1.5)
	if not openedPlay then
		warn("[Rush Poll] Tab_play check:", playReason)
		return
	end
	task.wait(0.35)
	local _rushRaw = getRushTileText()
	local closedPlay, closeReason = closeHubPlayAndVerify(1.5)
	if not closedPlay then
		warn("[Rush Poll] Hub_play Close check:", closeReason)
	end
	lastRushTileRefresh = os.clock()
end

-- Save / Load Config
local function saveConfig(force)
	if isLoadingConfig then return end
	if not force and not AutoSaveEnabled then return end
	if typeof(writefile) ~= "function" then
		warn("[Config] executor does not support writefile")
		return
	end
	local data = {
		AutoWorldBossEnabled = AutoWorldBossEnabled,
		AutoRushEnabled = AutoRushEnabled,
		AutoRaidBossEnabled = AutoRaidBossEnabled,
		selectedRaidBoss = selectedRaidBoss,
		selectedRaidTier = selectedRaidTier,
		AutoCookEnabled = AutoCookEnabled,
		AutoEatEnabled = AutoEatEnabled,
		selectedFood = selectedFood,
		selectedCookAmount = selectedCookAmount,
		AntiAfkEnabled = AntiAfkEnabled,
		AutoSaveEnabled = AutoSaveEnabled,
		AutoReexecEnabled = AutoReexecEnabled,
	}
	local ok, err = pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(data))
	end)
	if not ok then
		warn("[Config] save failed:", err)
	end
end

local function loadConfig()
	if typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then
		return nil
	end
	local ok, res = pcall(function()
		if not isfile(CONFIG_FILE) then return nil end
		local raw = readfile(CONFIG_FILE)
		return HttpService:JSONDecode(raw)
	end)
	if ok and type(res) == "table" then
		return res
	end
	return nil
end

local function queueAutoReexec()
	if not AutoReexecEnabled or reexecQueued then return end
	local qfn = getQueueOnTeleportFn()
	if not qfn then
		warn("[Auto Re-exec] executor does not support queue_on_teleport")
		return
	end

	local payload
	if SCRIPT_URL ~= "" then
		payload = string.format('loadstring(game:HttpGet("%s"))()', SCRIPT_URL)
	elseif typeof(readfile) == "function" and typeof(isfile) == "function" and isfile(SCRIPT_CACHE_FILE) then
		payload = string.format('if isfile("%s") then loadstring(readfile("%s"))() end', SCRIPT_CACHE_FILE, SCRIPT_CACHE_FILE)
	else
		warn("[Auto Re-exec] ใส่ SCRIPT_URL หรือบันทึกสคริปต์ไว้ที่ workspace/" .. SCRIPT_CACHE_FILE .. " ก่อน")
		return
	end

	local ok, err = pcall(function()
		qfn(payload)
	end)
	if ok then
		reexecQueued = true
	else
		warn("[Auto Re-exec] queue failed:", err)
	end
end

local function doAntiAfkAction()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)

	pcall(function()
		local cam = workspace.CurrentCamera
		if cam then
			local oldCF = cam.CFrame
			cam.CFrame = oldCF * CFrame.Angles(0, math.rad(1), 0)
			task.wait(0.05)
			cam.CFrame = oldCF
		end
	end)

	pcall(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
		task.wait(0.08)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
	end)
end

local function setAntiAfk(state)
	AntiAfkEnabled = state
	antiAfkSession = antiAfkSession + 1
	local currentSession = antiAfkSession

	if antiAfkConn then
		antiAfkConn:Disconnect()
		antiAfkConn = nil
	end

	if AntiAfkEnabled and not isDestroyed then
		antiAfkConn = LocalPlayer.Idled:Connect(function()
			if not AntiAfkEnabled or isDestroyed then return end
			doAntiAfkAction()
		end)

		task.spawn(function()
			while AntiAfkEnabled and currentSession == antiAfkSession and not isDestroyed do
				task.wait(60)
				if AntiAfkEnabled and currentSession == antiAfkSession and not isDestroyed then
					doAntiAfkAction()
				end
			end
		end)
	end
end

local function quitWorldBoss()
	if not isWorldBossRunning then return end
	local ok, err = pcall(function()
		return WorldBossRemote:InvokeServer("quit")
	end)
	if not ok then
		warn("[WorldBoss] quit failed:", err)
	end
	isWorldBossRunning = false
end

local function leaveRush()
	if not isInsideRush and not isRushRunning then return end
	local okLeave, resLeave = pcall(function()
		return RushRemote:InvokeServer("leave")
	end)
	if not okLeave then
		warn("[Rush] leave failed:", resLeave)
	end
	isInsideRush = false
	isRushRunning = false
	rushCooldownUntil = os.clock() + 1.5
	lastRushTileRefresh = os.clock()
end

local function leaveRaid()
	if not isInsideRaid and not isRaidResultVisible() then return false end
	local okLeave, resLeave = pcall(function()
		return RaidRemote:InvokeServer("leave")
	end)
	if not okLeave then
		warn("[Raid] leave failed:", resLeave)
		return false
	end
	isInsideRaid = false
	return true
end

local function exitRaidResult()
	local okBack, resBack = pcall(function()
		return RaidRemote:InvokeServer("back")
	end)
	if not okBack then
		warn("[Auto Raid] back failed:", resBack)
		return false
	end
	isInsideRaid = false
	return true
end

local function stopAllLoops()
	AutoWorldBossEnabled = false
	worldBossSession = worldBossSession + 1

	AutoRushEnabled = false
	rushSession = rushSession + 1

	AutoRaidBossEnabled = false
	raidBossSession = raidBossSession + 1
	raidConfigVersion = raidConfigVersion + 1
	raidWakeEvent:Fire()

	AutoEatEnabled = false
	autoEatSession = autoEatSession + 1

	AutoCookEnabled = false
	autoCookSession = autoCookSession + 1

	setAntiAfk(false)

	quitWorldBoss()
	leaveRush()
	leaveRaid()
end

local function requestRaidRestart()
	raidConfigVersion = raidConfigVersion + 1
	if AutoRaidBossEnabled and not isDestroyed then
		if isInsideRaid then
			leaveRaid()
		end
		raidWakeEvent:Fire()
	end
end

local function waitForHighPriorityBosses(checkActiveFn)
	while (isWorldBossRunning or isRushRunning) and not isDestroyed and checkActiveFn() do
		task.wait(0.4)
	end
end

local function runRaidBossOnce(currentSession, expectedConfigVer)
	if isDestroyed or currentSession ~= raidBossSession or expectedConfigVer ~= raidConfigVersion then
		return
	end

	-- รอให้ World Boss / Rush ที่กำลังรันอยู่จบก่อน ไม่ไปทับห้อง
	if isWorldBossRunning or isRushRunning then
		waitForHighPriorityBosses(function()
			return AutoRaidBossEnabled and currentSession == raidBossSession
		end)
		task.wait(0.5)
	end

	if os.clock() < rushCooldownUntil then
		task.wait(math.max(0, rushCooldownUntil - os.clock()))
	end

	if not AutoRaidBossEnabled or currentSession ~= raidBossSession or expectedConfigVer ~= raidConfigVersion or isDestroyed or isWorldBossRunning or isRushRunning then
		return
	end

	local okCreate, resCreate = pcall(function()
		return RaidRemote:InvokeServer("create", selectedRaidTier, selectedRaidBoss)
	end)
	if not okCreate then
		warn("[Raid Boss] create failed:", resCreate)
		return
	end

	if not AutoRaidBossEnabled or currentSession ~= raidBossSession or expectedConfigVer ~= raidConfigVersion or isDestroyed or isWorldBossRunning or isRushRunning then
		return
	end

	local okStart, resStart = pcall(function()
		return RaidRemote:InvokeServer("start")
	end)
	if not okStart then
		warn("[Raid Boss] start failed:", resStart)
	else
		isInsideRaid = true
	end
end

local savedCfg = loadConfig()
if savedCfg then
	if type(savedCfg.selectedRaidBoss) == "string" then selectedRaidBoss = savedCfg.selectedRaidBoss end
	if type(savedCfg.selectedRaidTier) == "number" then selectedRaidTier = savedCfg.selectedRaidTier end
	if type(savedCfg.selectedFood) == "string" then selectedFood = savedCfg.selectedFood end
	if type(savedCfg.selectedCookAmount) == "number" then selectedCookAmount = savedCfg.selectedCookAmount end
	if type(savedCfg.AutoSaveEnabled) == "boolean" then AutoSaveEnabled = savedCfg.AutoSaveEnabled end
	if type(savedCfg.AutoReexecEnabled) == "boolean" then AutoReexecEnabled = savedCfg.AutoReexecEnabled end
end

local function addCorner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = inst
	return c
end

local function addStroke(inst, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or ACCENT
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0.45
	s.Parent = inst
	return s
end

local gui = Instance.new("ScreenGui")
gui.Name = "KimmyCrimsonUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 99999
gui.Parent = CoreGui

local floatBtn = Instance.new("ImageButton")
floatBtn.Name = "FloatingIcon"
floatBtn.Size = UDim2.new(0, 56, 0, 56)
floatBtn.Position = UDim2.new(0, 20, 0.5, -28)
floatBtn.BackgroundColor3 = PANEL_DARK
floatBtn.Image = "http://www.roblox.com/asset/?id=6023426915"
floatBtn.ScaleType = Enum.ScaleType.Fit
floatBtn.Visible = false
floatBtn.Active = true
floatBtn.ZIndex = 200
floatBtn.Parent = gui
addCorner(floatBtn, 14)
addStroke(floatBtn, ACCENT, 1.8, 0.1)

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.new(0, 12, 0, 12)
statusDot.Position = UDim2.new(1, -16, 0, 4)
statusDot.BackgroundColor3 = Color3.fromRGB(120, 120, 128)
statusDot.BorderSizePixel = 0
statusDot.ZIndex = 201
statusDot.Parent = floatBtn
addCorner(statusDot, 999)

local function updateStatusDot()
	local active = AutoWorldBossEnabled or AutoRushEnabled or AutoRaidBossEnabled or AutoEatEnabled or AutoCookEnabled or AntiAfkEnabled
	statusDot.BackgroundColor3 = active and Color3.fromRGB(46, 204, 113) or Color3.fromRGB(120, 120, 128)
end

local mainWin = Instance.new("Frame")
mainWin.Name = "MainWindow"
mainWin.Size = UDim2.new(0, 780, 0, 470)
mainWin.Position = UDim2.new(0.5, -390, 0.5, -235)
mainWin.BackgroundColor3 = BG_DARK
mainWin.BorderSizePixel = 0
mainWin.Active = true
mainWin.Parent = gui
addCorner(mainWin, 12)
addStroke(mainWin, ACCENT, 1.5, 0.25)

local winGrad = Instance.new("UIGradient")
winGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(46, 12, 24)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(18, 10, 15)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 8, 11)),
})
winGrad.Rotation = 15
winGrad.Parent = mainWin

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(32, 10, 18)
topBar.BorderSizePixel = 0
topBar.Parent = mainWin
addCorner(topBar, 12)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(0, 160, 1, 0)
titleLbl.Position = UDim2.new(0, 14, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "Anime Pixel Legends"
titleLbl.TextColor3 = ACCENT
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 15
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = topBar

local statsLbl = Instance.new("TextLabel")
statsLbl.Size = UDim2.new(0, 220, 1, 0)
statsLbl.Position = UDim2.new(0.5, -180, 0, 0)
statsLbl.BackgroundTransparency = 1
statsLbl.Text = "FPS: --   PING: --ms   VER: v1.3"
statsLbl.TextColor3 = TEXT_MUTED
statsLbl.Font = Enum.Font.Code
statsLbl.TextSize = 12
statsLbl.Parent = topBar

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(0, 160, 0, 26)
searchBox.Position = UDim2.new(1, -242, 0.5, -13)
searchBox.BackgroundColor3 = Color3.fromRGB(18, 10, 14)
searchBox.TextColor3 = TEXT_MAIN
searchBox.PlaceholderText = "Search..."
searchBox.PlaceholderColor3 = TEXT_MUTED
searchBox.Text = ""
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 12
searchBox.ClearTextOnFocus = false
searchBox.Parent = topBar
addCorner(searchBox, 6)
addStroke(searchBox, ACCENT, 1, 0.6)

local function makeTopBtn(text, xPos, bg, cb)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 30, 0, 26)
	b.Position = UDim2.new(1, xPos, 0.5, -13)
	b.BackgroundColor3 = bg
	b.Text = text
	b.TextColor3 = TEXT_MAIN
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Parent = topBar
	addCorner(b, 6)
	b.MouseButton1Click:Connect(cb)
	return b
end

local function setMinimized(state)
	if isDestroyed then return end
	isMinimized = state
	mainWin.Visible = not isMinimized
	floatBtn.Visible = isMinimized
	updateStatusDot()
end

makeTopBtn("—", -74, Color3.fromRGB(58, 22, 34), function()
	setMinimized(true)
end)

makeTopBtn("×", -38, Color3.fromRGB(175, 22, 42), function()
	isDestroyed = true
	stopAllLoops()
	gui:Destroy()
end)

do
	local dragging, startInput, startPos
	topBar.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startInput = inp.Position
			startPos = mainWin.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local d = inp.Position - startInput
			mainWin.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

do
	local dragging, moved, startInput, startPos = false, false, nil, nil
	floatBtn.InputBegan:Connect(function(inp)
		if isDestroyed then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			startInput = inp.Position
			startPos = floatBtn.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if not dragging or isDestroyed then return end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local d = inp.Position - startInput
			if d.Magnitude > 4 then moved = true end
			floatBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	floatBtn.MouseButton1Click:Connect(function()
		if isDestroyed then return end
		if moved then moved = false return end
		setMinimized(false)
	end)
end

local lastToggle = 0
UserInputService.InputBegan:Connect(function(inp, _gp)
	if isDestroyed then return end
	if inp.KeyCode == TOGGLE_KEY then
		local now = os.clock()
		if now - lastToggle < 0.2 then return end
		lastToggle = now
		setMinimized(not isMinimized)
	end
end)

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -66)
body.Position = UDim2.new(0, 0, 0, 42)
body.BackgroundTransparency = 1
body.Parent = mainWin

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 175, 1, 0)
sidebar.BackgroundColor3 = PANEL_DARK
sidebar.BorderSizePixel = 0
sidebar.Parent = body

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 6)
sideList.Parent = sidebar

local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 10)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

local contentArea = Instance.new("Frame")
contentArea.Size = UDim2.new(1, -187, 1, -10)
contentArea.Position = UDim2.new(0, 182, 0, 6)
contentArea.BackgroundTransparency = 1
contentArea.Parent = body

local footer = Instance.new("TextLabel")
footer.Size = UDim2.new(1, 0, 0, 24)
footer.Position = UDim2.new(0, 0, 1, -24)
footer.BackgroundColor3 = Color3.fromRGB(20, 9, 13)
footer.BorderSizePixel = 0
footer.Text = "Kimmy • Anime Pixel Legends v1.3"
footer.TextColor3 = TEXT_MUTED
footer.Font = Enum.Font.Gotham
footer.TextSize = 11
footer.Parent = mainWin

local tabs = {}
local searchableRows = {}

local function createTab(name)
	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "_Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.ScrollBarThickness = 4
	page.ScrollBarImageColor3 = ACCENT
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = contentArea

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.Parent = page

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = Color3.fromRGB(36, 15, 22)
	btn.Text = "  " .. name
	btn.TextColor3 = TEXT_MUTED
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 13
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Parent = sidebar
	addCorner(btn, 7)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 0.7, 0)
	bar.Position = UDim2.new(0, 0, 0.15, 0)
	bar.BackgroundColor3 = ACCENT
	bar.Visible = false
	bar.Parent = btn
	addCorner(bar, 2)

	btn.MouseButton1Click:Connect(function()
		for _, t in pairs(tabs) do
			t.page.Visible = false
			t.btn.TextColor3 = TEXT_MUTED
			t.bar.Visible = false
		end
		page.Visible = true
		btn.TextColor3 = TEXT_MAIN
		bar.Visible = true
	end)

	local entry = { page = page, btn = btn, bar = bar }
	table.insert(tabs, entry)
	if #tabs == 1 then
		page.Visible = true
		btn.TextColor3 = TEXT_MAIN
		bar.Visible = true
	end
	return page
end

local function createSection(parentPage, title)
	local sec = Instance.new("Frame")
	sec.Size = UDim2.new(1, -6, 0, 42)
	sec.AutomaticSize = Enum.AutomaticSize.Y
	sec.BackgroundColor3 = CARD_DARK
	sec.Parent = parentPage
	addCorner(sec, 9)
	addStroke(sec, ACCENT, 1.2, 0.35)

	local header = Instance.new("TextButton")
	header.Size = UDim2.new(1, 0, 0, 38)
	header.BackgroundTransparency = 1
	header.Text = "  " .. title
	header.TextColor3 = TEXT_MAIN
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = sec

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.new(0, 28, 1, 0)
	arrow.Position = UDim2.new(1, -32, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "v"
	arrow.TextColor3 = ACCENT
	arrow.Font = Enum.Font.GothamBold
	arrow.TextSize = 13
	arrow.Parent = header

	local bodyHolder = Instance.new("Frame")
	bodyHolder.Size = UDim2.new(1, -16, 0, 0)
	bodyHolder.Position = UDim2.new(0, 8, 0, 40)
	bodyHolder.AutomaticSize = Enum.AutomaticSize.Y
	bodyHolder.BackgroundTransparency = 1
	bodyHolder.Parent = sec

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.Parent = bodyHolder

	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = bodyHolder

	local open = true
	header.MouseButton1Click:Connect(function()
		open = not open
		bodyHolder.Visible = open
		arrow.Text = open and "v" or "^"
	end)

	return bodyHolder
end

local function addToggleRow(parent, labelText, defaultVal, callback)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 36)
	row.BackgroundColor3 = PANEL_DARK
	row.Parent = parent
	addCorner(row, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -70, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = TEXT_MAIN
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local state = defaultVal and true or false
	local pill = Instance.new("TextButton")
	pill.Size = UDim2.new(0, 46, 0, 24)
	pill.Position = UDim2.new(1, -56, 0.5, -12)
	pill.BackgroundColor3 = state and ACCENT or Color3.fromRGB(65, 55, 62)
	pill.Text = ""
	pill.Parent = row
	addCorner(pill, 999)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 18, 0, 18)
	knob.Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.Parent = pill
	addCorner(knob, 999)

	local function setVal(v)
		state = v
		pill.BackgroundColor3 = state and ACCENT or Color3.fromRGB(65, 55, 62)
		knob.Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
		callback(state)
		saveConfig(false)
	end

	pill.MouseButton1Click:Connect(function()
		setVal(not state)
	end)

	table.insert(searchableRows, { text = string.lower(labelText), row = row })
	return setVal
end

local function addDropdownRow(parent, labelText, options, defaultOption, callback)
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(1, 0, 0, 62)
	wrap.AutomaticSize = Enum.AutomaticSize.Y
	wrap.BackgroundTransparency = 1
	wrap.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 20)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = TEXT_MUTED
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = wrap

	local box = Instance.new("TextButton")
	box.Size = UDim2.new(1, 0, 0, 34)
	box.Position = UDim2.new(0, 0, 0, 22)
	box.BackgroundColor3 = Color3.fromRGB(58, 12, 26)
	box.Text = "  " .. tostring(defaultOption)
	box.TextColor3 = TEXT_MAIN
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 13
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = wrap
	addCorner(box, 7)
	addStroke(box, ACCENT, 1, 0.35)

	local menu = Instance.new("Frame")
	menu.Size = UDim2.new(1, 0, 0, #options * 30)
	menu.Position = UDim2.new(0, 0, 0, 58)
	menu.BackgroundColor3 = Color3.fromRGB(28, 10, 18)
	menu.Visible = false
	menu.ZIndex = 60
	menu.Parent = wrap
	addCorner(menu, 7)
	addStroke(menu, ACCENT, 1.2, 0.2)

	local mLayout = Instance.new("UIListLayout")
	mLayout.Parent = menu

	for _, opt in ipairs(options) do
		local item = Instance.new("TextButton")
		item.Size = UDim2.new(1, 0, 0, 30)
		item.BackgroundColor3 = Color3.fromRGB(28, 10, 18)
		item.Text = "  " .. tostring(opt)
		item.TextColor3 = TEXT_MAIN
		item.Font = Enum.Font.Gotham
		item.TextSize = 13
		item.TextXAlignment = Enum.TextXAlignment.Left
		item.ZIndex = 61
		item.Parent = menu

		item.MouseButton1Click:Connect(function()
			box.Text = "  " .. tostring(opt)
			menu.Visible = false
			wrap.Size = UDim2.new(1, 0, 0, 62)
			callback(opt)
			saveConfig(false)
		end)
	end

	box.MouseButton1Click:Connect(function()
		menu.Visible = not menu.Visible
		wrap.Size = UDim2.new(1, 0, 0, menu.Visible and (62 + #options * 30 + 4) or 62)
	end)

	table.insert(searchableRows, { text = string.lower(labelText), row = wrap })
end

local mainPage = createTab("MainFarm")
local miscPage = createTab("Misc")

local bossSec = createSection(mainPage, "Boss Modes")

local setAutoWorldBossUI = addToggleRow(bossSec, "Auto World Boss", false, function(t)
	AutoWorldBossEnabled = t
	updateStatusDot()
	worldBossSession = worldBossSession + 1
	local currentSession = worldBossSession

	if AutoWorldBossEnabled then
		task.spawn(function()
			while AutoWorldBossEnabled and currentSession == worldBossSession and not isDestroyed do
				local scheduleReady = isWorldBossScheduleReady()
				local viewOk, viewRes = pollWorldBossView()
				local bossAlive = (viewOk and not isWorldBossDeadOrClosed(viewRes)) or isWorldBossTimerVisible()

				-- ถ้ากำลังลง Raid อยู่ ให้รอให้รอบ Raid ปัจจุบันจบก่อน กันห้องค้าง
				if isInsideRaid and (scheduleReady or bossAlive) then
					task.wait(1.0)
					continue
				end

				if bossAlive or scheduleReady then
					if isInsideRush or isRushRunning then
						leaveRush()
						task.wait(0.35)
					end

					local entered = bossAlive
					if not entered and (os.clock() - lastWorldBossClick) >= 1.2 then
						local args = { "fight" }
						local okFight, resFight = pcall(function()
							return WorldBossRemote:InvokeServer(unpack(args))
						end)
						lastWorldBossClick = os.clock()
						if okFight then
							entered = verifyWorldBossEntered(3.0)
						else
							warn("[Auto World Boss] fight failed:", resFight)
						end
					end

					if entered then
						isWorldBossRunning = true

						while AutoWorldBossEnabled and currentSession == worldBossSession and not isDestroyed do
							task.wait(1.0)

							local vOk, vRes = pollWorldBossView()
							if isWorldBossDeadOrClosed(vRes) or (vOk and vRes == false) then
								local qArgs = { "quit" }
								pcall(function()
									return WorldBossRemote:InvokeServer(unpack(qArgs))
								end)
								isWorldBossRunning = false
								break
							end

							if isRaidResultVisible() then
								if canWorldBossRetry() then
									local aArgs = { "again" }
									local okAgain, resAgain = pcall(function()
										return WorldBossRemote:InvokeServer(unpack(aArgs))
									end)
									if not okAgain then
										warn("[Auto World Boss] again failed:", resAgain)
										local qArgs = { "quit" }
										pcall(function()
											return WorldBossRemote:InvokeServer(unpack(qArgs))
										end)
										isWorldBossRunning = false
										break
									end
								else
									local qArgs = { "quit" }
									pcall(function()
										return WorldBossRemote:InvokeServer(unpack(qArgs))
									end)
									isWorldBossRunning = false
									break
								end
							elseif not isWorldBossTimerVisible() and not vOk then
								local qArgs = { "quit" }
								pcall(function()
									return WorldBossRemote:InvokeServer(unpack(qArgs))
								end)
								isWorldBossRunning = false
								break
							end
						end
					else
						task.wait(1.5)
					end
				else
					if isWorldBossRunning then
						quitWorldBoss()
					end
					task.wait(1.0)
				end
			end

			quitWorldBoss()
			updateStatusDot()
		end)
	else
		quitWorldBoss()
		updateStatusDot()
	end
end)

local bossStatusLbl = Instance.new("TextLabel")
bossStatusLbl.Size = UDim2.new(1, -12, 0, 24)
bossStatusLbl.BackgroundTransparency = 1
bossStatusLbl.Text = "World Boss: waiting sync"
bossStatusLbl.TextColor3 = TEXT_MUTED
bossStatusLbl.Font = Enum.Font.Code
bossStatusLbl.TextSize = 12
bossStatusLbl.TextWrapped = true
bossStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
bossStatusLbl.TextYAlignment = Enum.TextYAlignment.Top
bossStatusLbl.Parent = bossSec

local bossStatusPad = Instance.new("UIPadding")
bossStatusPad.PaddingLeft = UDim.new(0, 8)
bossStatusPad.Parent = bossStatusLbl

task.spawn(function()
	while not isDestroyed do
		bossStatusLbl.Text = "World Boss: " .. getWorldBossRealtimeLine()
		task.wait(0.25)
	end
end)

local setAutoRushUI = addToggleRow(bossSec, "Auto Boss Rush", false, function(t)
	AutoRushEnabled = t
	updateStatusDot()
	rushSession = rushSession + 1
	local currentSession = rushSession

	if AutoRushEnabled then
		lastRushTileRefresh = 0
		task.spawn(function()
			while AutoRushEnabled and currentSession == rushSession and not isDestroyed do
				if isWorldBossRunning or (AutoWorldBossEnabled and isWorldBossFightReady()) then
					if isInsideRush or isRushRunning then
						leaveRush()
					end
					task.wait(0.4)
					continue
				end

				if not isInsideRush and not isRushRunning then
					if (os.clock() - lastRushTileRefresh) >= RUSH_POLL_INTERVAL then
						refreshRushTileViaPlayClose()
					end
				end

				if isRushReady() then
					isRushRunning = true

					if isInsideRaid then
						leaveRaid()
						task.wait(0.4)
					end

					if not AutoRushEnabled or currentSession ~= rushSession or isDestroyed or isWorldBossRunning then
						leaveRush()
						break
					end

					local okStart, resStart = pcall(function()
						return RushRemote:InvokeServer("start", "bijuu")
					end)
					if not okStart then
						warn("[Auto Rush] start failed:", resStart)
						leaveRush()
						task.wait(2)
					else
						isInsideRush = true

						while AutoRushEnabled and currentSession == rushSession and not isDestroyed do
							if isWorldBossRunning or (AutoWorldBossEnabled and isWorldBossFightReady()) then
								break
							end
							if isRushInfiniteFinished() or not isRushReady() then
								break
							end

							local okCont, resCont = pcall(function()
								return RushRemote:InvokeServer("continue")
							end)
							if not okCont then
								warn("[Auto Rush] continue failed:", resCont)
								task.wait(1)
							else
								task.wait(0.5)
							end
						end

						if not isWorldBossRunning then
							refreshRushTileViaPlayClose()
							task.wait(0.4)
						end

						leaveRush()
						updateStatusDot()
						task.wait(1.5)
					end
				else
					isRushRunning = false
					task.wait(1)
				end
			end

			leaveRush()
			updateStatusDot()
		end)
	else
		leaveRush()
		updateStatusDot()
	end
end)

addDropdownRow(bossSec, "Raid Boss", { "raid_gun", "rb_golem", "rb_twin", "krampus" }, selectedRaidBoss, function(opt)
	local nextBoss = tostring(opt)
	if nextBoss == selectedRaidBoss then return end
	selectedRaidBoss = nextBoss
	requestRaidRestart()
end)

addDropdownRow(bossSec, "Raid Difficulty", { "Normal", "Nightmare", "Abyss" }, difficultyReverseMap[selectedRaidTier] or "Normal", function(opt)
	local nextTier = difficultyMap[tostring(opt)] or 1
	if nextTier == selectedRaidTier then return end
	selectedRaidTier = nextTier
	requestRaidRestart()
end)

local setAutoRaidUI = addToggleRow(bossSec, "Auto Raid Boss", false, function(t)
	AutoRaidBossEnabled = t
	updateStatusDot()
	raidBossSession = raidBossSession + 1
	local currentSession = raidBossSession

	if AutoRaidBossEnabled then
		raidConfigVersion = raidConfigVersion + 1
		task.spawn(function()
			while AutoRaidBossEnabled and currentSession == raidBossSession and not isDestroyed do
				if isRaidResultVisible() then
					exitRaidResult()
					task.wait(0.6)
				end

				local configVerAtStart = raidConfigVersion
				runRaidBossOnce(currentSession, configVerAtStart)

				local waitElapsed = 0
				local wokeByConfig = false
				local conn = raidWakeEvent.Event:Connect(function()
					wokeByConfig = true
				end)

				while waitElapsed < 3 and not wokeByConfig and AutoRaidBossEnabled and currentSession == raidBossSession and not isDestroyed do
					-- รอให้ Raid รอบปัจจุบันจบก่อน ไม่เตะออกตอนบอสโลกมา
					if not isInsideRaid and (isWorldBossRunning or isRushRunning) then
						break
					end

					if isRaidResultVisible() then
						exitRaidResult()
						task.wait(0.6)
						break
					end

					task.wait(0.15)
					waitElapsed = waitElapsed + 0.15
				end

				conn:Disconnect()
			end

			leaveRaid()
			updateStatusDot()
		end)
	else
		leaveRaid()
		updateStatusDot()
	end
end)

local foodSec = createSection(mainPage, "Food / Buffs")

addDropdownRow(foodSec, "Food", { "taiyaki" }, selectedFood, function(opt)
	selectedFood = tostring(opt)
end)

addDropdownRow(foodSec, "Cook Amount", { "1", "5", "10", "25" }, tostring(selectedCookAmount), function(opt)
	local amt = tonumber(opt) or 1
	selectedCookAmount = math.max(1, math.floor(amt))
end)

local setAutoCookUI = addToggleRow(foodSec, "Auto Cook", false, function(t)
	AutoCookEnabled = t
	updateStatusDot()
	autoCookSession = autoCookSession + 1
	local currentSession = autoCookSession

	if AutoCookEnabled then
		task.spawn(function()
			while AutoCookEnabled and currentSession == autoCookSession and not isDestroyed do
				local okCook, resCook = pcall(function()
					return RamenRemote:InvokeServer("cook", selectedFood, selectedCookAmount)
				end)
				if not okCook then
					warn("[Auto Cook] cook failed:", resCook)
					task.wait(10)
				else
					task.wait(autoCookDelay)
				end
			end
			updateStatusDot()
		end)
	else
		updateStatusDot()
	end
end)

local setAutoEatUI = addToggleRow(foodSec, "Auto Eat", false, function(t)
	AutoEatEnabled = t
	updateStatusDot()
	autoEatSession = autoEatSession + 1
	local currentSession = autoEatSession

	if AutoEatEnabled then
		task.spawn(function()
			while AutoEatEnabled and currentSession == autoEatSession and not isDestroyed do
				local okEat, resEat = pcall(function()
					return RamenRemote:InvokeServer("eat", selectedFood, false)
				end)
				if not okEat then
					warn("[Auto Eat] eat failed:", resEat)
					task.wait(10)
				else
					task.wait(autoEatDelay)
				end
			end
			updateStatusDot()
		end)
	else
		updateStatusDot()
	end
end)

local miscSec = createSection(miscPage, "Controls")

local setAntiAfkUI = addToggleRow(miscSec, "Anti-AFK", true, function(t)
	setAntiAfk(t)
	updateStatusDot()
end)

local setAutoSaveUI = addToggleRow(miscSec, "Auto Save Config", AutoSaveEnabled, function(t)
	AutoSaveEnabled = t
	if AutoSaveEnabled then
		saveConfig(true)
	end
end)

local setAutoReexecUI = addToggleRow(miscSec, "Auto Run After Rejoin", AutoReexecEnabled, function(t)
	AutoReexecEnabled = t
	if AutoReexecEnabled then
		queueAutoReexec()
	else
		reexecQueued = false
	end
end)

if savedCfg and savedCfg.AutoSaveEnabled then
	isLoadingConfig = true
	if savedCfg.AutoWorldBossEnabled then setAutoWorldBossUI(true) end
	if savedCfg.AutoRushEnabled then setAutoRushUI(true) end
	if savedCfg.AutoRaidBossEnabled then setAutoRaidUI(true) end
	if savedCfg.AutoCookEnabled then setAutoCookUI(true) end
	if savedCfg.AutoEatEnabled then setAutoEatUI(true) end
	if savedCfg.AntiAfkEnabled then setAntiAfkUI(true) end
	isLoadingConfig = false
	if AutoReexecEnabled then
		queueAutoReexec()
	end
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text)
	for _, item in ipairs(searchableRows) do
		item.row.Visible = (q == "" or string.find(item.text, q, 1, true) ~= nil)
	end
end)

local accTime, frames = 0, 0
RunService.RenderStepped:Connect(function(dt)
	if isDestroyed then return end
	accTime = accTime + dt
	frames = frames + 1
	if accTime >= 0.5 then
		local fps = math.floor(frames / accTime + 0.5)
		local pingMs = 0
		pcall(function()
			pingMs = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
		end)
		statsLbl.Text = string.format("FPS: %d   PING: %dms   VER: v1.3", fps, pingMs)
		accTime = 0
		frames = 0
	end
end)
