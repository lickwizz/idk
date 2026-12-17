-- pawnel_rebuilt.lua
-- Пересобранный Luau-скрипт под телефон и Delta для BloxStrike (loadstring)
-- Зависящие от сборки значения сведены в Config.Resolver и не заявлены как проверенные.

local PAWNEL_URL = "https://raw.githubusercontent.com/lickwizz/idktest/refs/heads/main/pawnel.lua"

local function buildMobileScript()
	return [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local function getExecApi(name)
	local env = (type(getgenv) == "function" and getgenv()) or getfenv()
	local fn = rawget(env, name)
	if fn == nil then
		fn = rawget(getfenv(), name)
	end
	return fn
end

local fnGetHui = getExecApi("gethui")
local fnHookMetamethod = getExecApi("hookmetamethod")
local fnGetNamecallMethod = getExecApi("getnamecallmethod")
local fnCheckCaller = getExecApi("checkcaller")
local fnGetGc = getExecApi("getgc")
local fnMouse1Click = getExecApi("mouse1click")
local drawingApi = getExecApi("Drawing")

-- Единственный блок зависящих от сборки значений/эвристик.
-- Статус: НЕ ПРОВЕРЕНО на текущей сборке BloxStrike.
local Config = {
	Resolver = {
		PlayersFolderPath = nil, -- Не проверено на сборке
		EnemyTeamAttribute = nil, -- Не проверено на сборке
		WeaponConfigModule = nil, -- Не проверено на сборке
		RecoilKeys = { "Recoil", "KickBack", "CameraShake", "Spread" }, -- Эвристика, не проверено
		AmmoKeys = { "Ammo", "CurrentAmmo", "Clip", "Magazine" }, -- Эвристика, не проверено
		ShootRemoteName = nil, -- Не проверено на сборке
	},
	Limits = {
		MaxEspTargets = 24,
		MaxWallshotDistance = 1000,
		MaxGcItems = 3000,
	},
}

local State = {
	MenuOpen = false,
	FpsBoost = false,
	EspEnabled = false,
	AimbotEnabled = false,
	SilentAimEnabled = false,
	ShowFov = true,
	FovRadius = 90,
	AimPart = "Head",
	TriggerbotEnabled = false,
	TriggerKey = Enum.KeyCode.T,
	TriggerHold = false,
	WallshotEnabled = false,
	NoRecoilEnabled = false,
	InfAmmoEnabled = false,
	ThirdPersonEnabled = false,
	ThirdPersonDistance = 8,
	SpinbotEnabled = false,
	SpinSpeed = 25,
	SpinYaw = 0,
	Unloaded = false,
}

local function isFinite(num)
	return type(num) == "number" and num == num and num > -math.huge and num < math.huge
end

local function isValidVec3(vec)
	return typeof(vec) == "Vector3"
		and isFinite(vec.X)
		and isFinite(vec.Y)
		and isFinite(vec.Z)
		and vec.Magnitude < 1e6
end

local function refreshCamera()
	if Workspace.CurrentCamera then
		Camera = Workspace.CurrentCamera
	end
end

local function getScreenCenter()
	refreshCamera()
	local vp = (Camera and Camera.ViewportSize) or Vector2.new(1280, 720)
	return Vector2.new(vp.X * 0.5, vp.Y * 0.5), vp
end

local function resolveGuiParent()
	if type(fnGetHui) == "function" then
		local ok, hui = pcall(fnGetHui)
		if ok and typeof(hui) == "Instance" then
			return hui
		end
	end
	local okCore = pcall(function()
		local probe = Instance.new("Folder")
		probe.Name = "DeltaUiProbe"
		probe.Parent = CoreGui
		probe:Destroy()
	end)
	if okCore then
		return CoreGui
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

-- FPS BOOST с полным откатом и подхватом новых объектов
local FpsBoost = {
	enabled = false,
	saved = {},
}

local function applyBoostToInstance(obj, targetMap)
	if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
		if targetMap[obj] == nil then
			targetMap[obj] = obj.Enabled
		end
		pcall(function()
			obj.Enabled = false
		end)
	elseif obj:IsA("Decal") or obj:IsA("Texture") then
		if targetMap[obj] == nil then
			targetMap[obj] = obj.Transparency
		end
		pcall(function()
			obj.Transparency = 1
		end)
	elseif obj:IsA("BasePart") then
		if targetMap[obj] == nil then
			targetMap[obj] = obj.CastShadow
		end
		pcall(function()
			obj.CastShadow = false
		end)
	end
end

local function captureAndApplyBoost()
	local saved = {
		quality = nil,
		globalShadows = Lighting.GlobalShadows,
		descendants = {},
	}

	pcall(function()
		saved.quality = settings().Rendering.QualityLevel
		settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
	end)

	pcall(function()
		Lighting.GlobalShadows = false
	end)

	for _, obj in ipairs(Workspace:GetDescendants()) do
		applyBoostToInstance(obj, saved.descendants)
	end

	if not FpsBoost.conn then
		FpsBoost.conn = Workspace.DescendantAdded:Connect(function(obj)
			if not FpsBoost.enabled or not FpsBoost.saved.descendants then
				return
			end
			applyBoostToInstance(obj, FpsBoost.saved.descendants)
		end)
	end

	FpsBoost.saved = saved
end

local function restoreBoost()
	if FpsBoost.conn then
		FpsBoost.conn:Disconnect()
		FpsBoost.conn = nil
	end

	local saved = FpsBoost.saved
	if not saved or not saved.descendants then
		return
	end

	if saved.quality ~= nil then
		pcall(function()
			settings().Rendering.QualityLevel = saved.quality
		end)
	end

	if saved.globalShadows ~= nil then
		pcall(function()
			Lighting.GlobalShadows = saved.globalShadows
		end)
	end

	for obj, prev in pairs(saved.descendants) do
		if obj and obj.Parent then
			pcall(function()
				if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
					obj.Enabled = prev
				elseif obj:IsA("Decal") or obj:IsA("Texture") then
					obj.Transparency = prev
				elseif obj:IsA("BasePart") then
					obj.CastShadow = prev
				end
			end)
		end
	end

	FpsBoost.saved = {}
end

function FpsBoost.set(state: boolean)
	FpsBoost.enabled = state
	if state then
		captureAndApplyBoost()
	else
		restoreBoost()
	end
end

-- Вспомогательные функции проверки целей
local function isEnemy(player)
	if not player or player == LocalPlayer then
		return false
	end
	if LocalPlayer.Team and player.Team then
		return player.Team ~= LocalPlayer.Team
	end
	return true
end

local function getAliveParts(player)
	local char = player and player.Character
	if not char then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	if not hum or hum.Health <= 0 or not root or not head then
		return nil, nil, nil
	end
	if not isValidVec3(root.Position) or not isValidVec3(head.Position) then
		return nil, nil, nil
	end
	return char, root, head
end

local function scanBuildHints()
	print("[SwAp/Rebuilt] --- Build Probe (unverified) ---")
	for _, entry in ipairs({
		{ "gethui", fnGetHui },
		{ "hookmetamethod", fnHookMetamethod },
		{ "getnamecallmethod", fnGetNamecallMethod },
		{ "checkcaller", fnCheckCaller },
		{ "getgc", fnGetGc },
		{ "mouse1click", fnMouse1Click },
		{ "Drawing", drawingApi },
	}) do
		print(string.format("[SwAp/Rebuilt] %-18s = %s", entry[1], type(entry[2])))
	end

	local remotes = {}
	for _, inst in ipairs(ReplicatedStorage:GetDescendants()) do
		if inst:IsA("RemoteEvent") or inst:IsA("RemoteFunction") then
			table.insert(remotes, inst:GetFullName())
			if #remotes >= 20 then
				break
			end
		end
	end
	print("[SwAp/Rebuilt] Remotes (" .. #remotes .. "): " .. table.concat(remotes, " | "))
end

-- ESP (Drawing при наличии)
local hasDrawing = (type(drawingApi) == "table" and type(drawingApi.new) == "function")
local espItems = {}

local function makeEspItem()
	if not hasDrawing then
		return nil
	end
	local okBox, box = pcall(drawingApi.new, "Square")
	local okText, text = pcall(drawingApi.new, "Text")
	if not okBox or not okText or not box or not text then
		return nil
	end
	pcall(function()
		box.Visible = false
		box.Thickness = 1.5
		box.Filled = false
		box.Color = Color3.fromRGB(255, 75, 75)

		text.Visible = false
		text.Size = 14
		text.Center = true
		text.Outline = true
		text.Color = Color3.fromRGB(255, 255, 255)
	end)
	return { box = box, text = text }
end

local function hideEspItem(item)
	if not item then
		return
	end
	pcall(function()
		if item.box then item.box.Visible = false end
		if item.text then item.text.Visible = false end
	end)
end

local function dropEspItem(item)
	if not item then
		return
	end
	pcall(function()
		if item.box then item.box:Remove() end
		if item.text then item.text:Remove() end
	end)
end

local function clearEsp()
	for _, item in pairs(espItems) do
		hideEspItem(item)
	end
end

local function teardownEsp()
	for plr, item in pairs(espItems) do
		dropEspItem(item)
		espItems[plr] = nil
	end
end

local function stepEsp()
	if not hasDrawing or not State.EspEnabled or State.Unloaded then
		clearEsp()
		return
	end
	refreshCamera()
	if not Camera then
		clearEsp()
		return
	end

	local enemies = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			table.insert(enemies, plr)
			if #enemies >= Config.Limits.MaxEspTargets then
				break
			end
		end
	end

	for plr, item in pairs(espItems) do
		if plr.Parent ~= Players or not State.EspEnabled then
			dropEspItem(item)
			espItems[plr] = nil
		end
	end

	for _, plr in ipairs(enemies) do
		espItems[plr] = espItems[plr] or makeEspItem()
		local item = espItems[plr]
		local _, root, head = getAliveParts(plr)
		if not item or not root or not head then
			hideEspItem(item)
		else
			local topPt, topVis = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
			local botPt, botVis = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
			if topVis and botVis and topPt.Z > 0 and botPt.Z > 0 then
				local h = math.max(8, math.abs(botPt.Y - topPt.Y))
				local w = math.max(6, h * 0.55)
				local cx = (topPt.X + botPt.X) * 0.5
				pcall(function()
					item.box.Size = Vector2.new(w, h)
					item.box.Position = Vector2.new(cx - w * 0.5, topPt.Y)
					item.box.Visible = true

					local dist = math.floor((root.Position - Camera.CFrame.Position).Magnitude)
					item.text.Text = string.format("%s [%dm]", plr.Name, dist)
					item.text.Position = Vector2.new(cx, topPt.Y - 16)
					item.text.Visible = true
				end)
			else
				hideEspItem(item)
			end
		end
	end
end

-- Мобильный ScreenGui с центрированным кругом FOV и кнопкой MENU вверху
local gui = Instance.new("ScreenGui")
gui.Name = "PawnelMobileRebuiltGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = resolveGuiParent()

local fovRing = Instance.new("Frame")
fovRing.Name = "FovRing"
fovRing.AnchorPoint = Vector2.new(0.5, 0.5)
fovRing.Position = UDim2.fromScale(0.5, 0.5)
fovRing.Size = UDim2.fromOffset(State.FovRadius * 2, State.FovRadius * 2)
fovRing.BackgroundTransparency = 1
fovRing.Visible = false
fovRing.Active = false
fovRing.Parent = gui

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovRing

local fovStroke = Instance.new("UIStroke")
fovStroke.Color = Color3.fromRGB(0, 230, 145)
fovStroke.Thickness = 1.6
fovStroke.Transparency = 0.15
fovStroke.Parent = fovRing

local function stepFov()
	if State.Unloaded then
		return
	end
	local active = State.ShowFov and State.FovRadius > 0 and (State.AimbotEnabled or State.SilentAimEnabled)
	fovRing.Visible = active
	if active then
		local diam = State.FovRadius * 2
		fovRing.Size = UDim2.fromOffset(diam, diam)
		fovRing.Position = UDim2.fromScale(0.5, 0.5)
	end
end

local function pickFovTarget()
	refreshCamera()
	if not Camera then
		return nil
	end
	local center = getScreenCenter()
	local bestDist = State.FovRadius
	local bestPart = nil

	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local char, _, head = getAliveParts(plr)
			if char and head then
				local part = (State.AimPart == "HumanoidRootPart" and char:FindFirstChild("HumanoidRootPart")) or head
				if part and part:IsA("BasePart") and isValidVec3(part.Position) then
					local pt, vis = Camera:WorldToViewportPoint(part.Position)
					if vis and pt.Z > 0 then
						local dist = (Vector2.new(pt.X, pt.Y) - center).Magnitude
						if dist <= bestDist then
							bestDist = dist
							bestPart = part
						end
					end
				end
			end
		end
	end

	return bestPart
end

-- Aimbot & Silent Aim
local silentTarget = nil
local touchDown = false

local function aimActive()
	if UserInputService.TouchEnabled then
		return touchDown or UserInputService:GetMouseButtonsPressed()[1] ~= nil
	end
	return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
end

local function stepAimbot()
	if not State.AimbotEnabled or State.Unloaded or not aimActive() then
		return
	end
	local target = pickFovTarget()
	if not target then
		return
	end
	refreshCamera()
	if not Camera then
		return
	end
	local cur = Camera.CFrame
	local goal = CFrame.lookAt(cur.Position, target.Position)
	Camera.CFrame = cur:Lerp(goal, 0.35)
end

local function stepSilentAim()
	if not State.SilentAimEnabled or State.Unloaded then
		silentTarget = nil
		return
	end
	silentTarget = pickFovTarget()
end

if type(fnHookMetamethod) == "function" and type(fnGetNamecallMethod) == "function" then
	pcall(function()
		local oldNamecall
		oldNamecall = fnHookMetamethod(game, "__namecall", function(self, ...)
			if State.Unloaded then
				return oldNamecall(self, ...)
			end
			local callerIsExec = (type(fnCheckCaller) == "function") and fnCheckCaller()
			local method = fnGetNamecallMethod()
			if not callerIsExec and (method == "FireServer" or method == "InvokeServer") then
				if State.SilentAimEnabled and silentTarget and isValidVec3(silentTarget.Position) then
					-- Не проверено на сборке: структура аргументов выстрела в BloxStrike.
					local args = { ... }
					local changed = false
					for i, v in ipairs(args) do
						if typeof(v) == "Vector3" then
							args[i] = silentTarget.Position
							changed = true
						end
					end
					if changed then
						return oldNamecall(self, unpack(args))
					end
				end
			end
			return oldNamecall(self, ...)
		end)
	end)
end

-- Triggerbot & Wallshot ray helper
local lastShotAt = 0

local function stepTriggerbot()
	if not State.TriggerbotEnabled or State.Unloaded then
		return
	end
	if not UserInputService.TouchEnabled and not State.TriggerHold then
		return
	end
	if os.clock() - lastShotAt < 0.09 then
		return
	end
	refreshCamera()
	if not Camera then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character }

	local res = Workspace:Raycast(Camera.CFrame.Position, Camera.CFrame.LookVector * 500, params)
	if res and res.Instance then
		local model = res.Instance:FindFirstAncestorOfClass("Model")
		local plr = model and Players:GetPlayerFromCharacter(model)
		if plr and isEnemy(plr) then
			lastShotAt = os.clock()
			if type(fnMouse1Click) == "function" then
				pcall(fnMouse1Click)
			end
		end
	end
end

local function buildWallshotRay(origin, targetPos)
	if not State.WallshotEnabled or State.Unloaded then
		return nil
	end
	if not isValidVec3(origin) or not isValidVec3(targetPos) then
		return nil
	end
	local delta = targetPos - origin
	local dist = delta.Magnitude
	if dist <= 0 or dist > Config.Limits.MaxWallshotDistance then
		return nil
	end
	return Ray.new(origin, delta.Unit * dist)
end

-- No Recoil & Inf Ammo (эвристика по GC; не проверено на сборке)
local function patchWeaponTables()
	if type(fnGetGc) ~= "function" or State.Unloaded then
		return
	end
	local ok, gcList = pcall(fnGetGc, true)
	if not ok or type(gcList) ~= "table" then
		return
	end
	local count = math.min(#gcList, Config.Limits.MaxGcItems)
	for i = 1, count do
		local tbl = gcList[i]
		if type(tbl) == "table" then
			if State.NoRecoilEnabled then
				for _, key in ipairs(Config.Resolver.RecoilKeys) do
					local val = rawget(tbl, key)
					if type(val) == "number" and val ~= 0 then
						pcall(rawset, tbl, key, 0)
					elseif typeof(val) == "Vector3" then
						pcall(rawset, tbl, key, Vector3.zero)
					end
				end
			end
			if State.InfAmmoEnabled then
				for _, key in ipairs(Config.Resolver.AmmoKeys) do
					local val = rawget(tbl, key)
					if type(val) == "number" and val >= 0 and val < 999 then
						pcall(rawset, tbl, key, 999)
					end
				end
			end
		end
	end
end

-- Third Person & Spinbot
local function stepThirdPerson()
	if State.Unloaded then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if State.ThirdPersonEnabled then
		pcall(function()
			LocalPlayer.CameraMode = Enum.CameraMode.Classic
		end)
		hum.CameraOffset = Vector3.new(0, 0, State.ThirdPersonDistance)
	else
		hum.CameraOffset = Vector3.zero
	end
end

local function stepSpinbot(dt)
	if not State.SpinbotEnabled or State.Unloaded then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return
	end
	hum.AutoRotate = false
	State.SpinYaw = (State.SpinYaw + State.SpinSpeed * dt * 10) % 360
	if isValidVec3(root.Position) then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(State.SpinYaw), 0)
	end
end

-- Панель управления
local menuBtn = Instance.new("TextButton")
menuBtn.Size = UDim2.fromOffset(78, 30)
menuBtn.Position = UDim2.fromOffset(220, 8)
menuBtn.BackgroundColor3 = Color3.fromRGB(28, 32, 40)
menuBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
menuBtn.Font = Enum.Font.Code
menuBtn.TextSize = 12
menuBtn.Text = "MENU"
menuBtn.Active = true
menuBtn.Draggable = true
menuBtn.Parent = gui

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(250, 320)
panel.Position = UDim2.fromOffset(220, 44)
panel.BackgroundColor3 = Color3.fromRGB(18, 20, 25)
panel.BorderSizePixel = 0
panel.Visible = State.MenuOpen
panel.Active = true
panel.Draggable = true
panel.Parent = gui

menuBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	panel.Visible = State.MenuOpen
end)

local header = Instance.new("TextLabel")
header.Size = UDim2.new(1, 0, 0, 28)
header.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
header.TextColor3 = Color3.fromRGB(240, 244, 248)
header.Text = "SwAp | BloxStrike"
header.Font = Enum.Font.Code
header.TextSize = 12
header.Parent = panel

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -10, 1, -34)
scroll.Position = UDim2.fromOffset(5, 31)
scroll.BackgroundTransparency = 1
scroll.CanvasSize = UDim2.fromOffset(0, 440)
scroll.ScrollBarThickness = 3
scroll.Parent = panel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4)
listLayout.Parent = scroll

local function makeToggle(label, getFn, setFn)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.Font = Enum.Font.Code
	btn.TextSize = 12
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Parent = scroll

	local function paint()
		local on = getFn()
		btn.Text = string.format("[%s] %s", on and "ON" or "OFF", label)
		btn.BackgroundColor3 = on and Color3.fromRGB(34, 105, 68) or Color3.fromRGB(42, 46, 56)
	end

	paint()
	btn.MouseButton1Click:Connect(function()
		setFn(not getFn())
		paint()
	end)
end

local probeBtn = Instance.new("TextButton")
probeBtn.Size = UDim2.new(1, 0, 0, 28)
probeBtn.Font = Enum.Font.Code
probeBtn.TextSize = 12
probeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
probeBtn.BackgroundColor3 = Color3.fromRGB(54, 68, 104)
probeBtn.Text = "[RUN] Scan Hints"
probeBtn.Parent = scroll
probeBtn.MouseButton1Click:Connect(scanBuildHints)

makeToggle("FPS Boost", function() return State.FpsBoost end, function(v)
	State.FpsBoost = v
	FpsBoost.set(v)
end)
makeToggle("ESP", function() return State.EspEnabled end, function(v)
	State.EspEnabled = v
	if not v then clearEsp() end
end)
makeToggle("Aimbot", function() return State.AimbotEnabled end, function(v) State.AimbotEnabled = v end)
makeToggle("Silent Aim", function() return State.SilentAimEnabled end, function(v) State.SilentAimEnabled = v end)
makeToggle("Show FOV", function() return State.ShowFov end, function(v) State.ShowFov = v end)
makeToggle("Triggerbot", function() return State.TriggerbotEnabled end, function(v) State.TriggerbotEnabled = v end)
makeToggle("Wallshot Ray", function() return State.WallshotEnabled end, function(v) State.WallshotEnabled = v end)
makeToggle("No Recoil (GC)", function() return State.NoRecoilEnabled end, function(v)
	State.NoRecoilEnabled = v
	if v then patchWeaponTables() end
end)
makeToggle("Inf Ammo (GC)", function() return State.InfAmmoEnabled end, function(v)
	State.InfAmmoEnabled = v
	if v then patchWeaponTables() end
end)
makeToggle("Third Person", function() return State.ThirdPersonEnabled end, function(v)
	State.ThirdPersonEnabled = v
	stepThirdPerson()
end)
makeToggle("Spinbot", function() return State.SpinbotEnabled end, function(v)
	State.SpinbotEnabled = v
	if not v then
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then hum.AutoRotate = true end
	end
end)

local conns = {}

local function cleanup()
	if State.Unloaded then
		return
	end
	State.Unloaded = true
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)

	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum.CameraOffset = Vector3.zero
			hum.AutoRotate = true
		end)
	end
	if FpsBoost.enabled then
		FpsBoost.set(false)
	end
	teardownEsp()
	if gui then
		pcall(function() gui:Destroy() end)
	end
end

table.insert(conns, UserInputService.TouchStarted:Connect(function(_, processed)
	if not processed then
		touchDown = true
	end
end))

table.insert(conns, UserInputService.TouchEnded:Connect(function()
	touchDown = false
end))

table.insert(conns, UserInputService.InputBegan:Connect(function(input, processed)
	if State.Unloaded then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift then
		State.MenuOpen = not State.MenuOpen
		panel.Visible = State.MenuOpen
	elseif not processed and input.KeyCode == State.TriggerKey then
		State.TriggerHold = true
	end
end))

table.insert(conns, UserInputService.InputEnded:Connect(function(input)
	if State.Unloaded then
		return
	end
	if input.KeyCode == State.TriggerKey then
		State.TriggerHold = false
	end
end))

table.insert(conns, LocalPlayer.AncestryChanged:Connect(function(_, parent)
	if not parent then
		cleanup()
	end
end))

table.insert(conns, RunService.RenderStepped:Connect(function(dt)
	if State.Unloaded or not LocalPlayer or LocalPlayer.Parent ~= Players then
		return
	end
	stepFov()
	stepEsp()
	stepSilentAim()
	stepAimbot()
	stepTriggerbot()
	stepThirdPerson()
	stepSpinbot(dt)
	if State.NoRecoilEnabled or State.InfAmmoEnabled then
		patchWeaponTables()
	end
end))
]==]
end

local okHttp, rawBody = pcall(function()
	return game:HttpGet(PAWNEL_URL)
end)

local code = (okHttp and type(rawBody) == "string" and #rawBody > 0)
	and rawBody
	or buildMobileScript()

local chunk, loadErr = loadstring(code, "@pawnel_rebuilt")
assert(type(chunk) == "function", "[SwAp/Delta] loadstring error: " .. tostring(loadErr))
return chunk()
