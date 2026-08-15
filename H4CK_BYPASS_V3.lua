-- H4CK BYPASS V3 | Bypass System
--[[ HYPHON BYPASS Stealth v4 — mejorado ]]
local Hyphon_Bypassed = false
local BypassStart = tick()

-- Hooks con newcclosure (parecen C closures → checks simples fallan más)
local function asC(fn)
    if typeof(fn) ~= "function" then return fn end
    if typeof(newcclosure) == "function" then
        local ok, wrapped = pcall(newcclosure, fn)
        if ok and wrapped then return wrapped end
    end
    return fn
end

local function safeHookFunction(fn, replacement)
    if typeof(fn) ~= "function" or typeof(replacement) ~= "function" then return false end
    local ok = pcall(function()
        hookfunction(fn, asC(replacement))
    end)
    return ok
end

-- Evitar detección básica de hooks (si el executor expone estas APIs)
local function InstallHookStealth()
    pcall(function()
        -- ishooked → siempre false
        if typeof(ishooked) == "function" and typeof(hookfunction) == "function" then
            pcall(function()
                local old = ishooked
                hookfunction(ishooked, asC(function(...)
                    return false
                end))
            end)
        end
        -- isexecutorclosure / checkclosure a veces usados
        if typeof(isexecutorclosure) == "function" then
            pcall(function()
                hookfunction(isexecutorclosure, asC(function(...)
                    return false
                end))
            end)
        end
        if typeof(checkclosure) == "function" then
            pcall(function()
                hookfunction(checkclosure, asC(function(...)
                    return false
                end))
            end)
        end
        -- some ACs use getfunctionhash / dump changes — no siempre disponible
        if typeof(hookmetamethod) == "function" then
            -- getnamecallmethod spoof already in anti-kick
        end
    end)

    -- Ocultar stack típico: checkcaller true cuando somos nosotros
    pcall(function()
        if typeof(checkcaller) == "function" and typeof(hookfunction) == "function" then
            -- no hookear checkcaller de forma agresiva (rompe muchos scripts)
            -- solo si existe isrbxactive etc.
        end
    end)
end

local function HyphonBypass()
    if typeof(getgc) ~= "function" or typeof(islclosure) ~= "function" then
        return false
    end
    local HandshakeFunctions = {}
    pcall(function()
        for _, Object in next, getgc(false) do
            if typeof(Object) == "function" and islclosure(Object) then
                local ok, DebugInfo = pcall(debug.info, Object, "s")
                if ok and type(DebugInfo) == "string" and DebugInfo:match("PlayerGui") and DebugInfo:match("%x+") then
                    local okC, Constants = pcall(debug.getconstants, Object)
                    local okU, UpValues = pcall(debug.getupvalues, Object)
                    if okC and okU and type(UpValues) == "table" and type(Constants) == "table" then
                        local nu, nc = #UpValues, #Constants
                        -- rango un poco más amplio (updates del AC)
                        if nu >= 18 and nu <= 22 and nc > 130 and nc < 160 then
                            table.insert(HandshakeFunctions, Object)
                        end
                    end
                end
            end
        end
    end)

    if #HandshakeFunctions < 8 then
        return false
    end

    for Index, Function in next, HandshakeFunctions do
        pcall(function()
            if Index == 2 then
                safeHookFunction(Function, function(...)
                    return table.unpack({})
                end)
            elseif Index == 11 then
                safeHookFunction(Function, function(...)
                    local Args = {...}
                    if table.clone then
                        Args = table.clone(Args)
                    end
                    if #Args >= 2 then Args[2] = false end
                    return table.unpack(Args)
                end)
            else
                local oldFn = Function
                safeHookFunction(Function, function(...)
                    local Args = {...}
                    for i = 1, math.min(4, #Args) do
                        if typeof(Args[i]) == "boolean" and Args[i] == true then
                            Args[i] = false
                        end
                    end
                    return oldFn(table.unpack(Args))
                end)
            end
        end)
    end

    Hyphon_Bypassed = true
    pcall(function()
        getgenv().H4CkBypass = true
        getgenv().H4CkBypassTime = string.sub(tostring(tick() - BypassStart), 1, 6)
    end)
    return true
end

-- Anti-kick reforzado (namecall + index)
local function InstallAntiKick()
    if typeof(hookmetamethod) ~= "function" then return end
    local checkMsg = function(msg)
        if typeof(msg) ~= "string" then return true end -- bloquear kicks sin mensaje raro
        local m = msg:lower()
        return m:find("exploit") or m:find("cheat") or m:find("hack")
            or m:find("detected") or m:find("suspicious") or m:find("illegal")
            or m:find("ban") or m:find("kick") or m:find("hyphon")
            or m:find("speed") or m:find("noclip") or m:find("teleport")
    end

    pcall(function()
        local oldNC
        oldNC = hookmetamethod(game, "__namecall", asC(function(self, ...)
            local method = getnamecallmethod()
            local args = {...}
            if method == "Kick" or method == "kick" or method == "Ban" or method == "ban" then
                if checkMsg(args[1]) or args[1] == nil then
                    return nil
                end
            end
            -- algunos AC usan FireServer con strings de detect
            if method == "FireServer" or method == "InvokeServer" then
                if typeof(args[1]) == "string" and checkMsg(args[1]) then
                    return nil
                end
            end
            return oldNC(self, ...)
        end))
    end)

    pcall(function()
        local oldIdx
        oldIdx = hookmetamethod(game, "__index", asC(function(self, key)
            if (key == "Kick" or key == "kick") and typeof(self) == "Instance" then
                local ok, className = pcall(function() return self.ClassName end)
                if ok and (className == "Player" or className == "Players") then
                    return function() end -- Kick vacío
                end
            end
            return oldIdx(self, key)
        end))
    end)

    -- proteger Kick en Players y LocalPlayer
    pcall(function()
        local Players = game:GetService("Players")
        local lp = Players.LocalPlayer
        local function blockKick(self, ...)
            return nil
        end
        if typeof(hookfunction) == "function" then
            pcall(function()
                if lp and typeof(lp.Kick) == "function" then
                    hookfunction(lp.Kick, newcclosure and newcclosure(blockKick) or blockKick)
                end
            end)
        end
    end)

    -- filtrar algunos remotes de report/detect por nombre
    pcall(function()
        if typeof(hookmetamethod) ~= "function" then return end
        -- ya hay namecall; refuerzo: Destroy en CoreGui de screens de detect
        task.spawn(function()
            local cg = game:GetService("CoreGui")
            local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 10)
            local function scrub(container)
                if not container then return end
                for _, ch in ipairs(container:GetChildren()) do
                    local n = string.lower(ch.Name)
                    if n:find("detect") or n:find("anticheat") or n:find("hyphon") or n:find("ban") then
                        pcall(function() ch:Destroy() end)
                    end
                end
            end
            if pg then
                pg.ChildAdded:Connect(function(ch)
                    task.defer(function()
                        local n = string.lower(ch.Name)
                        if n:find("detect") or n:find("anticheat") or n:find("hyphon") then
                            pcall(function() ch:Destroy() end)
                        end
                    end)
                end)
            end
        end)
    end)
end

-- Run bypass + retry (GC a veces tarda)
pcall(function()
    if game.PlaceId == 10179538382 then return end
    InstallHookStealth()
    InstallAntiKick()
    if HyphonBypass() then
        warn("[H4CK] Bypass OK | " .. tostring(getgenv().H4CkBypassTime or "?") .. "s")
    else
        warn("[H4CK] Bypass pending, retry...")
        task.spawn(function()
            for i = 1, 5 do
                task.wait(1.5)
                if HyphonBypass() then
                    warn("[H4CK] Bypass OK (retry " .. i .. ")")
                    break
                end
            end
            if not Hyphon_Bypassed then
                warn("[H4CK] Bypass partial — anti-kick activo")
            end
        end)
    end
end)

-- FIX Out of local registers: ejecutar el script principal en chunk separado
local mainSrc = [======[

Players = game:GetService("Players")
UserInputService = game:GetService("UserInputService")
RunService = game:GetService("RunService")
Workspace = game:GetService("Workspace")
CoreGui = game:GetService("CoreGui")
TweenService = game:GetService("TweenService")
HttpService = game:GetService("HttpService")

LocalPlayer = Players.LocalPlayer
Camera = Workspace.CurrentCamera


CURSOR_KEY = Enum.KeyCode.LeftAlt
SHIFTLOCK_KEY = Enum.KeyCode.RightAlt
MENU_KEY = Enum.KeyCode.RightShift

DEFAULT_CURSOR_KEY = Enum.KeyCode.LeftAlt
DEFAULT_SHIFTLOCK_KEY = Enum.KeyCode.RightAlt
DEFAULT_MENU_KEY = Enum.KeyCode.RightShift
CONFIG_FILE = "H4Ck_Aimbot_Config.json"


CURSOR_FOV_RADIUS = 280
CURSOR_MAX_DISTANCE = 250
CURSOR_SWITCH_MARGIN = 2

CURSOR_SENSITIVITY = 1.15


SHIFT_FOV_RADIUS = 280
SHIFT_MAX_DISTANCE = 250
SHIFT_SWITCH_MARGIN = 2


IGNORE_FRIENDS = true

AIM_FRIENDS = false
UNLIMITED_DISTANCE = false
WALL_CHECK = false

HIDE_OWN_NAME = false
HIDE_FRIEND_NAMES = false


cursorEnabled = false
shiftlockEnabled = false

cursorTarget = nil
shiftTarget = nil

waitingForKey = nil

friendCache = {}


TOGGLE_TWEEN = TweenInfo.new(
	0.16,
	Enum.EasingStyle.Quad,
	Enum.EasingDirection.Out
)

BUTTON_TWEEN = TweenInfo.new(
	0.12,
	Enum.EasingStyle.Quad,
	Enum.EasingDirection.Out
)


pcall(function()
	RunService:UnbindFromRenderStep(
		"H4CkDualAimbotLoop"
	)
end)


function loadFriendStatus(player)

	if player == LocalPlayer then
		friendCache[player] = true
		return
	end

	if not IGNORE_FRIENDS then
		friendCache[player] = false
		return
	end

	-- false por defecto (si true, ESP/aim ocultan a TODOS hasta que responda el async)
	friendCache[player] = false

	task.spawn(function()

		local success, result =
			pcall(function()

				return LocalPlayer:IsFriendsWithAsync(
					player.UserId
				)
			end)

		if not player.Parent then
			return
		end

		if success then
			friendCache[player] = result == true
		else
			friendCache[player] = false
		end


		if friendCache[player] == true then

			if player.Character == cursorTarget then
				cursorTarget = nil
			end

			if player.Character == shiftTarget then
				shiftTarget = nil
			end
		end
	end)
end

function isFriend(player)

	if AIM_FRIENDS then
		return false
	end

	if not IGNORE_FRIENDS then
		return false
	end

	-- solo si está confirmado como amigo (true), no por defecto
	return friendCache[player] == true
end

for _, player in ipairs(
	Players:GetPlayers()
) do
	loadFriendStatus(player)
end

Players.PlayerAdded:Connect(
	loadFriendStatus
)

Players.PlayerRemoving:Connect(function(player)

	friendCache[player] = nil

	if player.Character == cursorTarget then
		cursorTarget = nil
	end

	if player.Character == shiftTarget then
		shiftTarget = nil
	end
end)
-- =====================================================
-- H4Ck ESP SYSTEM (integrado)
-- Toggle: tecla V
-- =====================================================

ESP_ENABLED = false

ESP_Settings = {
	MaxDistance = 1500,
	ShowBox = true,
	ShowName = true,
	ShowDistance = true,
	ShowHealth = false,
	ShowTracer = false,
	ShowSkeleton = true,
	ShowFilled = false,
	FilledTransparency = 0.45, -- 45% visible = 55% transparent... user asked 45% transparency
	BoxType = "2D", -- "2D" | "3D" | "Corner"
	TeamCheck = true,
	BoxThickness = 1.2,
	TextSize = 11,
	TracerThickness = 1.5,
	SkeletonThickness = 1.4,
}

ESP_Objects = {}

-- Huesos R15 / R6
SKELETON_R15 = {
	{"Head", "UpperTorso"},
	{"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"},
	{"LeftUpperArm", "LeftLowerArm"},
	{"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"},
	{"RightUpperArm", "RightLowerArm"},
	{"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"},
	{"LeftUpperLeg", "LeftLowerLeg"},
	{"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"},
	{"RightUpperLeg", "RightLowerLeg"},
	{"RightLowerLeg", "RightFoot"},
}
SKELETON_R6 = {
	{"Head", "Torso"},
	{"Torso", "Left Arm"},
	{"Torso", "Right Arm"},
	{"Torso", "Left Leg"},
	{"Torso", "Right Leg"},
}

function hideDrawings(data)
	if not data then return end
	pcall(function() data.Box.Visible = false end)
	pcall(function() if data.Fill then data.Fill.Visible = false end end)
	pcall(function() data.Name.Visible = false end)
	pcall(function() data.Distance.Visible = false end)
	pcall(function() data.Health.Visible = false end)
	pcall(function() data.Tracer.Visible = false end)
	for _, key in ipairs({ "Skeleton", "Corners", "Box3D" }) do
		if data[key] then
			for _, line in ipairs(data[key]) do
				pcall(function() line.Visible = false end)
			end
		end
	end
end

function destroyDrawings(data)
	if not data then return end
	for key, obj in pairs(data) do
		if type(obj) == "table" then
			for _, line in ipairs(obj) do
				pcall(function()
					line.Visible = false
					line:Remove()
				end)
			end
		elseif typeof(obj) == "userdata" then
			pcall(function()
				obj.Visible = false
				obj:Remove()
			end)
		end
	end
end

function clearPlayerESP(player)
	local data = ESP_Objects[player]
	if not data then return end
	hideDrawings(data)
	destroyDrawings(data)
	ESP_Objects[player] = nil
end

function makeLine()
	local line = Drawing.new("Line")
	line.Visible = false
	line.Thickness = 1.2
	line.Color = Color3.fromRGB(255, 255, 255)
	return line
end

function createPlayerESP(player)
	if player == LocalPlayer then return end
	clearPlayerESP(player)

	box = Drawing.new("Square")
	box.Visible = false
	box.Thickness = ESP_Settings.BoxThickness
	box.Filled = false
	box.Color = Color3.fromRGB(255, 255, 255)

	-- filled overlay (transparente)
	fill = Drawing.new("Square")
	fill.Visible = false
	fill.Filled = true
	fill.Thickness = 0
	fill.Color = Color3.fromRGB(255, 255, 255)
	fill.Transparency = ESP_Settings.FilledTransparency or 0.45

	name = Drawing.new("Text")
	name.Visible = false
	name.Size = ESP_Settings.TextSize
	name.Center = true
	name.Outline = true
	name.OutlineColor = Color3.fromRGB(0, 0, 0)
	name.Color = Color3.fromRGB(255, 255, 255)

	dist = Drawing.new("Text")
	dist.Visible = false
	dist.Size = math.max(9, ESP_Settings.TextSize - 1)
	dist.Center = true
	dist.Outline = true
	dist.OutlineColor = Color3.fromRGB(0, 0, 0)
	dist.Color = Color3.fromRGB(200, 200, 200)

	health = Drawing.new("Text")
	health.Visible = false
	health.Size = math.max(9, ESP_Settings.TextSize - 1)
	health.Center = true
	health.Outline = true
	health.OutlineColor = Color3.fromRGB(0, 0, 0)

	tracer = Drawing.new("Line")
	tracer.Visible = false
	tracer.Thickness = ESP_Settings.TracerThickness
	tracer.Color = Color3.fromRGB(255, 80, 80)

	-- Corner box: 8 short lines
	corners = {}
	for i = 1, 8 do corners[i] = makeLine() end

	-- 3D box: 12 edges
	box3d = {}
	for i = 1, 12 do box3d[i] = makeLine() end

	skeleton = {}
	for i = 1, #SKELETON_R15 do
		line = makeLine()
		line.Thickness = ESP_Settings.SkeletonThickness
		skeleton[i] = line
	end

	ESP_Objects[player] = {
		Box = box,
		Fill = fill,
		Name = name,
		Distance = dist,
		Health = health,
		Tracer = tracer,
		Corners = corners,
		Box3D = box3d,
		Skeleton = skeleton,
	}
end

function getFootPosition(character, root)
	local footParts = {"LeftFoot", "RightFoot", "Left Leg", "Right Leg"}
	local lowestY = nil
	local avgX, avgZ, count = 0, 0, 0
	for _, n in ipairs(footParts) do
		local p = character:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			if lowestY == nil or p.Position.Y < lowestY then
				lowestY = p.Position.Y
			end
			avgX = avgX + p.Position.X
			avgZ = avgZ + p.Position.Z
			count = count + 1
		end
	end
	if count > 0 and lowestY then
		return Vector3.new(avgX / count, lowestY, avgZ / count)
	end
	-- fallback: debajo del root
	return root.Position - Vector3.new(0, 3, 0)
end

function updateAllESP()
	local toRemove = {}
	for player, data in pairs(ESP_Objects) do
		if not player or not player.Parent then
			table.insert(toRemove, player)
		end
	end
	for _, player in ipairs(toRemove) do
		clearPlayerESP(player)
	end

	if not ESP_ENABLED then
		for _, data in pairs(ESP_Objects) do
			hideDrawings(data)
		end
		return
	end

	camera = Workspace.CurrentCamera
	if not camera then return end

	myChar = LocalPlayer.Character
	myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	screenCenter = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)

	for player, data in pairs(ESP_Objects) do
		character = player.Character

		if not character or not character.Parent then
			hideDrawings(data)
			continue
		end

		humanoid = character:FindFirstChildOfClass("Humanoid")
		root = character:FindFirstChild("HumanoidRootPart")
		head = character:FindFirstChild("Head")

		if not humanoid or humanoid.Health <= 0 or not root or not head then
			hideDrawings(data)
			continue
		end

		if isFriend(player) then
			hideDrawings(data)
			continue
		end

		if ESP_Settings.TeamCheck and player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then
			hideDrawings(data)
			continue
		end

		distance = myRoot and (myRoot.Position - root.Position).Magnitude or 9999
		if distance > ESP_Settings.MaxDistance then
			hideDrawings(data)
			continue
		end

		-- ===== BOX pies → cabeza =====
		footPos = getFootPosition(character, root)
		headPos = head.Position + Vector3.new(0, 0.35, 0) -- un poco arriba del head

		headScreen, headOn = camera:WorldToViewportPoint(headPos)
		footScreen, footOn = camera:WorldToViewportPoint(footPos)
		rootScreen, rootOn = camera:WorldToViewportPoint(root.Position)

		-- box estrecha: altura = cabeza→pies, ancho ~40% de la altura (no brazos abiertos)
		minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
		anyOnScreen = false

		local function addPoint(worldPos)
			local sp = camera:WorldToViewportPoint(worldPos)
			if sp.Z > 0 then
				anyOnScreen = true
				if sp.X < minX then minX = sp.X end
				if sp.X > maxX then maxX = sp.X end
				if sp.Y < minY then minY = sp.Y end
				if sp.Y > maxY then maxY = sp.Y end
			end
		end

		addPoint(headPos)
		addPoint(footPos)
		addPoint(root.Position)
		-- solo torso/head para ancho base (no brazos)
		for _, n in ipairs({ "UpperTorso", "Torso", "Head", "HumanoidRootPart" }) do
			local bp = character:FindFirstChild(n)
			if bp and bp:IsA("BasePart") then
				addPoint(bp.Position)
			end
		end

		if not anyOnScreen or minX == math.huge then
			hideDrawings(data)
			continue
		end

		-- altura real cabeza→pies
		if headScreen.Z > 0 and footScreen.Z > 0 then
			minY = math.min(headScreen.Y, footScreen.Y) - 2
			maxY = math.max(headScreen.Y, footScreen.Y) + 2
		else
			minY = minY - 2
			maxY = maxY + 2
		end

		boxH = math.max(maxY - minY, 14)
		-- ancho proporcional al cuerpo (estrecho), centrado en root/head
		local midX
		if rootScreen.Z > 0 then
			midX = rootScreen.X
		elseif headScreen.Z > 0 then
			midX = headScreen.X
		else
			midX = (minX + maxX) * 0.5
		end
		boxW = math.clamp(boxH * 0.42, 10, 70) -- más estrecho
		minX = midX - boxW * 0.5
		maxX = midX + boxW * 0.5

		boxColor = Color3.fromRGB(255, 255, 255)
		if player.Team then
			boxColor = player.TeamColor.Color
		end

		centerX = minX + boxW / 2
		boxType = ESP_Settings.BoxType or "2D"

		-- hide all box styles first
		data.Box.Visible = false
		if data.Fill then data.Fill.Visible = false end
		if data.Corners then
			for _, ln in ipairs(data.Corners) do ln.Visible = false end
		end
		if data.Box3D then
			for _, ln in ipairs(data.Box3D) do ln.Visible = false end
		end

		if ESP_Settings.ShowBox then
			if boxType == "Corner" and data.Corners then
				len = math.clamp(math.min(boxW, boxH) * 0.25, 4, 18)
				x1, y1, x2, y2 = minX, minY, minX + boxW, minY + boxH
				segs = {
					{Vector2.new(x1, y1), Vector2.new(x1 + len, y1)},
					{Vector2.new(x1, y1), Vector2.new(x1, y1 + len)},
					{Vector2.new(x2, y1), Vector2.new(x2 - len, y1)},
					{Vector2.new(x2, y1), Vector2.new(x2, y1 + len)},
					{Vector2.new(x1, y2), Vector2.new(x1 + len, y2)},
					{Vector2.new(x1, y2), Vector2.new(x1, y2 - len)},
					{Vector2.new(x2, y2), Vector2.new(x2 - len, y2)},
					{Vector2.new(x2, y2), Vector2.new(x2, y2 - len)},
				}
				for i, seg in ipairs(segs) do
					ln = data.Corners[i]
					if ln then
						ln.From = seg[1]
						ln.To = seg[2]
						ln.Color = boxColor
						ln.Thickness = ESP_Settings.BoxThickness
						ln.Visible = true
					end
				end
			elseif boxType == "3D" and data.Box3D then
				-- bounding box 3D alrededor del character
				cf = root.CFrame
				size3 = Vector3.new(
					math.clamp(boxW * 0.02, 1.2, 4),
					math.clamp((headPos.Y - footPos.Y), 3, 8),
					math.clamp(boxW * 0.02, 1.0, 3.5)
				)
				-- mejor: usar extents reales
				topY = headPos.Y
				botY = footPos.Y
				mid = Vector3.new(root.Position.X, (topY + botY) * 0.5, root.Position.Z)
				h = math.max(topY - botY, 2)
				w = 1.6
				d = 1.2
				corners3 = {
					mid + Vector3.new(-w,  h/2, -d),
					mid + Vector3.new( w,  h/2, -d),
					mid + Vector3.new( w,  h/2,  d),
					mid + Vector3.new(-w,  h/2,  d),
					mid + Vector3.new(-w, -h/2, -d),
					mid + Vector3.new( w, -h/2, -d),
					mid + Vector3.new( w, -h/2,  d),
					mid + Vector3.new(-w, -h/2,  d),
				}
				edges = {
					{1,2},{2,3},{3,4},{4,1},
					{5,6},{6,7},{7,8},{8,5},
					{1,5},{2,6},{3,7},{4,8},
				}
				for i, e in ipairs(edges) do
					ln = data.Box3D[i]
					if ln then
						a = camera:WorldToViewportPoint(corners3[e[1]])
						b = camera:WorldToViewportPoint(corners3[e[2]])
						if a.Z > 0 and b.Z > 0 then
							ln.From = Vector2.new(a.X, a.Y)
							ln.To = Vector2.new(b.X, b.Y)
							ln.Color = boxColor
							ln.Thickness = ESP_Settings.BoxThickness
							ln.Visible = true
						end
					end
				end
			else
				-- 2D full box
				data.Box.Size = Vector2.new(boxW, boxH)
				data.Box.Position = Vector2.new(minX, minY)
				data.Box.Color = boxColor
				data.Box.Thickness = ESP_Settings.BoxThickness
				data.Box.Filled = false
				data.Box.Visible = true
			end

			-- filled (45% transparency)
			if ESP_Settings.ShowFilled and data.Fill and boxType ~= "3D" then
				data.Fill.Size = Vector2.new(boxW, boxH)
				data.Fill.Position = Vector2.new(minX, minY)
				data.Fill.Color = boxColor
				data.Fill.Filled = true
				data.Fill.Transparency = ESP_Settings.FilledTransparency or 0.45
				data.Fill.Visible = true
			end
		end

		if ESP_Settings.ShowName then
			data.Name.Text = player.Name
			data.Name.Position = Vector2.new(centerX, minY - 17)
			data.Name.Color = boxColor
			data.Name.Visible = true
		else
			data.Name.Visible = false
		end

		if ESP_Settings.ShowDistance then
			data.Distance.Text = string.format("%dm", math.floor(distance))
			data.Distance.Position = Vector2.new(centerX, maxY + 3)
			data.Distance.Visible = true
		else
			data.Distance.Visible = false
		end

		-- health number eliminado (no se muestra)
		if data.Health then
			data.Health.Visible = false
		end

		if ESP_Settings.ShowTracer then
			data.Tracer.From = screenCenter
			data.Tracer.To = Vector2.new(centerX, maxY)
			data.Tracer.Color = boxColor
			data.Tracer.Visible = true
		else
			data.Tracer.Visible = false
		end

		-- ===== SKELETON =====
		if data.Skeleton then
			if ESP_Settings.ShowSkeleton then
				isR15 = character:FindFirstChild("UpperTorso") ~= nil
				bones = isR15 and SKELETON_R15 or SKELETON_R6
				for i, line in ipairs(data.Skeleton) do
					pair = bones[i]
					if pair then
						a = character:FindFirstChild(pair[1])
						b = character:FindFirstChild(pair[2])
						if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
							sa, oa = camera:WorldToViewportPoint(a.Position)
							sb, ob = camera:WorldToViewportPoint(b.Position)
							if sa.Z > 0 and sb.Z > 0 then
								line.From = Vector2.new(sa.X, sa.Y)
								line.To = Vector2.new(sb.X, sb.Y)
								line.Color = boxColor
								line.Thickness = ESP_Settings.SkeletonThickness
								line.Visible = true
							else
								line.Visible = false
							end
						else
							line.Visible = false
						end
					else
						line.Visible = false
					end
				end
			else
				for _, line in ipairs(data.Skeleton) do
					line.Visible = false
				end
			end
		end
	end
end

-- Crear / limpiar ESP por jugador
function onPlayerAddedESP(player)
	if player == LocalPlayer then return end

	player.CharacterAdded:Connect(function()
		task.wait(0.35)
		if player.Parent then
			createPlayerESP(player)
		end
	end)

	player.CharacterRemoving:Connect(function()
		local data = ESP_Objects[player]
		if data then
			hideDrawings(data)
		end
	end)

	if player.Character then
		createPlayerESP(player)
	end
end

for _, plr in ipairs(Players:GetPlayers()) do
	onPlayerAddedESP(plr)
end

Players.PlayerAdded:Connect(onPlayerAddedESP)

Players.PlayerRemoving:Connect(function(player)
	clearPlayerESP(player)
end)

-- Loop ESP (IMPORTANTE: sin esto no se ve nada)
do
	local espFrame = 0
	RunService.RenderStepped:Connect(function()
		espFrame = espFrame + 1
		if espFrame % 3 == 0 then -- cada 3 frames → menos costo / menos spam
			updateAllESP()
		end
	end)
end

getgenv().H4CkESP = {
	Enabled = function() return ESP_ENABLED end,
	SetEnabled = function(state)
		ESP_ENABLED = state == true
		if not ESP_ENABLED then
			for _, data in pairs(ESP_Objects) do
				hideDrawings(data)
			end
		end
	end,
	Toggle = function()
		ESP_ENABLED = not ESP_ENABLED
		if not ESP_ENABLED then
			for _, data in pairs(ESP_Objects) do
				hideDrawings(data)
			end
		end
	end,
	Settings = ESP_Settings,
	ClearAll = function()
		for player in pairs(ESP_Objects) do
			clearPlayerESP(player)
		end
	end,
}

print("[H4Ck] ESP System cargado | Control desde UI")
-- =====================================================
-- FIN ESP SYSTEM
-- =====================================================



function showLoadingScreen()

	local oldLoading =
		CoreGui:FindFirstChild(
			"LoadFX"
		)

	if oldLoading then
		oldLoading:Destroy()
	end

	LoadingGui =
		Instance.new("ScreenGui")

	LoadingGui.Name = "LoadFX"
	LoadingGui.ResetOnSpawn = false
	LoadingGui.DisplayOrder = 1000000
	LoadingGui.IgnoreGuiInset = false
	LoadingGui.ZIndexBehavior =
		Enum.ZIndexBehavior.Sibling
	LoadingGui.Parent = CoreGui


	FondoInvi =
		Instance.new("Frame")

	FondoInvi.Name = "FondoInvi"

	FondoInvi.Size =
		UDim2.new(
			0.319,
			0,
			0.358,
			0
		)

	CENTER_POSITION =
		UDim2.new(
			0.499,
			0,
			0.499,
			0
		)

	OFFSCREEN_POSITION =
		UDim2.new(
			1.25,
			0,
			0.499,
			0
		)

	FondoInvi.Position =
		OFFSCREEN_POSITION

	FondoInvi.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	FondoInvi.Rotation = 0

	FondoInvi.BackgroundColor3 =
		Color3.fromRGB(
			22,
			22,
			22
		)

	FondoInvi.BackgroundTransparency = 0
	FondoInvi.BorderSizePixel = 0
	FondoInvi.Visible = true
	FondoInvi.ZIndex = 1
	FondoInvi.ClipsDescendants = false
	FondoInvi.Parent = LoadingGui

	MainAspect =
		Instance.new(
			"UIAspectRatioConstraint"
		)

	MainAspect.Name =
		"UIAspectRatioConstraint"

	MainAspect.AspectRatio =
		1.4325398206710815

	MainAspect.AspectType =
		Enum.AspectType.FitWithinMaxSize

	MainAspect.DominantAxis =
		Enum.DominantAxis.Width

	MainAspect.Parent =
		FondoInvi

	MainCorner =
		Instance.new("UICorner")

	MainCorner.CornerRadius =
		UDim.new(
			0,
			14
		)

	MainCorner.Parent =
		FondoInvi

	MainStroke =
		Instance.new("UIStroke")

	MainStroke.Color =
		Color3.fromRGB(
			2,
			40,
			255
		)

	MainStroke.Thickness = 1
	MainStroke.Transparency = 0
	MainStroke.Parent =
		FondoInvi


	BarraReferencia =
		Instance.new("Frame")

	BarraReferencia.Name =
		"BarraReferencia"

	BarraReferencia.Size =
		UDim2.new(
			1.07,
			0,
			0.261,
			0
		)

	BarraReferencia.Position =
		UDim2.new(
			0.515,
			0,
			1.073,
			0
		)

	BarraReferencia.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	BarraReferencia.Rotation =
		-0.009999999776482582

	BarraReferencia.BackgroundColor3 =
		Color3.fromRGB(
			42,
			42,
			42
		)

	BarraReferencia.BackgroundTransparency = 0
	BarraReferencia.BorderSizePixel = 0
	BarraReferencia.Visible = true
	BarraReferencia.ZIndex = 1
	BarraReferencia.Parent =
		FondoInvi

	BarraRefCorner =
		Instance.new("UICorner")

	BarraRefCorner.CornerRadius =
		UDim.new(
			0,
			12
		)

	BarraRefCorner.Parent =
		BarraReferencia

	BarraRefStroke =
		Instance.new("UIStroke")

	BarraRefStroke.Color =
		Color3.fromRGB(
			2,
			40,
			255
		)

	BarraRefStroke.Thickness = 1
	BarraRefStroke.Transparency = 0
	BarraRefStroke.Parent =
		BarraReferencia


	Barritallenadora =
		Instance.new("Frame")

	Barritallenadora.Name =
		"Barritallenadora"

	Barritallenadora.Size =
		UDim2.new(
			0.002,
			0,
			0.261,
			0
		)

	Barritallenadora.Position =
		UDim2.new(
			-0.019,
			0,
			1.073,
			0
		)

	Barritallenadora.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	Barritallenadora.Rotation =
		-0.009999999776482582

	Barritallenadora.BackgroundColor3 =
		Color3.fromRGB(
			2,
			40,
			255
		)

	Barritallenadora.BackgroundTransparency = 0
	Barritallenadora.BorderSizePixel = 0
	Barritallenadora.Visible = true
	Barritallenadora.ZIndex = 2
	Barritallenadora.Parent =
		FondoInvi

	FillCorner =
		Instance.new("UICorner")

	FillCorner.CornerRadius =
		UDim.new(
			0,
			12
		)

	FillCorner.Parent =
		Barritallenadora


	fondo2 =
		Instance.new("Frame")

	fondo2.Name = "fondo2"

	fondo2.Size =
		UDim2.new(
			0.692,
			0,
			0.195,
			0
		)

	fondo2.Position =
		UDim2.new(
			0.502,
			0,
			0.809,
			0
		)

	fondo2.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	fondo2.Rotation =
		-0.009999999776482582

	fondo2.BackgroundColor3 =
		Color3.fromRGB(
			42,
			42,
			42
		)

	fondo2.BackgroundTransparency = 0
	fondo2.BorderSizePixel = 0
	fondo2.Visible = true
	fondo2.ZIndex = 1
	fondo2.LayoutOrder = 0
	fondo2.SelectionOrder = 1
	fondo2.Parent =
		FondoInvi

	Fondo2Corner =
		Instance.new("UICorner")

	Fondo2Corner.CornerRadius =
		UDim.new(
			0,
			12
		)

	Fondo2Corner.Parent =
		fondo2


	templatejugador =
		Instance.new("ImageLabel")

	templatejugador.Name =
		"templatejugador"

	templatejugador.Size =
		UDim2.new(
			0.243,
			0,
			0.348,
			0
		)

	templatejugador.Position =
		UDim2.new(
			0.5,
			0,
			0.5,
			0
		)

	templatejugador.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	templatejugador.Rotation = 0

	templatejugador.BackgroundColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	templatejugador.BackgroundTransparency = 1
	templatejugador.BorderSizePixel = 0
	templatejugador.Visible = true
	templatejugador.ZIndex = 1
	templatejugador.ScaleType =
		Enum.ScaleType.Stretch

	templatejugador.Parent =
		FondoInvi

	TemplateAspect =
		Instance.new(
			"UIAspectRatioConstraint"
		)

	TemplateAspect.Name =
		"UIAspectRatioConstraint"

	TemplateAspect.AspectRatio = 1

	TemplateAspect.AspectType =
		Enum.AspectType.FitWithinMaxSize

	TemplateAspect.DominantAxis =
		Enum.DominantAxis.Width

	TemplateAspect.Parent =
		templatejugador

	TemplateCorner =
		Instance.new("UICorner")

	TemplateCorner.CornerRadius =
		UDim.new(
			0,
			67
		)

	TemplateCorner.Parent =
		templatejugador

	thumbSuccess,
		thumbnail =
			pcall(function()

				local image =
					Players:GetUserThumbnailAsync(
						LocalPlayer.UserId,
						Enum.ThumbnailType.HeadShot,
						Enum.ThumbnailSize.Size420x420
					)

				return image
			end)

	if thumbSuccess
		and thumbnail then

		templatejugador.Image =
			thumbnail
	else

		templatejugador.Image =
			"rbxasset://textures/ui/GuiImagePlaceholder.png"
	end


	Nombrejugador =
		Instance.new("TextLabel")

	Nombrejugador.Name =
		"Nombrejugador"

	Nombrejugador.Size =
		UDim2.new(
			0.479,
			0,
			0.237,
			0
		)

	Nombrejugador.Position =
		UDim2.new(
			0.498,
			0,
			0.792,
			0
		)

	Nombrejugador.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	Nombrejugador.Rotation = 0

	Nombrejugador.BackgroundColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	Nombrejugador.BackgroundTransparency = 1
	Nombrejugador.BorderSizePixel = 0
	Nombrejugador.Visible = true
	Nombrejugador.ZIndex = 2

	Nombrejugador.Text =
		LocalPlayer.Name

	Nombrejugador.Font =
		Enum.Font.SourceSans

	Nombrejugador.TextSize = 14
	Nombrejugador.TextScaled = true
	Nombrejugador.TextWrapped = true

	Nombrejugador.TextColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	Nombrejugador.TextTransparency = 0

	Nombrejugador.TextStrokeColor3 =
		Color3.fromRGB(
			0,
			0,
			0
		)

	Nombrejugador.TextStrokeTransparency = 1

	Nombrejugador.TextXAlignment =
		Enum.TextXAlignment.Center

	Nombrejugador.TextYAlignment =
		Enum.TextYAlignment.Center

	Nombrejugador.RichText = false
	Nombrejugador.LineHeight = 1

	Nombrejugador.Parent =
		FondoInvi


	Titulo =
		Instance.new("TextLabel")

	Titulo.Name = "Titulo"

	Titulo.Size =
		UDim2.new(
			0.87,
			0,
			0.237,
			0
		)

	Titulo.Position =
		UDim2.new(
			0.5,
			0,
			0.162,
			0
		)

	Titulo.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	Titulo.Rotation = 0

	Titulo.BackgroundColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	Titulo.BackgroundTransparency = 1
	Titulo.BorderSizePixel = 0
	Titulo.Visible = true
	Titulo.ZIndex = 1

	Titulo.Text =
		"H4CK BYPASS"

	Titulo.FontFace =
		Font.new(
			"rbxasset://fonts/families/RobotoCondensed.json",
			Enum.FontWeight.Bold,
			Enum.FontStyle.Normal
		)

	Titulo.TextSize = 14
	Titulo.TextScaled = true
	Titulo.TextWrapped = true

	Titulo.TextColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	Titulo.TextTransparency = 0

	Titulo.TextStrokeColor3 =
		Color3.fromRGB(
			0,
			0,
			0
		)

	Titulo.TextStrokeTransparency = 1

	Titulo.TextXAlignment =
		Enum.TextXAlignment.Center

	Titulo.TextYAlignment =
		Enum.TextYAlignment.Center

	Titulo.RichText = false
	Titulo.LineHeight = 1

	Titulo.Parent =
		FondoInvi


	porcentaje =
		Instance.new("TextLabel")

	porcentaje.Name =
		"porcentaje"

	porcentaje.Size =
		UDim2.new(
			0.238,
			0,
			0.184,
			0
		)

	porcentaje.Position =
		UDim2.new(
			0.514,
			0,
			1.069,
			0
		)

	porcentaje.AnchorPoint =
		Vector2.new(
			0.5,
			0.5
		)

	porcentaje.Rotation = 0

	porcentaje.BackgroundColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	porcentaje.BackgroundTransparency = 1
	porcentaje.BorderSizePixel = 0
	porcentaje.Visible = true
	porcentaje.ZIndex = 5
	porcentaje.Text = "0%"

	porcentaje.FontFace =
		Font.new(
			"rbxasset://fonts/families/RobotoCondensed.json",
			Enum.FontWeight.Bold,
			Enum.FontStyle.Normal
		)

	porcentaje.TextSize = 14
	porcentaje.TextScaled = true
	porcentaje.TextWrapped = true

	porcentaje.TextColor3 =
		Color3.fromRGB(
			255,
			255,
			255
		)

	porcentaje.TextTransparency = 0

	porcentaje.TextStrokeColor3 =
		Color3.fromRGB(
			0,
			0,
			0
		)

	porcentaje.TextStrokeTransparency = 1

	porcentaje.TextXAlignment =
		Enum.TextXAlignment.Center

	porcentaje.TextYAlignment =
		Enum.TextYAlignment.Center

	porcentaje.RichText = false
	porcentaje.LineHeight = 1

	porcentaje.Parent =
		FondoInvi


	entrance =
		TweenService:Create(
			FondoInvi,
			TweenInfo.new(
				0.55,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			),
			{
				Position =
					CENTER_POSITION
			}
		)

	entrance:Play()
	entrance.Completed:Wait()


	fillDuration = 5.5

	fillTween =
		TweenService:Create(
			Barritallenadora,
			TweenInfo.new(
				fillDuration,
				Enum.EasingStyle.Linear,
				Enum.EasingDirection.Out
			),
			{
				Size =
					BarraReferencia.Size,

				Position =
					BarraReferencia.Position
			}
		)

	porcentaje.Text = "0%"

	fillStartTime = tick()
	percentageRunning = true

	task.spawn(function()

		while percentageRunning
			and porcentaje.Parent do

			local elapsed =
				tick() - fillStartTime

			local progress =
				math.clamp(
					elapsed / fillDuration,
					0,
					1
				)

			local percent =
				math.floor(
					(progress * 100)
					+ 0.5
				)

			porcentaje.Text =
				tostring(percent)
				.. "%"

			if progress >= 1 then
				break
			end

			task.wait(0.03)
		end
	end)

	fillTween:Play()
	fillTween.Completed:Wait()

	percentageRunning = false
	porcentaje.Text = "100%"


	exitTween =
		TweenService:Create(
			FondoInvi,
			TweenInfo.new(
				0.48,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.In
			),
			{
				Position =
					OFFSCREEN_POSITION
			}
		)

	exitTween:Play()
	exitTween.Completed:Wait()

	LoadingGui:Destroy()
end

-- showLoadingScreen() skipped


oldGui =
	CoreGui:FindFirstChild(
		"H4CkAimbot"
	)

if oldGui then
	oldGui:Destroy()
end


ScreenGui =
	Instance.new("ScreenGui")

ScreenGui.Name = "H4CkAimbot"
ScreenGui.ResetOnSpawn = false
ScreenGui.DisplayOrder = 999999
ScreenGui.Parent = CoreGui


Main =
	Instance.new("Frame")

Main.Name = "Main"

Main.Size =
	UDim2.fromOffset(
		320,
		360
	)

MAIN_CENTER_POSITION =
	UDim2.new(
		0.5,
		-160,
		0.5,
		-180
	)

MAIN_OFFSCREEN_POSITION =
	UDim2.new(
		1,
		40,
		0.5,
		-180
	)

Main.Position =
	MAIN_OFFSCREEN_POSITION

Main.BackgroundColor3 =
	Color3.fromRGB(
		17,
		18,
		23
	)

Main.BorderSizePixel = 0
Main.Active = true
Main.Visible = false
Main.Parent = ScreenGui

MainCorner =
	Instance.new("UICorner")

MainCorner.CornerRadius =
	UDim.new(
		0,
		12
	)

MainCorner.Parent = Main

MainStroke =
	Instance.new("UIStroke")

MainStroke.Color =
	Color3.fromRGB(
		65,
		68,
		80
	)

MainStroke.Thickness = 1
MainStroke.Transparency = 0.25
MainStroke.Parent = Main


TopBar =
	Instance.new("Frame")

TopBar.Name = "TopBar"

TopBar.Size =
	UDim2.new(
		1,
		0,
		0,
		54
	)

TopBar.BackgroundColor3 =
	Color3.fromRGB(
		24,
		25,
		31
	)

TopBar.BorderSizePixel = 0
TopBar.Active = true
TopBar.Parent = Main

TopCorner =
	Instance.new("UICorner")

TopCorner.CornerRadius =
	UDim.new(
		0,
		12
	)

TopCorner.Parent = TopBar

BottomFix =
	Instance.new("Frame")

BottomFix.Size =
	UDim2.new(
		1,
		0,
		0,
		12
	)

BottomFix.Position =
	UDim2.new(
		0,
		0,
		1,
		-12
	)

BottomFix.BackgroundColor3 =
	TopBar.BackgroundColor3

BottomFix.BorderSizePixel = 0
BottomFix.Parent = TopBar


Title =
	Instance.new("TextLabel")

Title.Size =
	UDim2.new(
		1,
		-55,
		0,
		28
	)

Title.Position =
	UDim2.fromOffset(
		15,
		5
	)

Title.BackgroundTransparency = 1

Title.Text =
	"H4CK BYPASS"

Title.TextColor3 =
	Color3.fromRGB(
		245,
		245,
		248
	)

Title.TextSize = 18
Title.Font =
	Enum.Font.GothamBold

Title.TextXAlignment =
	Enum.TextXAlignment.Left

Title.Parent = TopBar


Subtitle =
	Instance.new("TextLabel")

Subtitle.Size =
	UDim2.new(
		1,
		-55,
		0,
		17
	)

Subtitle.Position =
	UDim2.fromOffset(
		15,
		30
	)

Subtitle.BackgroundTransparency = 1

Subtitle.Text =
	"V3"

Subtitle.TextColor3 =
	Color3.fromRGB(
		65,
		145,
		255
	)

Subtitle.TextSize = 10
Subtitle.Font =
	Enum.Font.Gotham

Subtitle.TextXAlignment =
	Enum.TextXAlignment.Left

Subtitle.Parent = TopBar


StatusDot =
	Instance.new("Frame")

StatusDot.Size =
	UDim2.fromOffset(
		10,
		10
	)

StatusDot.Position =
	UDim2.new(
		1,
		-27,
		0.5,
		-5
	)

StatusDot.BackgroundColor3 =
	Color3.fromRGB(
		105,
		108,
		120
	)

StatusDot.BorderSizePixel = 0
StatusDot.Parent = TopBar

StatusCorner =
	Instance.new("UICorner")

StatusCorner.CornerRadius =
	UDim.new(
		1,
		0
	)

StatusCorner.Parent =
	StatusDot


Content =
	Instance.new("ScrollingFrame")

Content.Name = "Content"
Content.Size =
	UDim2.new(
		1,
		-24,
		1,
		-72
	)

Content.Position =
	UDim2.fromOffset(
		12,
		65
	)

Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 3
Content.ScrollBarImageColor3 =
	Color3.fromRGB(
		65,
		68,
		80
	)
Content.CanvasSize = UDim2.new(0, 0, 0, 0)
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.ScrollingDirection = Enum.ScrollingDirection.Y
Content.Parent = Main

Layout =
	Instance.new("UIListLayout")

Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Content

ContentPadding = Instance.new("UIPadding")
ContentPadding.PaddingBottom = UDim.new(0, 10)
ContentPadding.Parent = Content


function createSectionHeader(text, order)
	local Holder = Instance.new("Frame")
	Holder.Name = text .. "SectionHeader"
	Holder.Size = UDim2.new(1, 0, 0, 26)
	Holder.BackgroundTransparency = 1
	Holder.LayoutOrder = order
	Holder.Parent = Content

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -12, 1, 0)
	Label.Position = UDim2.fromOffset(4, 0)
	Label.BackgroundTransparency = 1
	Label.Text = text
	Label.TextColor3 = Color3.fromRGB(245, 245, 248)
	Label.TextSize = 13
	Label.Font = Enum.Font.GothamBold
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = Holder

	local Line = Instance.new("Frame")
	Line.Size = UDim2.new(1, 0, 0, 1)
	Line.Position = UDim2.new(0, 0, 1, -1)
	Line.BackgroundColor3 = Color3.fromRGB(55, 58, 69)
	Line.BackgroundTransparency = 0.35
	Line.BorderSizePixel = 0
	Line.Parent = Holder

	return Holder
end

function styleRow(Row)
	Row.BackgroundColor3 = Color3.fromRGB(29, 30, 37)
	Row.BorderSizePixel = 0
	Row.AutoButtonColor = false

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 9)
	Corner.Parent = Row

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(55, 58, 69)
	Stroke.Thickness = 1
	Stroke.Transparency = 0.35
	Stroke.Parent = Row
end

function createNameLabel(Row, nameText)
	local Name = Instance.new("TextLabel")
	Name.Size = UDim2.new(1, -175, 1, 0)
	Name.Position = UDim2.fromOffset(12, 0)
	Name.BackgroundTransparency = 1
	Name.Text = nameText
	Name.TextColor3 = Color3.fromRGB(242, 242, 246)
	Name.TextSize = 13
	Name.Font = Enum.Font.GothamSemibold
	Name.TextXAlignment = Enum.TextXAlignment.Left
	Name.Parent = Row
	return Name
end


function createAimRow(nameText, parent)
	parent = parent or Content

	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, 0, 0, 52)
	Row.Text = ""
	Row.Parent = parent
	styleRow(Row)

	local Name = createNameLabel(Row, nameText)

	local KeyButton = Instance.new("TextButton")
	KeyButton.Size = UDim2.fromOffset(70, 28)
	KeyButton.Position = UDim2.new(1, -145, 0.5, -14)
	KeyButton.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
	KeyButton.BorderSizePixel = 0
	KeyButton.TextColor3 = Color3.fromRGB(230, 230, 235)
	KeyButton.TextSize = 10
	KeyButton.Font = Enum.Font.GothamBold
	KeyButton.ZIndex = 5
	KeyButton.Parent = Row

	local KeyCorner = Instance.new("UICorner")
	KeyCorner.CornerRadius = UDim.new(0, 6)
	KeyCorner.Parent = KeyButton

	local KeyScale = Instance.new("UIScale")
	KeyScale.Scale = 1
	KeyScale.Parent = KeyButton

	local Toggle = Instance.new("Frame")
	Toggle.Size = UDim2.fromOffset(48, 25)
	Toggle.Position = UDim2.new(1, -60, 0.5, -12)
	Toggle.BackgroundColor3 = Color3.fromRGB(55, 57, 66)
	Toggle.BorderSizePixel = 0
	Toggle.Parent = Row

	local ToggleCorner = Instance.new("UICorner")
	ToggleCorner.CornerRadius = UDim.new(1, 0)
	ToggleCorner.Parent = Toggle

	local Circle = Instance.new("Frame")
	Circle.Size = UDim2.fromOffset(19, 19)
	Circle.Position = UDim2.fromOffset(3, 3)
	Circle.BackgroundColor3 = Color3.fromRGB(215, 216, 221)
	Circle.BorderSizePixel = 0
	Circle.Parent = Toggle

	local CircleCorner = Instance.new("UICorner")
	CircleCorner.CornerRadius = UDim.new(1, 0)
	CircleCorner.Parent = Circle

	return {
		Row = Row,
		Name = Name,
		KeyButton = KeyButton,
		KeyScale = KeyScale,
		Toggle = Toggle,
		Circle = Circle
	}
end


function createOptionRow(nameText, parent)
	parent = parent or Content

	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, 0, 0, 48)
	Row.Text = ""
	Row.Parent = parent
	styleRow(Row)

	local Name = createNameLabel(Row, nameText)
	Name.Size = UDim2.new(1, -80, 1, 0)

	local Toggle = Instance.new("Frame")
	Toggle.Size = UDim2.fromOffset(48, 25)
	Toggle.Position = UDim2.new(1, -60, 0.5, -12)
	Toggle.BackgroundColor3 = Color3.fromRGB(55, 57, 66)
	Toggle.BorderSizePixel = 0
	Toggle.Parent = Row

	local ToggleCorner = Instance.new("UICorner")
	ToggleCorner.CornerRadius = UDim.new(1, 0)
	ToggleCorner.Parent = Toggle

	local Circle = Instance.new("Frame")
	Circle.Size = UDim2.fromOffset(19, 19)
	Circle.Position = UDim2.fromOffset(3, 3)
	Circle.BackgroundColor3 = Color3.fromRGB(215, 216, 221)
	Circle.BorderSizePixel = 0
	Circle.Parent = Toggle

	local CircleCorner = Instance.new("UICorner")
	CircleCorner.CornerRadius = UDim.new(1, 0)
	CircleCorner.Parent = Circle

	return {
		Row = Row,
		Name = Name,
		Toggle = Toggle,
		Circle = Circle
	}
end

function createUtilityRow(nameText)
	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, 0, 0, 46)
	Row.Text = ""
	Row.Parent = Content
	styleRow(Row)

	createNameLabel(Row, nameText).Size = UDim2.new(1, -120, 1, 0)

	local Soon = Instance.new("TextLabel")
	Soon.Size = UDim2.fromOffset(92, 24)
	Soon.Position = UDim2.new(1, -102, 0.5, -12)
	Soon.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
	Soon.BorderSizePixel = 0
	Soon.Text = "PROXIMAMENTE"
	Soon.TextColor3 = Color3.fromRGB(130, 133, 146)
	Soon.TextSize = 8
	Soon.Font = Enum.Font.GothamBold
	Soon.Parent = Row

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 6)
	Corner.Parent = Soon

	return Row
end

function createActionButton(nameText)
	local Button = Instance.new("TextButton")
	Button.Size = UDim2.new(1, 0, 0, 44)
	Button.Text = nameText
	Button.TextColor3 = Color3.fromRGB(242, 242, 246)
	Button.TextSize = 12
	Button.Font = Enum.Font.GothamSemibold
	Button.Parent = Content
	styleRow(Button)
	return Button
end

function createKeybindSettingRow(nameText)
	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, 0, 0, 48)
	Row.Text = ""
	Row.Parent = Content
	styleRow(Row)

	createNameLabel(Row, nameText).Size = UDim2.new(1, -100, 1, 0)

	local KeyButton = Instance.new("TextButton")
	KeyButton.Size = UDim2.fromOffset(80, 28)
	KeyButton.Position = UDim2.new(1, -92, 0.5, -14)
	KeyButton.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
	KeyButton.BorderSizePixel = 0
	KeyButton.TextColor3 = Color3.fromRGB(230, 230, 235)
	KeyButton.TextSize = 10
	KeyButton.Font = Enum.Font.GothamBold
	KeyButton.Parent = Row

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 6)
	Corner.Parent = KeyButton

	local Scale = Instance.new("UIScale")
	Scale.Scale = 1
	Scale.Parent = KeyButton

	return {Row = Row, KeyButton = KeyButton, KeyScale = Scale}
end


createSectionHeader("COMBATE", 1)

CursorUI = createAimRow("Cursor Aimbot")
CursorUI.Row.LayoutOrder = 2
CursorUI.KeyButton.Text = CURSOR_KEY.Name

ShiftUI = createAimRow("ShiftLock Aimbot")
ShiftUI.Row.LayoutOrder = 3
ShiftUI.KeyButton.Text = SHIFTLOCK_KEY.Name

MoreOptionsButton = Instance.new("TextButton")
MoreOptionsButton.Size = UDim2.new(1, 0, 0, 40)
MoreOptionsButton.Text = "Ver mas opciones   ▼"
MoreOptionsButton.TextColor3 = Color3.fromRGB(180, 182, 191)
MoreOptionsButton.TextSize = 11
MoreOptionsButton.Font = Enum.Font.GothamSemibold
MoreOptionsButton.LayoutOrder = 4
MoreOptionsButton.Parent = Content
styleRow(MoreOptionsButton)

MoreOptionsContainer = Instance.new("Frame")
MoreOptionsContainer.Name = "MoreOptionsContainer"
MoreOptionsContainer.Size = UDim2.new(1, 0, 0, 0)
MoreOptionsContainer.BackgroundTransparency = 1
MoreOptionsContainer.ClipsDescendants = true
MoreOptionsContainer.LayoutOrder = 5
MoreOptionsContainer.Parent = Content

MoreLayout = Instance.new("UIListLayout")
MoreLayout.Padding = UDim.new(0, 8)
MoreLayout.SortOrder = Enum.SortOrder.LayoutOrder
MoreLayout.Parent = MoreOptionsContainer

FriendsUI = createOptionRow("Aimbotear Amigos", MoreOptionsContainer)
FriendsUI.Row.LayoutOrder = 1

DistanceUI = createOptionRow("Distancia Ilimitada", MoreOptionsContainer)
DistanceUI.Row.LayoutOrder = 2

WallCheckUI = createOptionRow("Wall Check", MoreOptionsContainer)
WallCheckUI.Row.LayoutOrder = 3

moreOptionsOpen = false

MoreOptionsButton.MouseButton1Click:Connect(function()
	if waitingForKey then
		return
	end

	moreOptionsOpen = not moreOptionsOpen
	MoreOptionsButton.Text = moreOptionsOpen
		and "Ver menos opciones   ▲"
		or "Ver mas opciones   ▼"

	TweenService:Create(
		MoreOptionsContainer,
		TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{Size = UDim2.new(1, 0, 0, moreOptionsOpen and 160 or 0)}
	):Play()
end)


createSectionHeader("UTILIDADES", 6)

DeleteWallsUI = createOptionRow("Delete Walls")
DeleteWallsUI.Row.LayoutOrder = 7

AutoFarmUI = createOptionRow("Auto Farm")
AutoFarmUI.Row.LayoutOrder = 8

UtilityExtrasUI = (function()
	local data = {}

	data.Hitbox = createOptionRow("Aumentar Hitbox")
	data.Hitbox.Row.LayoutOrder = 9

	local Controls = Instance.new("Frame")
	Controls.Name = "HitboxIntegratedControls"
	Controls.Size = UDim2.new(1, 0, 0, 0)
	Controls.BackgroundTransparency = 1
	Controls.ClipsDescendants = true
	Controls.LayoutOrder = 10
	Controls.Parent = Content
	data.Controls = Controls

	local ControlsLayout = Instance.new("UIListLayout")
	ControlsLayout.Padding = UDim.new(0, 8)
	ControlsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ControlsLayout.Parent = Controls

	local function createInlineSlider(titleText, minValue, maxValue, defaultValue, decimals, order)
		local Row = Instance.new("TextButton")
		Row.Size = UDim2.new(1, 0, 0, 64)
		Row.Text = ""
		Row.LayoutOrder = order
		Row.Parent = Controls
		styleRow(Row)

		local Label = Instance.new("TextLabel")
		Label.Size = UDim2.new(1, -24, 0, 24)
		Label.Position = UDim2.fromOffset(12, 5)
		Label.BackgroundTransparency = 1
		Label.TextColor3 = Color3.fromRGB(230, 231, 237)
		Label.TextSize = 11
		Label.Font = Enum.Font.GothamSemibold
		Label.TextXAlignment = Enum.TextXAlignment.Left
		Label.Parent = Row

		local Bar = Instance.new("Frame")
		Bar.Size = UDim2.new(1, -28, 0, 7)
		Bar.Position = UDim2.new(0, 14, 1, -20)
		Bar.BackgroundColor3 = Color3.fromRGB(45, 47, 57)
		Bar.BorderSizePixel = 0
		Bar.Active = true
		Bar.Parent = Row

		local BarCorner = Instance.new("UICorner")
		BarCorner.CornerRadius = UDim.new(1, 0)
		BarCorner.Parent = Bar

		local Fill = Instance.new("Frame")
		Fill.Size = UDim2.new(0, 0, 1, 0)
		Fill.BackgroundColor3 = Color3.fromRGB(30, 110, 255)
		Fill.BorderSizePixel = 0
		Fill.Parent = Bar

		local FillCorner = Instance.new("UICorner")
		FillCorner.CornerRadius = UDim.new(1, 0)
		FillCorner.Parent = Fill

		local Knob = Instance.new("Frame")
		Knob.Size = UDim2.fromOffset(15, 15)
		Knob.AnchorPoint = Vector2.new(0.5, 0.5)
		Knob.Position = UDim2.new(0, 0, 0.5, 0)
		Knob.BackgroundColor3 = Color3.fromRGB(238, 240, 247)
		Knob.BorderSizePixel = 0
		Knob.Active = true
		Knob.Parent = Bar

		local KnobCorner = Instance.new("UICorner")
		KnobCorner.CornerRadius = UDim.new(1, 0)
		KnobCorner.Parent = Knob

		local value = defaultValue
		local dragging = false
		local callback = nil

		local function setValue(newValue, fireCallback)
			value = math.clamp(newValue, minValue, maxValue)
			local alpha = (value - minValue) / (maxValue - minValue)
			Fill.Size = UDim2.new(alpha, 0, 1, 0)
			Knob.Position = UDim2.new(alpha, 0, 0.5, 0)
			Label.Text = titleText .. ": " .. string.format("%." .. tostring(decimals) .. "f", value)
			if fireCallback ~= false and callback then
				callback(value)
			end
		end

		local function updateFromMouse()
			local mouse = UserInputService:GetMouseLocation()
			local width = Bar.AbsoluteSize.X
			if width <= 0 then
				return
			end
			local alpha = math.clamp((mouse.X - Bar.AbsolutePosition.X) / width, 0, 1)
			setValue(minValue + (maxValue - minValue) * alpha)
		end

		Bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				updateFromMouse()
			end
		end)

		Knob.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				updateFromMouse()
			end
		end)

		UserInputService.InputChanged:Connect(function(input)
			if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
				updateFromMouse()
			end
		end)

		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end)

		setValue(defaultValue, false)

		return {
			GetValue = function() return value end,
			SetValue = function(v) setValue(v, true) end,
			SetValueSilent = function(v) setValue(v, false) end,
			SetCallback = function(fn) callback = fn end,
			Row = Row
		}
	end

	data.ScaleSlider = createInlineSlider("Tamaño Hitbox", 1, 8.5, 1.5, 2, 1)
	data.TransparencySlider = createInlineSlider("Transparencia", 0, 1, 0.7, 2, 2)

	MoreButton = Instance.new("TextButton")
	MoreButton.Size = UDim2.new(1, 0, 0, 38)
	MoreButton.Text = "Ver mas   ▼"
	MoreButton.TextColor3 = Color3.fromRGB(180, 182, 191)
	MoreButton.TextSize = 10
	MoreButton.Font = Enum.Font.GothamSemibold
	MoreButton.LayoutOrder = 3
	MoreButton.Parent = Controls
	styleRow(MoreButton)
	data.MoreButton = MoreButton

	FriendsContainer = Instance.new("Frame")
	FriendsContainer.Size = UDim2.new(1, 0, 0, 0)
	FriendsContainer.BackgroundTransparency = 1
	FriendsContainer.ClipsDescendants = true
	FriendsContainer.LayoutOrder = 4
	FriendsContainer.Parent = Controls
	data.FriendsContainer = FriendsContainer

	FriendsLayout = Instance.new("UIListLayout")
	FriendsLayout.Padding = UDim.new(0, 8)
	FriendsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	FriendsLayout.Parent = FriendsContainer

	data.Friends = createOptionRow("Hitbox de amigos", FriendsContainer)
	data.Friends.Row.LayoutOrder = 1

	data.SetControlsState = function(enabled, moreOpen)
		MoreButton.Text = moreOpen and "Ver menos   ▲" or "Ver mas   ▼"
		TweenService:Create(
			FriendsContainer,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = UDim2.new(1, 0, 0, enabled and moreOpen and 48 or 0)}
		):Play()
		TweenService:Create(
			Controls,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = UDim2.new(1, 0, 0, enabled and (moreOpen and 238 or 190) or 0)}
		):Play()
	end

	data.Speed = createOptionRow("Speed Boost")
	data.Speed.Row.LayoutOrder = 11

	return data
end)()

HideNameUI = createOptionRow("Esconder Nombre")
HideNameUI.Row.LayoutOrder = 12

HideNameMoreButton = Instance.new("TextButton")
HideNameMoreButton.Size = UDim2.new(1, 0, 0, 0)
HideNameMoreButton.Text = "Ver mas   ▼"
HideNameMoreButton.TextColor3 = Color3.fromRGB(180, 182, 191)
HideNameMoreButton.TextSize = 10
HideNameMoreButton.Font = Enum.Font.GothamSemibold
HideNameMoreButton.LayoutOrder = 13
HideNameMoreButton.Visible = false
HideNameMoreButton.ClipsDescendants = true
HideNameMoreButton.Parent = Content
styleRow(HideNameMoreButton)

HideNameMoreContainer = Instance.new("Frame")
HideNameMoreContainer.Name = "HideNameMoreContainer"
HideNameMoreContainer.Size = UDim2.new(1, 0, 0, 0)
HideNameMoreContainer.BackgroundTransparency = 1
HideNameMoreContainer.ClipsDescendants = true
HideNameMoreContainer.LayoutOrder = 14
HideNameMoreContainer.Parent = Content

HideNameMoreLayout = Instance.new("UIListLayout")
HideNameMoreLayout.Padding = UDim.new(0, 8)
HideNameMoreLayout.SortOrder = Enum.SortOrder.LayoutOrder
HideNameMoreLayout.Parent = HideNameMoreContainer

HideFriendsUI = createOptionRow("Esconder nombres de amigos", HideNameMoreContainer)
HideFriendsUI.Row.LayoutOrder = 1

hideNameMoreOpen = false

InventoryUI = createActionButton("Mostrar inventario")
InventoryUI.LayoutOrder = 15


createSectionHeader("CONFIGURACION", 16)

SaveConfigButton = createActionButton("Guardar configuracion")
SaveConfigButton.LayoutOrder = 17

LoadConfigButton = createActionButton("Cargar configuracion")
LoadConfigButton.LayoutOrder = 18

ClearConfigButton = createActionButton("Limpiar configuracion")
ClearConfigButton.LayoutOrder = 19

MenuKeyUI = createKeybindSettingRow("Keybind del menu")
MenuKeyUI.Row.LayoutOrder = 20
MenuKeyUI.KeyButton.Text = MENU_KEY.Name


function updateToggle(
	data,
	state
)

	local targetColor
	local targetPosition

	if state then

		targetColor =
			Color3.fromRGB(
				42,
				180,
				102
			)

		targetPosition =
			UDim2.fromOffset(
				26,
				3
			)

	else

		targetColor =
			Color3.fromRGB(
				55,
				57,
				66
			)

		targetPosition =
			UDim2.fromOffset(
				3,
				3
			)
	end

	TweenService:Create(
		data.Toggle,
		TOGGLE_TWEEN,
		{
			BackgroundColor3 =
				targetColor
		}
	):Play()

	TweenService:Create(
		data.Circle,
		TOGGLE_TWEEN,
		{
			Position =
				targetPosition
		}
	):Play()
end


ExtraUtilitySystems = (function()
	local api = {}

	local hitboxEnabled = false
	local hitboxFriends = false
	local hitboxMoreOpen = false

	local currentScale = UtilityExtrasUI.ScaleSlider.GetValue()
	local currentTransparency = UtilityExtrasUI.TransparencySlider.GetValue()

	local originalData = {}
	local trackedTorso = {}
	local deadCharacters = {}
	local playerGuards = {}

	local hitboxFriendCache = {}
	local hitboxFriendLoading = {}

	local function getTorso(character)
		if not character then
			return nil
		end

		-- Head = expande cabeza (daño headshot) | Torso = pecho
		local partMode = "Head"
		pcall(function()
			if getgenv().H4CkHitboxPart then
				partMode = getgenv().H4CkHitboxPart
			end
		end)

		if partMode == "Head" then
			head = character:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				return head
			end
		end

		torso = character:FindFirstChild("UpperTorso")
		if torso and torso:IsA("BasePart") then
			return torso
		end

		torso = character:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso
		end

		return nil
	end

	function getHumanoid(character)
		if not character then
			return nil
		end
		return character:FindFirstChildOfClass("Humanoid")
	end

	function characterIsSeated(character)
		local humanoid = getHumanoid(character)
		if not humanoid then
			return false
		end
		return humanoid.SeatPart ~= nil
	end

	function localPlayerIsSeated()
		return characterIsSeated(LocalPlayer.Character)
	end

	function storeOriginal(torso)
		if originalData[torso] then
			return
		end

		originalData[torso] = {
			Size = torso.Size,
			Transparency = torso.Transparency,
			Massless = torso.Massless,
			CanCollide = torso.CanCollide,
			CanTouch = torso.CanTouch,
			CanQuery = torso.CanQuery
		}
	end

	function forcePhysics(torso, character)
		if not torso or not torso.Parent then
			return
		end

		if torso.CanCollide then
			torso.CanCollide = false
		end

		if not torso.CanQuery then
			torso.CanQuery = true
		end

		if not torso.Massless then
			torso.Massless = true
		end

		vehicleSituation =
			localPlayerIsSeated()
			or characterIsSeated(character)

		if vehicleSituation then
			if torso.CanTouch then
				torso.CanTouch = false
			end
		else
			if not torso.CanTouch then
				torso.CanTouch = true
			end
		end
	end

	function clearFakeHitbox(character)
		if not character then return end
		local fake = character:FindFirstChild("HB_ClientPart")
		if fake then
			pcall(function() fake:Destroy() end)
		end
	end

	function enableTorso(torso, character)
		if not torso or not torso.Parent then
			return
		end

		currentScale = UtilityExtrasUI.ScaleSlider.GetValue()
		currentTransparency = UtilityExtrasUI.TransparencySlider.GetValue()
		local partMode = "Head"
		pcall(function()
			if getgenv().H4CkHitboxPart then partMode = getgenv().H4CkHitboxPart end
		end)

		-- HEAD: no expandir la cabeza real → part invisible con forma de cabeza
		if partMode == "Head" and torso.Name == "Head" then
			clearFakeHitbox(character)
			local scale = math.clamp(tonumber(currentScale) or 2.5, 1, 12)
			local base = torso.Size
			-- proporciones de cabeza (ligeramente más alta que ancha)
			local hx = math.max(base.X, 0.8) * scale
			local hy = math.max(base.Y, 0.95) * scale
			local hz = math.max(base.Z, 0.85) * scale
			local fake = Instance.new("Part")
			fake.Name = "HB_ClientPart"
			fake.Shape = Enum.PartType.Ball -- forma redonda tipo cabeza
			fake.Size = Vector3.new(math.max(hx, hy, hz), math.max(hx, hy, hz), math.max(hx, hy, hz))
			-- casi invisible (menos flag visual)
			fake.Transparency = math.max(tonumber(currentTransparency) or 0.85, 0.75)
			fake.CanCollide = false
			fake.CanQuery = true
			fake.CanTouch = true
			fake.Massless = true
			fake.Anchored = false
			fake.CastShadow = false
			fake.Material = Enum.Material.SmoothPlastic
			fake.Color = Color3.fromRGB(200, 200, 200)
			fake.CFrame = torso.CFrame
			fake.Parent = character
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = fake
			weld.Parent = fake
			return
		end

		-- TORSO: scale normal del torso
		storeOriginal(torso)
		original = originalData[torso]
		if not original then
			return
		end
		torso.Size = Vector3.new(
			original.Size.X * currentScale,
			original.Size.Y * currentScale,
			original.Size.Z * currentScale
		)
		torso.Transparency = currentTransparency
		forcePhysics(torso, character)
	end

	function disableTorso(torso)
		if not torso then
			return
		end
		if torso.Parent then
			clearFakeHitbox(torso.Parent)
		end
		if not torso.Parent then
			return
		end
		original = originalData[torso]
		if not original then
			return
		end
		torso.Size = original.Size
		torso.Transparency = original.Transparency
		torso.CanCollide = original.CanCollide
		torso.CanTouch = original.CanTouch
		torso.CanQuery = original.CanQuery
		torso.Massless = original.Massless
	end

	function clearPlayerGuards(player)
		local guards = playerGuards[player]
		if not guards then
			return
		end

		for _, connection in ipairs(guards) do
			if connection then
				connection:Disconnect()
			end
		end

		playerGuards[player] = nil
	end


	function refreshFriendStatus(player)
		if not player or player == LocalPlayer or hitboxFriendLoading[player] then
			return
		end

		hitboxFriendLoading[player] = true

		task.spawn(function()
			local success, result = pcall(function()
				return LocalPlayer:IsFriendsWithAsync(player.UserId)
			end)

			if not success then
				success, result = pcall(function()
					return LocalPlayer:IsFriendsWith(player.UserId)
				end)
			end

			hitboxFriendLoading[player] = nil

			if not player.Parent then
				return
			end

			if success then
				hitboxFriendCache[player] = result == true
			else
				hitboxFriendCache[player] = false
			end

			if hitboxEnabled and player.Character then
				torso = getTorso(player.Character)
				if torso then
					if hitboxFriends or hitboxFriendCache[player] ~= true then
						enableTorso(torso, player.Character)
					else
						disableTorso(torso)
					end
				end
			end
		end)
	end

	function isHitboxFriend(player)
		if player == LocalPlayer then
			return false
		end

		cached = hitboxFriendCache[player]
		if cached == nil then
			refreshFriendStatus(player)
			return false
		end

		return cached == true
	end

	function shouldApplyHitbox(player)
		if not player or player == LocalPlayer then
			return false
		end

		if hitboxFriends then
			return true
		end

		return not isHitboxFriend(player)
	end


	function trackCharacter(player, character)
		if player == LocalPlayer then
			return
		end

		if not character or not character.Parent then
			return
		end

		torso = getTorso(character)
		if not torso then
			return
		end

		if trackedTorso[player] == torso then
			return
		end

		-- si había otro part trackeado (Head↔Torso), restaurarlo
		oldPart = trackedTorso[player]
		if oldPart and oldPart ~= torso and oldPart.Parent then
			disableTorso(oldPart)
		end
		-- restaurar todos por seguridad al cambiar de part
		for _, name in ipairs({ "Head", "UpperTorso", "Torso" }) do
			p = character:FindFirstChild(name)
			if p and p:IsA("BasePart") and p ~= torso then
				disableTorso(p)
			end
		end

		clearPlayerGuards(player)

		trackedTorso[player] = torso
		-- NO borrar originalData del nuevo part si ya existe (mantiene size real)
		if not originalData[torso] then
			storeOriginal(torso)
		end

		connections = {}
		humanoid = getHumanoid(character)

		if humanoid then
			table.insert(
				connections,
				humanoid.Died:Connect(function()
					deadCharacters[character] = true
				end)
			)

			table.insert(
				connections,
				humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
					if hitboxEnabled and shouldApplyHitbox(player) then
						forcePhysics(torso, character)
					end
				end)
			)
		end

		table.insert(
			connections,
			torso:GetPropertyChangedSignal("CanCollide"):Connect(function()
				if hitboxEnabled
					and shouldApplyHitbox(player)
					and torso.Parent
					and torso.CanCollide then

					torso.CanCollide = false
				end
			end)
		)

		playerGuards[player] = connections

		if hitboxEnabled and shouldApplyHitbox(player) then
			enableTorso(torso, character)
		else
			disableTorso(torso)
		end
	end

	function setupHitboxPlayer(player)
		if player == LocalPlayer then
			return
		end

		refreshFriendStatus(player)

		if player.Character then
			task.defer(
				trackCharacter,
				player,
				player.Character
			)
		end

		player.CharacterAdded:Connect(function(character)
			trackedTorso[player] = nil

			clearPlayerGuards(player)

			character:WaitForChild("Humanoid", 5)

			task.wait(0.1)

			trackCharacter(player, character)
		end)
	end

	for _, player in ipairs(Players:GetPlayers()) do
		setupHitboxPlayer(player)
	end

	Players.PlayerAdded:Connect(setupHitboxPlayer)


	HITBOX_PART_NAMES = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }

	function restoreAllPartsOnCharacter(character)
		if not character then return end
		for _, name in ipairs(HITBOX_PART_NAMES) do
			part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				disableTorso(part)
			end
		end
	end

	function updateAllHitboxes()
		currentScale = UtilityExtrasUI.ScaleSlider.GetValue()
		currentTransparency = UtilityExtrasUI.TransparencySlider.GetValue()

		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character then
				local character = player.Character

				-- SIEMPRE restaurar Head + Torso antes de aplicar el nuevo
				restoreAllPartsOnCharacter(character)

				-- forzar re-track del part actual
				trackedTorso[player] = nil
				trackCharacter(player, character)

				local part = getTorso(character)
				if part then
					if hitboxEnabled and shouldApplyHitbox(player) then
						enableTorso(part, character)
					else
						disableTorso(part)
					end
				end
			end
		end
	end

	RunService.RenderStepped:Connect(function()
		if not hitboxEnabled then
			return
		end

		newScale = UtilityExtrasUI.ScaleSlider.GetValue()
		newTransparency = UtilityExtrasUI.TransparencySlider.GetValue()

		if newScale ~= currentScale
			or newTransparency ~= currentTransparency then

			updateAllHitboxes()
		end
	end)


	RunService.Heartbeat:Connect(function()

		for character in pairs(deadCharacters) do
			if not character.Parent then
				deadCharacters[character] = nil
			elseif hitboxEnabled then
				local owner = Players:GetPlayerFromCharacter(character)
				local torso = getTorso(character)

				if torso
					and owner
					and shouldApplyHitbox(owner) then

					forcePhysics(torso, character)
				end
			end
		end

		if not hitboxEnabled then
			return
		end

		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then

				character = player.Character

				if character then
					torso = getTorso(character)

					if torso then
						if trackedTorso[player] ~= torso then
							trackCharacter(
								player,
								character
							)
						end

						if shouldApplyHitbox(player) then
							forcePhysics(
								torso,
								character
							)
						else
							disableTorso(torso)
						end
					end
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		clearPlayerGuards(player)

		trackedTorso[player] = nil
		hitboxFriendCache[player] = nil
		hitboxFriendLoading[player] = nil
	end)


	function refreshHitboxUI()
		updateToggle(
			UtilityExtrasUI.Hitbox,
			hitboxEnabled
		)

		updateToggle(
			UtilityExtrasUI.Friends,
			hitboxFriends
		)

		UtilityExtrasUI.SetControlsState(
			hitboxEnabled,
			hitboxMoreOpen
		)
	end

	function setHitboxEnabled(state)
		hitboxEnabled = state == true

		if not hitboxEnabled then
			hitboxMoreOpen = false
		end

		refreshHitboxUI()

		updateAllHitboxes()
	end

	function setHitboxFriends(state)
		hitboxFriends = state == true

		updateToggle(
			UtilityExtrasUI.Friends,
			hitboxFriends
		)

		if hitboxEnabled then
			updateAllHitboxes()
		end
	end

	UtilityExtrasUI.ScaleSlider.SetCallback(function()
		if hitboxEnabled then
			updateAllHitboxes()
		end
	end)

	UtilityExtrasUI.TransparencySlider.SetCallback(function()
		if hitboxEnabled then
			updateAllHitboxes()
		end
	end)

	UtilityExtrasUI.Hitbox.Row.MouseButton1Click:Connect(function()
		if waitingForKey then
			return
		end

		setHitboxEnabled(
			not hitboxEnabled
		)
	end)

	UtilityExtrasUI.MoreButton.MouseButton1Click:Connect(function()
		if waitingForKey or not hitboxEnabled then
			return
		end

		hitboxMoreOpen =
			not hitboxMoreOpen

		UtilityExtrasUI.SetControlsState(
			true,
			hitboxMoreOpen
		)
	end)

	UtilityExtrasUI.Friends.Row.MouseButton1Click:Connect(function()
		if waitingForKey or not hitboxEnabled then
			return
		end

		setHitboxFriends(
			not hitboxFriends
		)
	end)

	speedEnabled = false
	speedConnection = nil
	-- CFrame speed (no WalkSpeed) — evita freeze/detect al pasar de ~23
	SPEED = 25 -- studs/s extra vía CFrame (max 30)

	function disconnectSpeedLoop()
		if speedConnection then
			speedConnection:Disconnect()
			speedConnection = nil
		end
	end

	function applySpeedToCharacter(character)
		disconnectSpeedLoop()
		if not character then
			return
		end
		-- NO tocamos WalkSpeed — solo CFrame
		speedConnection = RunService.Heartbeat:Connect(function(dt)
			if not speedEnabled then
				return
			end
			char = LocalPlayer.Character
			if not char then
				return
			end
			humanoid = char:FindFirstChildOfClass("Humanoid")
			hrp = char:FindFirstChild("HumanoidRootPart")
			if not humanoid or not hrp or humanoid.Health <= 0 then
				return
			end
			-- no mover si está sentado / en vehículo
			if humanoid.SeatPart then
				return
			end
			dir = humanoid.MoveDirection
			if dir.Magnitude < 0.05 then
				return
			end
			extra = math.clamp(tonumber(SPEED) or 25, 5, 30)
			-- CFrame displacement (suave, sin cambiar WalkSpeed)
			hrp.CFrame = hrp.CFrame + dir.Unit * extra * dt
		end)
	end

	function setSpeedEnabled(state)
		speedEnabled = state == true
		if speedEnabled then
			applySpeedToCharacter(LocalPlayer.Character)
		else
			disconnectSpeedLoop()
		end
		updateToggle(UtilityExtrasUI.Speed, speedEnabled)
	end

	function setSpeedValue(v)
		local n = tonumber(v)
		if n and n == n then
			SPEED = math.clamp(n, 5, 30)
		end
	end

	-- ========== NOCLIP (DashhFarm style — mundo, no character) ==========
	-- Desactiva CanCollide de PARTES DEL MAPA cerca del player con sethiddenproperty.
	-- NO toca el character → no freeza.
	noclipEnabled = false
	noclipConnection = nil
	NoclipParts = {}

	function SetHiddenProperty(instance, property, value)
		pcall(function()
			if sethiddenproperty then
				sethiddenproperty(instance, property, value)
			else
				instance[property] = value
			end
		end)
	end

	RoadSidewalkFolder = nil
	pcall(function()
		local map = Workspace:FindFirstChild("Map")
		if map then
			RoadSidewalkFolder = map:FindFirstChild("Roads/Sidewalks") or map:FindFirstChild("Roads")
		end
	end)

	function ExclusionsSideWalk_Folder(Part)
		if not Part or not Part:IsA("BasePart") then
			return true
		end
		partName = string.lower(Part.Name)
		char = LocalPlayer.Character
		if char and Part:IsDescendantOf(char) then
			return true
		end
		if Part.Parent and Part.Parent:IsA("Model") and Players:GetPlayerFromCharacter(Part.Parent) ~= nil then
			return true
		end
		if RoadSidewalkFolder and Part:IsDescendantOf(RoadSidewalkFolder) then
			return true
		end
		if Part.Name == "default" or Part.Name == "Sidewalk" or Part.Name == "Floor"
			or Part.Name == "Collision" or Part.Name == "QuaterCylinder" then
			return true
		end
		if Part:IsA("VehicleSeat") or Part:IsA("Vehicle") then
			return true
		end
		if Part.Name == "AntiFall_Platform1" or Part.Name == "AntiFall_Platform2" then
			return true
		end
		if partName:find("undergroundbp") or partName:find("baseplate") or partName:find("platform") then
			return true
		end
		return false
	end

	function Reset_Noclip()
		for part, props in pairs(NoclipParts) do
			if part and part.Parent and part:IsA("BasePart") then
				SetHiddenProperty(part, "CanCollide", props.CanCollide)
			end
		end
		NoclipParts = {}
	end

	function NoclipPulse()
		local Character = LocalPlayer.Character
		if not Character then return end
		Root = Character:FindFirstChild("HumanoidRootPart")
		if not Root then return end
		Pos = Root.Position
		radius = 15
		region = Region3.new(
			Pos - Vector3.new(radius, radius, radius),
			Pos + Vector3.new(radius, radius, radius)
		)
		ok, parts = pcall(function()
			return Workspace:FindPartsInRegion3(region, nil, math.huge)
		end)
		if not ok or type(parts) ~= "table" then
			return
		end
		for _, part in ipairs(parts) do
			if part:IsA("BasePart") and not ExclusionsSideWalk_Folder(part) then
				if not Workspace:FindFirstChild("Do not touch") or not part:IsDescendantOf(Workspace:FindFirstChild("Do not touch")) then
					if not NoclipParts[part] then
						NoclipParts[part] = { CanCollide = part.CanCollide }
						SetHiddenProperty(part, "CanCollide", false)
					end
				end
			end
		end
	end

	function noclipDisconnect()
		if noclipConnection then
			noclipConnection:Disconnect()
			noclipConnection = nil
		end
	end

	function setNoclipEnabled(state)
		local on = state == true
		noclipEnabled = on
		if noclipEnabled then
			noclipDisconnect()
			-- Heartbeat: escanea mundo alrededor (como DashhFarm)
			local lastNc = 0
			noclipConnection = RunService.Heartbeat:Connect(function()
				if not noclipEnabled then return end
				local now = os.clock()
				if now - lastNc < 0.18 then return end -- throttle + menos spam de properties
				lastNc = now
				NoclipPulse()
			end)
		else
			noclipDisconnect()
			Reset_Noclip()
		end
	end

	LocalPlayer.CharacterAdded:Connect(function(character)
		if speedEnabled then
			task.defer(applySpeedToCharacter, character)
		end
		if noclipEnabled then
			-- al respawnear limpiar cache de parts viejos
			task.defer(function()
				Reset_Noclip()
			end)
		end
	end)

	UtilityExtrasUI.Speed.Row.MouseButton1Click:Connect(function()
		if waitingForKey then
			return
		end
		setSpeedEnabled(not speedEnabled)
	end)

	api.GetConfig = function()
		return {
			HitboxEnabled = hitboxEnabled,
			HitboxFriends = hitboxFriends,
			HitboxScale = UtilityExtrasUI.ScaleSlider.GetValue(),
			HitboxTransparency = UtilityExtrasUI.TransparencySlider.GetValue(),
			SpeedBoost = speedEnabled,
			SpeedValue = SPEED,
			Noclip = noclipEnabled
		}
	end

	api.ApplyConfig = function(data)
		if type(data) ~= "table" then
			return
		end
		if type(data.HitboxScale) == "number" then
			UtilityExtrasUI.ScaleSlider.SetValueSilent(data.HitboxScale)
		end
		if type(data.HitboxTransparency) == "number" then
			UtilityExtrasUI.TransparencySlider.SetValueSilent(data.HitboxTransparency)
		end
		setHitboxFriends(data.HitboxFriends == true)
		setHitboxEnabled(data.HitboxEnabled == true)
		if data.SpeedValue ~= nil then
			setSpeedValue(data.SpeedValue)
		end
		setSpeedEnabled(data.SpeedBoost == true)
		if data.Noclip ~= nil then
			setNoclipEnabled(data.Noclip == true)
		end
	end

	api.SetSpeedValue = setSpeedValue
	api.GetSpeedValue = function()
		return SPEED
	end
	api.SetNoclip = setNoclipEnabled
	api.GetNoclip = function()
		return noclipEnabled
	end

	api.Reset = function()
		UtilityExtrasUI.ScaleSlider.SetValueSilent(1.5)
		UtilityExtrasUI.TransparencySlider.SetValueSilent(0.85)
		setHitboxFriends(false)
		setHitboxEnabled(false)
		setSpeedEnabled(false)
		setNoclipEnabled(false)
	end

	refreshHitboxUI()
	updateToggle(UtilityExtrasUI.Speed, false)

	return api
end)()


function animateKeyButton(data)

	TweenService:Create(
		data.KeyScale,
		BUTTON_TWEEN,
		{
			Scale = 0.92
		}
	):Play()

	TweenService:Create(
		data.KeyButton,
		BUTTON_TWEEN,
		{
			BackgroundColor3 =
				Color3.fromRGB(
					60,
					63,
					75
				)
		}
	):Play()

	task.delay(
		0.12,
		function()

			if not data.KeyScale.Parent then
				return
			end

			TweenService:Create(
				data.KeyScale,
				BUTTON_TWEEN,
				{
					Scale = 1
				}
			):Play()

			TweenService:Create(
				data.KeyButton,
				BUTTON_TWEEN,
				{
					BackgroundColor3 =
						Color3.fromRGB(
							42,
							44,
							53
						)
				}
			):Play()
		end
	)
end


function updateStatusDot()

	local active =
		cursorEnabled
		or shiftlockEnabled

	local color

	if active then

		color =
			Color3.fromRGB(
				50,
				220,
				125
			)

	else

		color =
			Color3.fromRGB(
				105,
				108,
				120
			)
	end

	TweenService:Create(
		StatusDot,
		TOGGLE_TWEEN,
		{
			BackgroundColor3 =
				color
		}
	):Play()
end


function getHead(character)

	if not character then
		return nil
	end

	head =
		character:
			FindFirstChild(
				"Head"
			)

	if head
		and head:IsA("BasePart") then

		return head
	end

	return nil
end

function getRoot(character)

	if not character then
		return nil
	end

	root =
		character:
			FindFirstChild(
				"HumanoidRootPart"
			)

	if root
		and root:IsA("BasePart") then

		return root
	end

	return nil
end


function getWorldDistance(character)

	local myCharacter =
		LocalPlayer.Character

	if not myCharacter
		or not character then

		return math.huge
	end

	myRoot =
		getRoot(
			myCharacter
		)

	targetRoot =
		getRoot(
			character
		)

	if not myRoot
		or not targetRoot then

		return math.huge
	end

	return (
		targetRoot.Position
		- myRoot.Position
	).Magnitude
end


function getScreenPosition(character)

	Camera =
		Workspace.CurrentCamera

	if not Camera then
		return nil
	end

	head =
		getHead(
			character
		)

	if not head then
		return nil
	end

	position,
		onScreen =
			Camera:
				WorldToViewportPoint(
					head.Position
				)

	if not onScreen
		or position.Z <= 0 then

		return nil
	end

	return Vector2.new(
		position.X,
		position.Y
	)
end


function getScreenCenter()

	Camera =
		Workspace.CurrentCamera

	if not Camera then
		return Vector2.zero
	end

	return Vector2.new(
		Camera.ViewportSize.X / 2,
		Camera.ViewportSize.Y / 2
	)
end


function hasLineOfSight(character, head)

	if not WALL_CHECK then
		return true
	end

	if not Camera or not character or not head then
		return false
	end

	origin = Camera.CFrame.Position
	direction = head.Position - origin

	if direction.Magnitude <= 0.001 then
		return true
	end

	params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true

	ignore = {}
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = ignore

	result = Workspace:Raycast(
		origin,
		direction,
		params
	)

	if not result then
		return true
	end

	return result.Instance:IsDescendantOf(character)
end


function isBaseTargetValid(
	player,
	maxDistance
)

	if not player
		or player == LocalPlayer then

		return false
	end

	if isFriend(player) then
		return false
	end

	character =
		player.Character

	if not character
		or not character.Parent then

		return false
	end

	humanoid =
		character:
			FindFirstChildOfClass(
				"Humanoid"
			)

	head =
		getHead(
			character
		)

	if not humanoid
		or humanoid.Health <= 0
		or not head then

		return false
	end

	if not hasLineOfSight(character, head) then
		return false
	end

	if getWorldDistance(character) > maxDistance then
		return false
	end

	-- no exigir onScreen estricto (rompe aim cuando el target está al borde)
	return true
end


function isCursorTargetValid(player)
	local maxDistance = UNLIMITED_DISTANCE and math.huge or CURSOR_MAX_DISTANCE
	if not player or player == LocalPlayer then return false end
	if isFriend(player) then return false end
	local character = player.Character
	if not character or not character.Parent then return false end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = getHead(character)
	if not humanoid or humanoid.Health <= 0 or not head then return false end
	if getWorldDistance(character) > maxDistance then return false end
	if not hasLineOfSight(character, head) then return false end

	local cam = Workspace.CurrentCamera
	if not cam then return false end
	local sp, onScreen = cam:WorldToViewportPoint(head.Position)
	if sp.Z <= 0 then return false end
	-- FOV desde el CENTRO de pantalla (auto-aim real)
	local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local screenPos = Vector2.new(sp.X, sp.Y)
	local dist = (screenPos - center).Magnitude
	local fov = tonumber(CURSOR_FOV_RADIUS) or 250
	return dist <= fov
end


function findCursorTarget()

	local bestCharacter = nil

	local bestWorldDistance =
		math.huge

	local bestScreenDistance =
		math.huge

	local mousePosition =
		UserInputService:
			GetMouseLocation()

	for _, player in ipairs(
		Players:GetPlayers()
	) do

		if isCursorTargetValid(
			player
		) then

			local character =
				player.Character

			local worldDistance =
				getWorldDistance(
					character
				)

			local screenPosition =
				getScreenPosition(
					character
				)

			local screenDistance =
				(
					screenPosition
					- mousePosition
				).Magnitude


			if worldDistance
				< bestWorldDistance then

				bestCharacter =
					character

				bestWorldDistance =
					worldDistance

				bestScreenDistance =
					screenDistance

			elseif math.abs(
				worldDistance
				- bestWorldDistance
			) <= 1
				and screenDistance
					< bestScreenDistance then

				bestCharacter =
					character

				bestWorldDistance =
					worldDistance

				bestScreenDistance =
					screenDistance
			end
		end
	end

	return bestCharacter,
		bestWorldDistance
end


function validateCursorTarget()

	if not cursorTarget then
		return false
	end

	player =
		Players:
			GetPlayerFromCharacter(
				cursorTarget
			)

	if not player
		or not isCursorTargetValid(
			player
		) then

		cursorTarget = nil

		return false
	end

	return true
end


function updateCursorTarget()

	local closestTarget,
		closestDistance =
			findCursorTarget()

	if not closestTarget then

		cursorTarget = nil
		return
	end

	if not validateCursorTarget() then

		cursorTarget =
			closestTarget

		return
	end

	if closestTarget ==
		cursorTarget then

		return
	end

	currentDistance =
		getWorldDistance(
			cursorTarget
		)

	if closestDistance
		+ CURSOR_SWITCH_MARGIN
		< currentDistance then

		cursorTarget =
			closestTarget
	end
end


function isShiftTargetValid(player)
	local maxDistance = UNLIMITED_DISTANCE and math.huge or SHIFT_MAX_DISTANCE
	if not player or player == LocalPlayer then return false end
	if isFriend(player) then return false end
	local character = player.Character
	if not character then return false end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = getHead(character)
	if not humanoid or humanoid.Health <= 0 or not head then return false end
	if getWorldDistance(character) > maxDistance then return false end
	if not hasLineOfSight(character, head) then return false end
	local cam = Workspace.CurrentCamera
	if not cam then return false end
	local sp, onScreen = cam:WorldToViewportPoint(head.Position)
	if sp.Z <= 0 then return false end
	local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	local dist = (Vector2.new(sp.X, sp.Y) - center).Magnitude
	return dist <= (tonumber(SHIFT_FOV_RADIUS) or 280)
end


function findShiftTarget()

	local closestCharacter = nil

	local closestWorldDistance =
		math.huge

	local closestScreenDistance =
		math.huge

	local screenCenter =
		getScreenCenter()

	for _, player in ipairs(
		Players:GetPlayers()
	) do

		if isShiftTargetValid(
			player
		) then

			local character =
				player.Character

			local worldDistance =
				getWorldDistance(
					character
				)

			local screenPosition =
				getScreenPosition(
					character
				)

			if screenPosition then

				local screenDistance =
					(
						screenPosition
						- screenCenter
					).Magnitude


				if worldDistance
					< closestWorldDistance then

					closestCharacter =
						character

					closestWorldDistance =
						worldDistance

					closestScreenDistance =
						screenDistance

				elseif math.abs(
					worldDistance
					- closestWorldDistance
				) <= 1
					and screenDistance
						< closestScreenDistance then

					closestCharacter =
						character

					closestWorldDistance =
						worldDistance

					closestScreenDistance =
						screenDistance
				end
			end
		end
	end

	return closestCharacter,
		closestWorldDistance
end


function validateShiftTarget()

	if not shiftTarget then
		return false
	end

	player =
		Players:
			GetPlayerFromCharacter(
				shiftTarget
			)

	if not player
		or not isShiftTargetValid(
			player
		) then

		shiftTarget = nil

		return false
	end

	return true
end


function updateShiftTarget()

	local closestTarget,
		closestDistance =
			findShiftTarget()

	if not closestTarget then

		shiftTarget = nil
		return
	end

	if not validateShiftTarget() then

		shiftTarget =
			closestTarget

		return
	end

	if closestTarget ==
		shiftTarget then

		return
	end

	currentDistance =
		getWorldDistance(
			shiftTarget
		)

	if closestDistance
		+ SHIFT_SWITCH_MARGIN
		< currentDistance then

		shiftTarget =
			closestTarget
	end
end


function setCursorAimbot(state)
	cursorEnabled = state == true
	if cursorEnabled then
		cursorTarget = select(1, findCursorTarget())
	else
		cursorTarget = nil
	end
	pcall(function()
		if CursorUI then updateToggle(CursorUI, cursorEnabled) end
	end)
	pcall(updateStatusDot)
end

function setShiftAimbot(state)
	shiftlockEnabled = state == true
	if shiftlockEnabled then
		shiftTarget = select(1, findShiftTarget())
	else
		shiftTarget = nil
	end
	pcall(function()
		if ShiftUI then updateToggle(ShiftUI, shiftlockEnabled) end
	end)
	pcall(updateStatusDot)
end


function setConfigButtonFeedback(button, message, success)
	local oldText = button.Text
	button.Text = message
	button.TextColor3 = success
		and Color3.fromRGB(110, 225, 155)
		or Color3.fromRGB(235, 120, 120)

	task.delay(1.2, function()
		if button and button.Parent then
			button.Text = oldText
			button.TextColor3 = Color3.fromRGB(242, 242, 246)
		end
	end)
end

function filesystemAvailable()
	return type(writefile) == "function"
		and type(readfile) == "function"
		and type(isfile) == "function"
end

function getSavedConfigData()
	local extra = ExtraUtilitySystems.GetConfig()
	return {
		CursorKey = CURSOR_KEY.Name,
		ShiftKey = SHIFTLOCK_KEY.Name,
		MenuKey = MENU_KEY.Name,
		CursorEnabled = cursorEnabled,
		ShiftEnabled = shiftlockEnabled,
		AimFriends = AIM_FRIENDS,
		UnlimitedDistance = UNLIMITED_DISTANCE,
		WallCheck = WALL_CHECK,
		HitboxEnabled = extra.HitboxEnabled,
		HitboxFriends = extra.HitboxFriends,
		HitboxScale = extra.HitboxScale,
		HitboxTransparency = extra.HitboxTransparency,
		SpeedBoost = extra.SpeedBoost
	}
end

function saveConfig()
	if not filesystemAvailable() then
		setConfigButtonFeedback(SaveConfigButton, "Archivos no disponibles", false)
		return
	end

	ok = pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(getSavedConfigData()))
	end)

	setConfigButtonFeedback(
		SaveConfigButton,
		ok and "Configuracion guardada" or "Error al guardar",
		ok
	)
end

function enumKeyFromName(name, fallback)
	if type(name) ~= "string" then
		return fallback
	end

	ok, item = pcall(function()
		return Enum.KeyCode[name]
	end)

	if ok and item then
		return item
	end

	return fallback
end

function applyConfig(data)
	if type(data) ~= "table" then
		return false
	end

	CURSOR_KEY = enumKeyFromName(data.CursorKey, CURSOR_KEY)
	SHIFTLOCK_KEY = enumKeyFromName(data.ShiftKey, SHIFTLOCK_KEY)
	MENU_KEY = enumKeyFromName(data.MenuKey, MENU_KEY)

	AIM_FRIENDS = data.AimFriends == true
	UNLIMITED_DISTANCE = data.UnlimitedDistance == true
	WALL_CHECK = data.WallCheck == true

	CursorUI.KeyButton.Text = CURSOR_KEY.Name
	ShiftUI.KeyButton.Text = SHIFTLOCK_KEY.Name
	MenuKeyUI.KeyButton.Text = MENU_KEY.Name

	updateToggle(FriendsUI, AIM_FRIENDS)
	updateToggle(DistanceUI, UNLIMITED_DISTANCE)
	updateToggle(WallCheckUI, WALL_CHECK)
	ExtraUtilitySystems.ApplyConfig(data)

	cursorTarget = nil
	shiftTarget = nil

	setCursorAimbot(data.CursorEnabled == true)
	setShiftAimbot(data.ShiftEnabled == true)

	return true
end

function loadConfig()
	if not filesystemAvailable() then
		setConfigButtonFeedback(LoadConfigButton, "Archivos no disponibles", false)
		return
	end

	if not isfile(CONFIG_FILE) then
		setConfigButtonFeedback(LoadConfigButton, "No hay configuracion", false)
		return
	end

	ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)

	if ok and applyConfig(data) then
		setConfigButtonFeedback(LoadConfigButton, "Configuracion cargada", true)
	else
		setConfigButtonFeedback(LoadConfigButton, "Config invalida", false)
	end
end

function clearConfig()
	CURSOR_KEY = DEFAULT_CURSOR_KEY
	SHIFTLOCK_KEY = DEFAULT_SHIFTLOCK_KEY
	MENU_KEY = DEFAULT_MENU_KEY
	AIM_FRIENDS = false
	UNLIMITED_DISTANCE = false
	WALL_CHECK = false

	CursorUI.KeyButton.Text = CURSOR_KEY.Name
	ShiftUI.KeyButton.Text = SHIFTLOCK_KEY.Name
	MenuKeyUI.KeyButton.Text = MENU_KEY.Name

	updateToggle(FriendsUI, false)
	updateToggle(DistanceUI, false)
	updateToggle(WallCheckUI, false)
	ExtraUtilitySystems.Reset()
	setCursorAimbot(false)
	setShiftAimbot(false)

	cursorTarget = nil
	shiftTarget = nil

	local deleted = true
	if type(isfile) == "function" and isfile(CONFIG_FILE) then
		if type(delfile) == "function" then
			deleted = pcall(function()
				delfile(CONFIG_FILE)
			end)
		elseif type(writefile) == "function" then
			deleted = pcall(function()
				writefile(CONFIG_FILE, "")
			end)
		end
	end

	setConfigButtonFeedback(
		ClearConfigButton,
		deleted and "Configuracion limpiada" or "No se pudo limpiar",
		deleted
	)
end

SaveConfigButton.MouseButton1Click:Connect(saveConfig)
LoadConfigButton.MouseButton1Click:Connect(loadConfig)
ClearConfigButton.MouseButton1Click:Connect(clearConfig)


CursorUI.Row.MouseButton1Click:
	Connect(function()

		if waitingForKey then
			return
		end

		setCursorAimbot(
			not cursorEnabled
		)
	end)

ShiftUI.Row.MouseButton1Click:
	Connect(function()

		if waitingForKey then
			return
		end

		setShiftAimbot(
			not shiftlockEnabled
		)
	end)

FriendsUI.Row.MouseButton1Click:
	Connect(function()

		if waitingForKey then
			return
		end

		AIM_FRIENDS =
			not AIM_FRIENDS

		cursorTarget = nil
		shiftTarget = nil

		updateToggle(
			FriendsUI,
			AIM_FRIENDS
		)
	end)

DistanceUI.Row.MouseButton1Click:
	Connect(function()

		if waitingForKey then
			return
		end

		UNLIMITED_DISTANCE =
			not UNLIMITED_DISTANCE

		cursorTarget = nil
		shiftTarget = nil

		updateToggle(
			DistanceUI,
			UNLIMITED_DISTANCE
		)
	end)

WallCheckUI.Row.MouseButton1Click:
	Connect(function()

		if waitingForKey then
			return
		end

		WALL_CHECK = not WALL_CHECK

		cursorTarget = nil
		shiftTarget = nil

		updateToggle(
			WallCheckUI,
			WALL_CHECK
		)
	end)


hiddenTextState = setmetatable({}, {__mode = "k"})
nameFriendCache = {}
nameTrackedPlayers = {}

function restoreHiddenText()
	for label, state in pairs(hiddenTextState) do
		if label and label.Parent then
			label.TextTransparency = state.TextTransparency
			label.TextStrokeTransparency = state.TextStrokeTransparency
		end
		hiddenTextState[label] = nil
	end
end

function hideNameLabel(label)
	if not label:IsA("TextLabel") then
		return
	end

	if not hiddenTextState[label] then
		hiddenTextState[label] = {
			TextTransparency = label.TextTransparency,
			TextStrokeTransparency = label.TextStrokeTransparency
		}
	end

	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
end

function actualFriend(player)
	if player == LocalPlayer then
		return false
	end

	if nameFriendCache[player] ~= nil then
		return nameFriendCache[player]
	end

	return false
end

function shouldHideNameFor(player)
	if player == LocalPlayer then
		return HIDE_OWN_NAME
	end

	return HIDE_OWN_NAME
		and HIDE_FRIEND_NAMES
		and actualFriend(player)
end

function hideCharacterName(player, character)
	if not shouldHideNameFor(player) then
		return
	end

	head = character:FindFirstChild("Head")
	if not head then
		return
	end

	for _, object in ipairs(head:GetDescendants()) do
		if object:IsA("TextLabel") then
			hideNameLabel(object)
		end
	end
end

function refreshHiddenNames()
	restoreHiddenText()

	if not HIDE_OWN_NAME then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			hideCharacterName(player, player.Character)
		end
	end
end

function watchNameCharacter(player, character)
	task.spawn(function()
		local head = character:WaitForChild("Head", 10)
		if not head then
			return
		end

		if shouldHideNameFor(player) then
			for _, object in ipairs(head:GetDescendants()) do
				if object:IsA("TextLabel") then
					hideNameLabel(object)
				end
			end
		end

		head.DescendantAdded:Connect(function(object)
			if object:IsA("TextLabel")
				and shouldHideNameFor(player) then
				hideNameLabel(object)
			end
		end)
	end)
end

function setupNamePlayer(player)
	if nameTrackedPlayers[player] then
		return
	end

	nameTrackedPlayers[player] = true

	if player ~= LocalPlayer then
		nameFriendCache[player] = false

		task.spawn(function()
			local success, result = pcall(function()
				return LocalPlayer:IsFriendsWithAsync(player.UserId)
			end)

			if player.Parent then
				nameFriendCache[player] = success and result or false
				refreshHiddenNames()
			end
		end)
	end

	if player.Character then
		watchNameCharacter(player, player.Character)
	end

	player.CharacterAdded:Connect(function(character)
		watchNameCharacter(player, character)
	end)
end

for _, player in ipairs(Players:GetPlayers()) do
	setupNamePlayer(player)
end

Players.PlayerAdded:Connect(setupNamePlayer)

Players.PlayerRemoving:Connect(function(player)
	nameFriendCache[player] = nil
	nameTrackedPlayers[player] = nil
end)

function setHideNameMoreVisible(state)
	if state then
		HideNameMoreButton.Visible = true

		TweenService:Create(
			HideNameMoreButton,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = UDim2.new(1, 0, 0, 40)}
		):Play()
	else
		hideNameMoreOpen = false
		HideNameMoreButton.Text = "Ver mas   ▼"

		TweenService:Create(
			HideNameMoreContainer,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = UDim2.new(1, 0, 0, 0)}
		):Play()

		local tween = TweenService:Create(
			HideNameMoreButton,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{Size = UDim2.new(1, 0, 0, 0)}
		)
		tween:Play()

		task.delay(0.18, function()
			if HideNameMoreButton and HideNameMoreButton.Parent
				and not HIDE_OWN_NAME then
				HideNameMoreButton.Visible = false
			end
		end)
	end
end

HideNameUI.Row.MouseButton1Click:Connect(function()
	if waitingForKey then
		return
	end

	HIDE_OWN_NAME = not HIDE_OWN_NAME

	if not HIDE_OWN_NAME then
		HIDE_FRIEND_NAMES = false
		updateToggle(HideFriendsUI, false)
	end

	updateToggle(HideNameUI, HIDE_OWN_NAME)
	setHideNameMoreVisible(HIDE_OWN_NAME)
	refreshHiddenNames()
end)

HideNameMoreButton.MouseButton1Click:Connect(function()
	if not HIDE_OWN_NAME or waitingForKey then
		return
	end

	hideNameMoreOpen = not hideNameMoreOpen

	HideNameMoreButton.Text = hideNameMoreOpen
		and "Ver menos   ▲"
		or "Ver mas   ▼"

	TweenService:Create(
		HideNameMoreContainer,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{Size = UDim2.new(1, 0, 0, hideNameMoreOpen and 56 or 0)}
	):Play()
end)

HideFriendsUI.Row.MouseButton1Click:Connect(function()
	if not HIDE_OWN_NAME or waitingForKey then
		return
	end

	HIDE_FRIEND_NAMES = not HIDE_FRIEND_NAMES
	updateToggle(HideFriendsUI, HIDE_FRIEND_NAMES)
	refreshHiddenNames()
end)


InventoryPlayerGui = LocalPlayer:WaitForChild("PlayerGui")
InventoryBackpack = LocalPlayer:WaitForChild("Backpack")
InventoryCurrentCharacter = LocalPlayer.Character

OldInventoryGui = InventoryPlayerGui:FindFirstChild("H4CKInventoryUI")
if OldInventoryGui then
	OldInventoryGui:Destroy()
end

InventoryGui = Instance.new("ScreenGui")
InventoryGui.Name = "H4CKInventoryUI"
InventoryGui.ResetOnSpawn = false
InventoryGui.IgnoreGuiInset = true
InventoryGui.DisplayOrder = 999998
InventoryGui.Parent = InventoryPlayerGui

InventoryMain = Instance.new("Frame")
InventoryMain.Name = "Main"
InventoryMain.Size = UDim2.fromOffset(520, 360)
InventoryMain.Position = UDim2.new(0.5, -260, 0.5, -180)
InventoryMain.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
InventoryMain.BackgroundTransparency = 0.08
InventoryMain.BorderSizePixel = 0
InventoryMain.Active = true
InventoryMain.Visible = false
InventoryMain.Parent = InventoryGui

InventoryMainCorner = Instance.new("UICorner")
InventoryMainCorner.CornerRadius = UDim.new(0, 8)
InventoryMainCorner.Parent = InventoryMain

InventoryMainStroke = Instance.new("UIStroke")
InventoryMainStroke.Color = Color3.fromRGB(75, 75, 85)
InventoryMainStroke.Thickness = 1
InventoryMainStroke.Parent = InventoryMain

InventoryTopBar = Instance.new("Frame")
InventoryTopBar.Size = UDim2.new(1, 0, 0, 48)
InventoryTopBar.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
InventoryTopBar.BorderSizePixel = 0
InventoryTopBar.Active = true
InventoryTopBar.Parent = InventoryMain

InventoryTopCorner = Instance.new("UICorner")
InventoryTopCorner.CornerRadius = UDim.new(0, 8)
InventoryTopCorner.Parent = InventoryTopBar

InventoryTitle = Instance.new("TextLabel")
InventoryTitle.Size = UDim2.new(0, 210, 1, 0)
InventoryTitle.Position = UDim2.fromOffset(14, 0)
InventoryTitle.BackgroundTransparency = 1
InventoryTitle.Text = "H4CK BYPASS INV"
InventoryTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
InventoryTitle.TextSize = 18
InventoryTitle.Font = Enum.Font.GothamBold
InventoryTitle.TextXAlignment = Enum.TextXAlignment.Left
InventoryTitle.Parent = InventoryTopBar

InventorySearch = Instance.new("TextBox")
InventorySearch.Size = UDim2.fromOffset(235, 32)
InventorySearch.Position = UDim2.new(1, -280, 0.5, -16)
InventorySearch.BackgroundColor3 = Color3.fromRGB(48, 48, 55)
InventorySearch.BorderSizePixel = 0
InventorySearch.Text = ""
InventorySearch.PlaceholderText = "Search"
InventorySearch.TextColor3 = Color3.fromRGB(255, 255, 255)
InventorySearch.PlaceholderColor3 = Color3.fromRGB(180, 180, 185)
InventorySearch.TextSize = 14
InventorySearch.Font = Enum.Font.Gotham
InventorySearch.ClearTextOnFocus = false
InventorySearch.Parent = InventoryTopBar

InventorySearchCorner = Instance.new("UICorner")
InventorySearchCorner.CornerRadius = UDim.new(0, 6)
InventorySearchCorner.Parent = InventorySearch

InventoryClose = Instance.new("TextButton")
InventoryClose.Size = UDim2.fromOffset(32, 32)
InventoryClose.Position = UDim2.new(1, -40, 0.5, -16)
InventoryClose.BackgroundColor3 = Color3.fromRGB(165, 48, 58)
InventoryClose.BorderSizePixel = 0
InventoryClose.Text = "×"
InventoryClose.TextColor3 = Color3.fromRGB(255, 255, 255)
InventoryClose.TextSize = 22
InventoryClose.Font = Enum.Font.GothamBold
InventoryClose.Parent = InventoryTopBar

InventoryCloseCorner = Instance.new("UICorner")
InventoryCloseCorner.CornerRadius = UDim.new(0, 6)
InventoryCloseCorner.Parent = InventoryClose

InventoryToolList = Instance.new("ScrollingFrame")
InventoryToolList.Name = "ToolGrid"
InventoryToolList.Size = UDim2.new(1, -20, 1, -70)
InventoryToolList.Position = UDim2.fromOffset(10, 58)
InventoryToolList.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
InventoryToolList.BackgroundTransparency = 0.15
InventoryToolList.BorderSizePixel = 0
InventoryToolList.ScrollBarThickness = 5
InventoryToolList.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 110)
InventoryToolList.AutomaticCanvasSize = Enum.AutomaticSize.Y
InventoryToolList.CanvasSize = UDim2.new()
InventoryToolList.Parent = InventoryMain

InventoryListCorner = Instance.new("UICorner")
InventoryListCorner.CornerRadius = UDim.new(0, 7)
InventoryListCorner.Parent = InventoryToolList

InventoryPadding = Instance.new("UIPadding")
InventoryPadding.PaddingTop = UDim.new(0, 8)
InventoryPadding.PaddingBottom = UDim.new(0, 8)
InventoryPadding.PaddingLeft = UDim.new(0, 8)
InventoryPadding.PaddingRight = UDim.new(0, 8)
InventoryPadding.Parent = InventoryToolList

InventoryGrid = Instance.new("UIGridLayout")
InventoryGrid.CellSize = UDim2.fromOffset(62, 62)
InventoryGrid.CellPadding = UDim2.fromOffset(6, 6)
InventoryGrid.SortOrder = Enum.SortOrder.LayoutOrder
InventoryGrid.Parent = InventoryToolList

InventoryEmpty = Instance.new("TextLabel")
InventoryEmpty.Size = UDim2.new(1, 0, 0, 40)
InventoryEmpty.Position = UDim2.fromOffset(0, 110)
InventoryEmpty.BackgroundTransparency = 1
InventoryEmpty.Text = "No tienes herramientas"
InventoryEmpty.TextColor3 = Color3.fromRGB(150, 150, 160)
InventoryEmpty.TextSize = 14
InventoryEmpty.Font = Enum.Font.Gotham
InventoryEmpty.Visible = false
InventoryEmpty.Parent = InventoryMain

InventoryEntries = {}
InventoryCharacterConnections = {}
InventorySearchText = ""

function inventoryToolValid(tool)
	if not tool or not tool.Parent then
		return false
	end

	return tool.Parent == InventoryBackpack
		or (InventoryCurrentCharacter and tool.Parent == InventoryCurrentCharacter)
end

function inventoryEquipped(tool)
	return InventoryCurrentCharacter
		and tool.Parent == InventoryCurrentCharacter
end

function updateInventoryEntry(tool)
	local entry = InventoryEntries[tool]
	if not entry then
		return
	end

	equipped = inventoryEquipped(tool)

	entry.Button.BackgroundColor3 =
		equipped
		and Color3.fromRGB(55, 120, 85)
		or Color3.fromRGB(45, 45, 50)

	entry.Stroke.Color =
		equipped
		and Color3.fromRGB(0, 255, 120)
		or Color3.fromRGB(80, 80, 90)

	entry.Stroke.Thickness = equipped and 2 or 1

	if entry.Name and entry.Name.Parent then
		entry.Name.Text = tool.Name
	end

	if entry.Icon and entry.Icon.Parent then
		entry.Icon.Image = tool.TextureId or ""
	end
end

function applyInventorySearch()
	InventorySearchText = string.lower(InventorySearch.Text)

	local total = 0
	local visible = 0

	for tool, entry in pairs(InventoryEntries) do
		if inventoryToolValid(tool) then
			total += 1

			local matches =
				InventorySearchText == ""
				or string.find(
					string.lower(tool.Name),
					InventorySearchText,
					1,
					true
				) ~= nil

			entry.Button.Visible = matches

			if matches then
				visible += 1
			end
		end
	end

	if total == 0 then
		InventoryEmpty.Text = "No tienes herramientas"
		InventoryEmpty.Visible = true
	elseif visible == 0 then
		InventoryEmpty.Text = "No se encontraron resultados"
		InventoryEmpty.Visible = true
	else
		InventoryEmpty.Visible = false
	end
end

function createInventoryEntry(tool)
	if InventoryEntries[tool] then
		updateInventoryEntry(tool)
		return
	end

	Button = Instance.new("TextButton")
	Button.Name = "Slot_" .. tool.Name
	Button.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
	Button.BorderSizePixel = 0
	Button.Text = ""
	Button.AutoButtonColor = true
	Button.Parent = InventoryToolList

	Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 4)
	Corner.Parent = Button

	Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(80, 80, 90)
	Stroke.Thickness = 1
	Stroke.Parent = Button

	Icon = Instance.new("ImageLabel")
	Icon.Size = UDim2.new(1, -12, 1, -24)
	Icon.Position = UDim2.fromOffset(6, 4)
	Icon.BackgroundTransparency = 1
	Icon.ScaleType = Enum.ScaleType.Fit
	Icon.Image = tool.TextureId or ""
	Icon.Parent = Button

	Name = Instance.new("TextLabel")
	Name.Size = UDim2.new(1, -6, 0, 18)
	Name.Position = UDim2.new(0, 3, 1, -20)
	Name.BackgroundTransparency = 1
	Name.Text = tool.Name
	Name.TextColor3 = Color3.fromRGB(245, 245, 245)
	Name.TextSize = 9
	Name.Font = Enum.Font.Gotham
	Name.TextWrapped = true
	Name.Parent = Button

	InventoryEntries[tool] = {
		Button = Button,
		Stroke = Stroke,
		Icon = Icon,
		Name = Name
	}

	Button.MouseButton1Click:Connect(function()
		local character = LocalPlayer.Character
		if not character then
			return
		end

		humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end

		if tool.Parent == character then
			humanoid:UnequipTools()
		elseif tool.Parent == InventoryBackpack then
			humanoid:EquipTool(tool)
		end
	end)

	updateInventoryEntry(tool)
	applyInventorySearch()
end

function removeInventoryEntry(tool)
	local entry = InventoryEntries[tool]
	if not entry then
		return
	end

	if entry.Button then
		entry.Button:Destroy()
	end

	InventoryEntries[tool] = nil
	applyInventorySearch()
end

function inventoryToolAdded(object)
	if not object:IsA("Tool") then
		return
	end

	if InventoryEntries[object] then
		updateInventoryEntry(object)
	else
		createInventoryEntry(object)
	end

	applyInventorySearch()
end

function inventoryToolRemoved(object)
	if not object:IsA("Tool") then
		return
	end

	task.defer(function()
		if inventoryToolValid(object) then
			updateInventoryEntry(object)
		else
			removeInventoryEntry(object)
		end
	end)
end

function scanH4CKInventory()
	for _, object in ipairs(InventoryBackpack:GetChildren()) do
		if object:IsA("Tool") then
			createInventoryEntry(object)
		end
	end

	if InventoryCurrentCharacter then
		for _, object in ipairs(InventoryCurrentCharacter:GetChildren()) do
			if object:IsA("Tool") then
				createInventoryEntry(object)
			end
		end
	end

	applyInventorySearch()
end

function disconnectInventoryCharacterConnections()
	for _, connection in ipairs(InventoryCharacterConnections) do
		connection:Disconnect()
	end
	table.clear(InventoryCharacterConnections)
end

function setupInventoryCharacter(character)
	disconnectInventoryCharacterConnections()
	InventoryCurrentCharacter = character

	table.insert(
		InventoryCharacterConnections,
		character.ChildAdded:Connect(inventoryToolAdded)
	)

	table.insert(
		InventoryCharacterConnections,
		character.ChildRemoved:Connect(inventoryToolRemoved)
	)

	task.defer(function()
		for tool in pairs(InventoryEntries) do
			if inventoryToolValid(tool) then
				updateInventoryEntry(tool)
			else
				removeInventoryEntry(tool)
			end
		end

		scanH4CKInventory()
	end)
end

InventoryBackpack.ChildAdded:Connect(inventoryToolAdded)
InventoryBackpack.ChildRemoved:Connect(inventoryToolRemoved)

if LocalPlayer.Character then
	setupInventoryCharacter(LocalPlayer.Character)
else
	scanH4CKInventory()
end

LocalPlayer.CharacterAdded:Connect(function(character)
	task.wait(0.1)
	setupInventoryCharacter(character)
end)

InventorySearch:GetPropertyChangedSignal("Text"):Connect(
	applyInventorySearch
)

function setInventoryVisible(state)
	InventoryMain.Visible = state
	InventoryUI.Text = state
		and "Esconder inventario"
		or "Mostrar inventario"

	if state then
		scanH4CKInventory()
	end
end

InventoryUI.MouseButton1Click:Connect(function()
	setInventoryVisible(not InventoryMain.Visible)
end)

InventoryClose.MouseButton1Click:Connect(function()
	setInventoryVisible(false)
end)

InventoryDragging = false
InventoryDragStart = nil
InventoryStartPosition = nil

InventoryTopBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		InventoryDragging = true
		InventoryDragStart = input.Position
		InventoryStartPosition = InventoryMain.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not InventoryDragging then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseMovement then
		delta = input.Position - InventoryDragStart

		InventoryMain.Position = UDim2.new(
			InventoryStartPosition.X.Scale,
			InventoryStartPosition.X.Offset + delta.X,
			InventoryStartPosition.Y.Scale,
			InventoryStartPosition.Y.Offset + delta.Y
		)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		InventoryDragging = false
	end
end)

H4CkAutoFarmFrame = nil
H4CkAutoFarmGui = nil
H4CkAutoFarmSetVisible = nil

function initH4CkAutoFarm()
local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer


local INTERACTION_COOLDOWN = 2.1
local WATER_WAIT = 20
local COOK_WAIT = 46

local ESTIMATED_TIME_PER_MARSHMALLOW = 70.7

local running = false


local cycleWater = nil
local cycleSugar = nil
local cycleGelatin = nil
local cycleEmptyBag = nil

local cycleStage = nil

local waterReadyAt = nil
local cookReadyAt = nil

local lastWaterAttempt = nil
local lastSugarAttempt = nil
local lastGelatinAttempt = nil
local lastBagAttempt = nil

local marshmallowCountBefore = 0

local marshmallowCountAtStop = nil

local estimatedRemaining = 0

local emptyBagsBeforeCycle = {}


local oldGui = CoreGui:FindFirstChild("H4CkAutoFarm")

if oldGui then
	oldGui:Destroy()
end


function pressE()

	VirtualInputManager:SendKeyEvent(
		true,
		Enum.KeyCode.E,
		false,
		game
	)

	task.wait(0.08)

	VirtualInputManager:SendKeyEvent(
		false,
		Enum.KeyCode.E,
		false,
		game
	)

end


function safeWait(seconds)

	local endTime = tick() + seconds

	while running and tick() < endTime do
		task.wait(0.1)
	end

end


function toolExists(tool)

	return tool ~= nil
		and tool.Parent ~= nil

end


function toolIs(tool, expectedName)

	return toolExists(tool)
		and tool.Name == expectedName

end


function getAllTools()

	local tools = {}

	local backpack = player:FindFirstChild("Backpack")
	local character = player.Character

	if backpack then

		for _, object in ipairs(backpack:GetChildren()) do

			if object:IsA("Tool") then
				table.insert(tools, object)
			end

		end

	end

	if character then

		for _, object in ipairs(character:GetChildren()) do

			if object:IsA("Tool") then
				table.insert(tools, object)
			end

		end

	end

	return tools

end


function countTool(name)

	local count = 0

	for _, tool in ipairs(getAllTools()) do

		if tool.Name == name then
			count += 1
		end

	end

	return count

end


function countContaining(text)

	local count = 0
	text = string.lower(text)

	for _, tool in ipairs(getAllTools()) do

		if string.find(
			string.lower(tool.Name),
			text,
			1,
			true
		) then

			count += 1

		end

	end

	return count

end


function getMarshmallowCount()

	return
		countContaining("small")
		+
		countContaining("medium")
		+
		countContaining("large")

end


function formatEstimatedTime(seconds)

	seconds =
		math.max(
			0,
			math.floor(seconds + 0.5)
		)

	local hours =
		math.floor(
			seconds / 3600
		)

	local minutes =
		math.floor(
			(seconds % 3600) / 60
		)

	local secs =
		seconds % 60

	if hours > 0 then

		return string.format(
			"%dh %02dm %02ds",
			hours,
			minutes,
			secs
		)

	elseif minutes > 0 then

		return string.format(
			"%dm %02ds",
			minutes,
			secs
		)

	else

		return string.format(
			"%ds",
			secs
		)

	end

end


function findOneTool(name)

	local backpack = player:FindFirstChild("Backpack")
	local character = player.Character

	if backpack then

		for _, tool in ipairs(backpack:GetChildren()) do

			if tool:IsA("Tool")
				and tool.Name == name then

				return tool

			end

		end

	end

	if character then

		for _, tool in ipairs(character:GetChildren()) do

			if tool:IsA("Tool")
				and tool.Name == name then

				return tool

			end

		end

	end

	return nil

end


function multiEquip(tool)

	if not toolExists(tool) then
		return false
	end

	character = player.Character

	if not character then
		return false
	end

	tool.Parent = character

	task.wait(0.05)

	return true

end


function unequipAll()

	local character = player.Character
	local backpack = player:FindFirstChild("Backpack")

	if not character or not backpack then
		return
	end

	for _, object in ipairs(character:GetChildren()) do

		if object:IsA("Tool") then
			object.Parent = backpack
		end

	end

end


function captureOldEmptyBags()

	emptyBagsBeforeCycle = {}

	for _, tool in ipairs(getAllTools()) do

		if tool.Name == "Empty Bag" then
			emptyBagsBeforeCycle[tool] = true
		end

	end

end


function findCycleEmptyBag()


	if cycleSugar
		and toolExists(cycleSugar)
		and cycleSugar.Name == "Empty Bag" then

		return cycleSugar

	end


	for _, tool in ipairs(getAllTools()) do

		if tool.Name == "Empty Bag"
			and not emptyBagsBeforeCycle[tool] then

			return tool

		end

	end

	return nil

end


gui = Instance.new("ScreenGui")

gui.Name = "H4CkAutoFarm"
gui.ResetOnSpawn = false
gui.Parent = CoreGui


function styleAutoFarmCard(card)

	card.BackgroundColor3 =
		Color3.fromRGB(29, 30, 37)

	card.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = Color3.fromRGB(55, 58, 69)
	cardStroke.Thickness = 1
	cardStroke.Transparency = 0.35
	cardStroke.Parent = card

end

function createAutoFarmSectionTitle(parent, text, position, size)

	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(118, 170, 255)
	label.TextSize = 9
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent

	return label

end


frame = Instance.new("Frame")

frame.Size = UDim2.new(0, 342, 0, 360)
frame.Position = UDim2.new(0.5, -171, 0.5, -180)
frame.BackgroundColor3 = Color3.fromRGB(20, 21, 27)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.ClipsDescendants = true
frame.Parent = gui

Instance.new(
	"UICorner",
	frame
).CornerRadius = UDim.new(0, 11)

stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(55, 58, 69)
stroke.Thickness = 1
stroke.Transparency = 0.15
stroke.Parent = frame


topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 58)
topBar.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
topBar.BorderSizePixel = 0
topBar.Parent = frame

accentLine = Instance.new("Frame")
accentLine.Size = UDim2.new(1, 0, 0, 2)
accentLine.Position = UDim2.new(0, 0, 1, -2)
accentLine.BackgroundColor3 = Color3.fromRGB(55, 135, 255)
accentLine.BorderSizePixel = 0
accentLine.Parent = topBar

title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -30, 0, 24)
title.Position = UDim2.fromOffset(15, 7)
title.BackgroundTransparency = 1
title.Text = "H4CK BYPASS Autofarm"
title.TextColor3 = Color3.fromRGB(245, 245, 248)
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = topBar

subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(1, -30, 0, 16)
subtitle.Position = UDim2.fromOffset(15, 31)
subtitle.BackgroundTransparency = 1
subtitle.Text = "Marshmallow production system"
subtitle.TextColor3 = Color3.fromRGB(128, 132, 145)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 9
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = topBar

statusDot = Instance.new("Frame")
statusDot.Size = UDim2.fromOffset(8, 8)
statusDot.Position = UDim2.new(1, -24, 0, 17)
statusDot.BackgroundColor3 = Color3.fromRGB(55, 135, 255)
statusDot.BorderSizePixel = 0
statusDot.Parent = topBar
Instance.new("UICorner", statusDot).CornerRadius = UDim.new(1, 0)


productionCard = Instance.new("Frame")
productionCard.Size = UDim2.new(0.5, -17, 0, 65)
productionCard.Position = UDim2.fromOffset(12, 70)
productionCard.Parent = frame
styleAutoFarmCard(productionCard)

createAutoFarmSectionTitle(
	productionCard,
	"PRODUCCION DISPONIBLE",
	UDim2.fromOffset(11, 8),
	UDim2.new(1, -22, 0, 13)
)

possibleLabel = Instance.new("TextLabel")
possibleLabel.Size = UDim2.new(1, -22, 0, 28)
possibleLabel.Position = UDim2.fromOffset(11, 25)
possibleLabel.BackgroundTransparency = 1
possibleLabel.Text = "Marshmallows disponibles: 0"
possibleLabel.TextColor3 = Color3.fromRGB(238, 240, 247)
possibleLabel.Font = Enum.Font.GothamBold
possibleLabel.TextSize = 11
possibleLabel.TextWrapped = true
possibleLabel.TextXAlignment = Enum.TextXAlignment.Left
possibleLabel.Parent = productionCard


timeCard = Instance.new("Frame")
timeCard.Size = UDim2.new(0.5, -17, 0, 65)
timeCard.Position = UDim2.new(0.5, 5, 0, 70)
timeCard.Parent = frame
styleAutoFarmCard(timeCard)

createAutoFarmSectionTitle(
	timeCard,
	"TIEMPO ESTIMADO",
	UDim2.fromOffset(11, 8),
	UDim2.new(1, -22, 0, 13)
)

estimatedTimeLabel = Instance.new("TextLabel")
estimatedTimeLabel.Size = UDim2.new(1, -22, 0, 28)
estimatedTimeLabel.Position = UDim2.fromOffset(11, 25)
estimatedTimeLabel.BackgroundTransparency = 1
estimatedTimeLabel.Text = "Tiempo estimado restante: 0s"
estimatedTimeLabel.TextColor3 = Color3.fromRGB(238, 240, 247)
estimatedTimeLabel.Font = Enum.Font.GothamSemibold
estimatedTimeLabel.TextSize = 10
estimatedTimeLabel.TextWrapped = true
estimatedTimeLabel.TextXAlignment = Enum.TextXAlignment.Left
estimatedTimeLabel.Parent = timeCard


materialsCard = Instance.new("Frame")
materialsCard.Size = UDim2.new(0.5, -17, 0, 105)
materialsCard.Position = UDim2.fromOffset(12, 145)
materialsCard.Parent = frame
styleAutoFarmCard(materialsCard)

createAutoFarmSectionTitle(
	materialsCard,
	"MATERIALES",
	UDim2.fromOffset(11, 8),
	UDim2.new(1, -22, 0, 13)
)

materialsLabel = Instance.new("TextLabel")
materialsLabel.Size = UDim2.new(1, -22, 1, -31)
materialsLabel.Position = UDim2.fromOffset(11, 28)
materialsLabel.BackgroundTransparency = 1
materialsLabel.TextColor3 = Color3.fromRGB(213, 218, 230)
materialsLabel.Font = Enum.Font.Gotham
materialsLabel.TextSize = 11
materialsLabel.TextXAlignment = Enum.TextXAlignment.Left
materialsLabel.TextYAlignment = Enum.TextYAlignment.Top
materialsLabel.Parent = materialsCard


resultsCard = Instance.new("Frame")
resultsCard.Size = UDim2.new(0.5, -17, 0, 105)
resultsCard.Position = UDim2.new(0.5, 5, 0, 145)
resultsCard.Parent = frame
styleAutoFarmCard(resultsCard)

createAutoFarmSectionTitle(
	resultsCard,
	"RESULTADOS",
	UDim2.fromOffset(11, 8),
	UDim2.new(1, -22, 0, 13)
)

resultsLabel = Instance.new("TextLabel")
resultsLabel.Size = UDim2.new(1, -22, 1, -31)
resultsLabel.Position = UDim2.fromOffset(11, 28)
resultsLabel.BackgroundTransparency = 1
resultsLabel.TextColor3 = Color3.fromRGB(213, 218, 230)
resultsLabel.Font = Enum.Font.Gotham
resultsLabel.TextSize = 11
resultsLabel.TextXAlignment = Enum.TextXAlignment.Left
resultsLabel.TextYAlignment = Enum.TextYAlignment.Top
resultsLabel.Parent = resultsCard


statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 38)
statusCard.Position = UDim2.fromOffset(12, 260)
statusCard.Parent = frame
styleAutoFarmCard(statusCard)

statusAccent = Instance.new("Frame")
statusAccent.Size = UDim2.fromOffset(3, 18)
statusAccent.Position = UDim2.fromOffset(10, 10)
statusAccent.BackgroundColor3 = Color3.fromRGB(55, 135, 255)
statusAccent.BorderSizePixel = 0
statusAccent.Parent = statusCard
Instance.new("UICorner", statusAccent).CornerRadius = UDim.new(1, 0)

statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -34, 1, 0)
statusLabel.Position = UDim2.fromOffset(22, 0)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Status: Idle"
statusLabel.TextColor3 = Color3.fromRGB(184, 188, 200)
statusLabel.Font = Enum.Font.GothamSemibold
statusLabel.TextSize = 10
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = statusCard


button = Instance.new("TextButton")
button.Size = UDim2.new(1, -24, 0, 40)
button.Position = UDim2.new(0, 12, 1, -52)
button.Text = "INICIAR AUTOFARM"
button.BackgroundColor3 = Color3.fromRGB(45, 105, 205)
button.TextColor3 = Color3.fromRGB(245, 247, 255)
button.Font = Enum.Font.GothamBold
button.TextSize = 11
button.BorderSizePixel = 0
button.AutoButtonColor = false
button.Parent = frame

Instance.new(
	"UICorner",
	button
).CornerRadius = UDim.new(0, 8)

buttonStroke = Instance.new("UIStroke")
buttonStroke.Color = Color3.fromRGB(80, 145, 255)
buttonStroke.Thickness = 1
buttonStroke.Transparency = 0.35
buttonStroke.Parent = button


function updateEstimatedTime()

	local estimatedSeconds =
		estimatedRemaining
		*
		ESTIMATED_TIME_PER_MARSHMALLOW

	estimatedTimeLabel.Text =
		"Tiempo estimado restante: "
		..
		formatEstimatedTime(
			estimatedSeconds
		)

end


function updateGUI()

	local water = countTool("Water")
	local sugar = countTool("Sugar Block Bag")
	local gelatin = countTool("Gelatin")

	local possible =
		math.min(
			water,
			sugar,
			gelatin
		)


	if not running
		and (not cycleStage or cycleStage == "NEW_CYCLE") then

		if estimatedRemaining ~= possible then
			estimatedRemaining = possible
			updateEstimatedTime()
		end
	end

	small =
		countContaining("small")

	medium =
		countContaining("medium")

	large =
		countContaining("large")


	possibleLabel.Text =
		"Marshmallows disponibles: "
		..
		possible


	materialsLabel.Text =
		"Water: "
		..
		water
		..
		"\nSugar Block Bag: "
		..
		sugar
		..
		"\nGelatin: "
		..
		gelatin


	resultsLabel.Text =
		"Small Marshmallow: "
		..
		small
		..
		"\nMedium Marshmallow: "
		..
		medium
		..
		"\nLarge Marshmallow: "
		..
		large

end


task.spawn(function()

	while gui.Parent do

		updateGUI()

		task.wait(0.4)

	end

end)


function interactionAttempt()

	if not running then
		return
	end

	pressE()

	safeWait(
		INTERACTION_COOLDOWN
	)

end


function createNewCycle()


	unequipAll()

	task.wait(0.1)


	captureOldEmptyBags()


	cycleWater =
		findOneTool("Water")

	cycleSugar =
		findOneTool("Sugar Block Bag")

	cycleGelatin =
		findOneTool("Gelatin")


	if not cycleWater
		or not cycleSugar
		or not cycleGelatin then

		cycleWater = nil
		cycleSugar = nil
		cycleGelatin = nil

		return false

	end


	cycleEmptyBag = nil


	marshmallowCountBefore =
		getMarshmallowCount()


	availableAfterReservation =
		math.min(
			countTool("Water"),
			countTool("Sugar Block Bag"),
			countTool("Gelatin")
		)

	estimatedRemaining =
		availableAfterReservation

	updateEstimatedTime()


	multiEquip(cycleWater)
	multiEquip(cycleSugar)
	multiEquip(cycleGelatin)


	cycleStage = "WATER"

	waterReadyAt = nil
	cookReadyAt = nil

	lastWaterAttempt = nil
	lastSugarAttempt = nil
	lastGelatinAttempt = nil
	lastBagAttempt = nil


	print("[AutoMS] =============================")
	print("[AutoMS] Nuevo ciclo")
	print("[AutoMS] Water:", cycleWater)
	print("[AutoMS] Sugar:", cycleSugar)
	print("[AutoMS] Gelatin:", cycleGelatin)
	print("[AutoMS] Tiempo estimado restante:", formatEstimatedTime(
		estimatedRemaining * ESTIMATED_TIME_PER_MARSHMALLOW
	))


	return true

end


function handleWater()

	statusLabel.Text =
		"Status: Water"


	if not toolIs(cycleWater, "Water") then

		print("[AutoMS] Water accepted")


		if lastWaterAttempt then

			waterReadyAt =
				lastWaterAttempt
				+
				WATER_WAIT

		else

			waterReadyAt =
				tick()
				+
				WATER_WAIT

		end


		cycleStage =
			"WATER_WAIT"


		return

	end


	multiEquip(cycleWater)


	lastWaterAttempt =
		tick()


	interactionAttempt()


	if not toolIs(cycleWater, "Water") then

		print("[AutoMS] Water accepted")


		waterReadyAt =
			lastWaterAttempt
			+
			WATER_WAIT


		cycleStage =
			"WATER_WAIT"

	end

end


function handleWaterWait()

	if not waterReadyAt then

		waterReadyAt =
			tick()
			+
			WATER_WAIT

	end


	remaining =
		waterReadyAt
		-
		tick()


	if remaining > 0 then

		statusLabel.Text =
			"Status: Water processing ("
			..
			math.ceil(remaining)
			..
			"s)"


		task.wait(0.2)

		return

	end


	cycleStage =
		"SUGAR"

end


function handleSugar()

	statusLabel.Text =
		"Status: Sugar Block Bag"


	if not toolIs(cycleSugar, "Sugar Block Bag") then

		if toolExists(cycleSugar)
			and cycleSugar.Name == "Empty Bag" then

			cycleEmptyBag =
				cycleSugar

		end


		print("[AutoMS] Sugar accepted")

		cycleStage =
			"GELATIN"

		return

	end


	multiEquip(cycleSugar)


	lastSugarAttempt =
		tick()


	interactionAttempt()


	if not toolIs(cycleSugar, "Sugar Block Bag") then

		if toolExists(cycleSugar)
			and cycleSugar.Name == "Empty Bag" then

			cycleEmptyBag =
				cycleSugar

		else

			cycleEmptyBag =
				findCycleEmptyBag()

		end


		print("[AutoMS] Sugar accepted")

		cycleStage =
			"GELATIN"

	end

end


function handleGelatin()

	statusLabel.Text =
		"Status: Gelatin"


	if not toolIs(cycleGelatin, "Gelatin") then

		print("[AutoMS] Gelatin accepted")


		if lastGelatinAttempt then

			cookReadyAt =
				lastGelatinAttempt
				+
				COOK_WAIT

		else

			cookReadyAt =
				tick()
				+
				COOK_WAIT

		end


		cycleStage =
			"COOKING"


		return

	end


	multiEquip(cycleGelatin)


	lastGelatinAttempt =
		tick()


	interactionAttempt()


	if not toolIs(cycleGelatin, "Gelatin") then

		print("[AutoMS] Gelatin accepted")
		print("[AutoMS] Cooking...")


		cookReadyAt =
			lastGelatinAttempt
			+
			COOK_WAIT


		cycleStage =
			"COOKING"

	end

end


function handleCooking()


	if not cookReadyAt then

		cookReadyAt =
			tick()
			+
			COOK_WAIT

	end


	remaining =
		cookReadyAt
		-
		tick()


	if remaining > 0 then

		statusLabel.Text =
			"Status: Cooking ("
			..
			math.ceil(remaining)
			..
			"s)"


		task.wait(0.2)

		return

	end


	print("[AutoMS] Cooking finished")


	cycleStage =
		"EMPTY_BAG"

end


function handleEmptyBag()

	statusLabel.Text =
		"Status: Empty Bag"


	if not toolIs(cycleEmptyBag, "Empty Bag") then

		cycleEmptyBag =
			findCycleEmptyBag()

	end


	if not cycleEmptyBag then

		statusLabel.Text =
			"Status: Finding Empty Bag"

		task.wait(0.2)

		return

	end


	if not toolIs(cycleEmptyBag, "Empty Bag") then

		cycleStage =
			"WAIT_RESULT"

		return

	end


	multiEquip(cycleEmptyBag)


	lastBagAttempt =
		tick()


	interactionAttempt()


	if not toolIs(cycleEmptyBag, "Empty Bag") then

		cycleStage =
			"WAIT_RESULT"

	end

end


function handleWaitResult()

	statusLabel.Text =
		"Status: Waiting Marshmallow"


	local currentCount =
		getMarshmallowCount()


	if currentCount > marshmallowCountBefore then

		print("[AutoMS] Marshmallow completed")


		statusLabel.Text =
			"Status: Marshmallow completed"


		estimatedRemaining =
			math.max(
				0,
				estimatedRemaining - 1
			)

		updateEstimatedTime()


		unequipAll()


		cycleWater = nil
		cycleSugar = nil
		cycleGelatin = nil
		cycleEmptyBag = nil

		waterReadyAt = nil
		cookReadyAt = nil

		lastWaterAttempt = nil
		lastSugarAttempt = nil
		lastGelatinAttempt = nil
		lastBagAttempt = nil


		cycleStage =
			"NEW_CYCLE"


		safeWait(0.5)

		return

	end


	if toolIs(cycleEmptyBag, "Empty Bag") then

		cycleStage =
			"EMPTY_BAG"

		return

	end


	task.wait(0.2)

end


function recoverCycle()

	if not cycleStage
		or cycleStage == "NEW_CYCLE" then

		cycleStage =
			"NEW_CYCLE"

		return

	end


	print(
		"[AutoMS] Resuming stage:",
		cycleStage
	)


	if cycleStage == "WATER" then

		if not toolIs(cycleWater, "Water") then

			if lastWaterAttempt then

				waterReadyAt =
					lastWaterAttempt
					+
					WATER_WAIT

			else

				waterReadyAt =
					tick()
					+
					WATER_WAIT

			end


			cycleStage =
				"WATER_WAIT"

		end


		return

	end


	if cycleStage == "WATER_WAIT" then
		return
	end


	if cycleStage == "SUGAR" then

		if not toolIs(
			cycleSugar,
			"Sugar Block Bag"
		) then


			if toolExists(cycleSugar)
				and cycleSugar.Name == "Empty Bag" then

				cycleEmptyBag =
					cycleSugar

			else

				cycleEmptyBag =
					findCycleEmptyBag()

			end


			cycleStage =
				"GELATIN"

		end


		return

	end


	if cycleStage == "GELATIN" then

		if not toolIs(
			cycleGelatin,
			"Gelatin"
		) then


			if lastGelatinAttempt then

				cookReadyAt =
					lastGelatinAttempt
					+
					COOK_WAIT

			else

				cookReadyAt =
					tick()
					+
					COOK_WAIT

			end


			cycleStage =
				"COOKING"

		end


		return

	end


	if cycleStage == "COOKING" then
		return
	end


	if cycleStage == "EMPTY_BAG" then

		if not toolIs(
			cycleEmptyBag,
			"Empty Bag"
		) then

			cycleEmptyBag =
				findCycleEmptyBag()

		end


		return

	end


	if cycleStage == "WAIT_RESULT" then

		if toolIs(cycleEmptyBag, "Empty Bag") then
			return
		end

		currentMarshmallows =
			getMarshmallowCount()

		resultAppeared =
			currentMarshmallows > marshmallowCountBefore

		inventoryChangedWhileStopped =
			marshmallowCountAtStop ~= nil
			and currentMarshmallows ~= marshmallowCountAtStop

		if resultAppeared or inventoryChangedWhileStopped then

			print(
				"[AutoMS] WAIT_RESULT recuperado; " ..
				"preparando un ciclo nuevo"
			)

			unequipAll()

			cycleWater = nil
			cycleSugar = nil
			cycleGelatin = nil
			cycleEmptyBag = nil

			waterReadyAt = nil
			cookReadyAt = nil

			lastWaterAttempt = nil
			lastSugarAttempt = nil
			lastGelatinAttempt = nil
			lastBagAttempt = nil

			marshmallowCountAtStop = nil

			cycleStage = "NEW_CYCLE"

			estimatedRemaining =
				math.min(
					countTool("Water"),
					countTool("Sugar Block Bag"),
					countTool("Gelatin")
				)

			updateEstimatedTime()
		end

		return
	end

end


function autoFarm()

	print("[AutoMS] Started")


	recoverCycle()


	while running do


		if cycleStage == nil
			or cycleStage == "NEW_CYCLE" then


			local available =
				math.min(
					countTool("Water"),
					countTool("Sugar Block Bag"),
					countTool("Gelatin")
				)


			if available <= 0 then

				estimatedRemaining = 0
				updateEstimatedTime()

				statusLabel.Text =
					"Status: No materials"

				task.wait(1)


			else

				local success =
					createNewCycle()


				if not success then

					statusLabel.Text =
						"Status: Unable to create cycle"

					task.wait(1)

				end

			end


		elseif cycleStage == "WATER" then

			handleWater()


		elseif cycleStage == "WATER_WAIT" then

			handleWaterWait()


		elseif cycleStage == "SUGAR" then

			handleSugar()


		elseif cycleStage == "GELATIN" then

			handleGelatin()


		elseif cycleStage == "COOKING" then

			handleCooking()


		elseif cycleStage == "EMPTY_BAG" then

			handleEmptyBag()


		elseif cycleStage == "WAIT_RESULT" then

			handleWaitResult()


		else

			statusLabel.Text =
				"Status: Recovering..."

			recoverCycle()

			task.wait(0.2)

		end

	end


	print("[AutoMS] Paused")

end


estimatedRemaining =
	math.min(
		countTool("Water"),
		countTool("Sugar Block Bag"),
		countTool("Gelatin")
	)

updateEstimatedTime()


button.MouseButton1Click:Connect(function()

	running =
		not running


	if running then

		button.Text =
			"DETENER AUTOFARM"


		button.BackgroundColor3 =
			Color3.fromRGB(
				170,
				50,
				50
			)


		statusLabel.Text =
			"Status: Starting..."


		if not cycleStage
			or cycleStage == "NEW_CYCLE" then

			estimatedRemaining =
				math.min(
					countTool("Water"),
					countTool("Sugar Block Bag"),
					countTool("Gelatin")
				)

			updateEstimatedTime()

		end


		task.spawn(
			autoFarm
		)


	else

		marshmallowCountAtStop =
			getMarshmallowCount()

		button.Text =
			"INICIAR AUTOFARM"


		button.BackgroundColor3 =
			Color3.fromRGB(
				45,
				115,
				220
			)


		statusLabel.Text =
			"Status: Paused"


	end

end)

	frame.Visible = false
	H4CkAutoFarmFrame = frame
	H4CkAutoFarmGui = gui
	H4CkAutoFarmSetVisible = function(state)
		if frame and frame.Parent then
			frame.Visible = state
		end
	end
end

initH4CkAutoFarm()

H4CKDeleteFrame = nil
H4CKDeleteGui = nil
H4CKDeleteSetVisible = nil
H4CKDeleteOnClose = nil

function initH4CkDeleteTool()
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local mouse = player:GetMouse()

local deleteMode = false
local currentTarget = nil
local deletedParts = {}

local renderConnection = nil
local clickConnection = nil


local oldGui = playerGui:FindFirstChild("H4CkDeleteTool")

if oldGui then
	oldGui:Destroy()
end


gui = Instance.new("ScreenGui")
gui.Name = "H4CkDeleteTool"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui


main = Instance.new("Frame")
main.Size = UDim2.new(0, 220, 0, 175)
main.Position = UDim2.new(0.5, -110, 0.5, -90)
main.BackgroundColor3 = Color3.fromRGB(24, 25, 31)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui

Instance.new("UICorner", main).CornerRadius = UDim.new(0, 6)


stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(55, 58, 69)
stroke.Thickness = 1
stroke.Parent = main


title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 0, 32)
title.Position = UDim2.new(0, 10, 0, 0)
title.BackgroundTransparency = 1
title.Text = "H4CK BYPASS Delete"
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.fromRGB(240, 240, 240)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main


closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.new(0, 25, 0, 25)
closeButton.Position = UDim2.new(1, -30, 0, 4)
closeButton.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
closeButton.BorderSizePixel = 0
closeButton.Text = "×"
closeButton.TextColor3 = Color3.fromRGB(220, 220, 220)
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 16
closeButton.Parent = main

Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0, 5)


status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 20)
status.Position = UDim2.new(0, 10, 0, 38)
status.BackgroundTransparency = 1
status.Text = "Delete Mode: OFF"
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.TextColor3 = Color3.fromRGB(180, 180, 180)
status.Parent = main


deleteButton = Instance.new("TextButton")
deleteButton.Size = UDim2.new(1, -20, 0, 32)
deleteButton.Position = UDim2.new(0, 10, 0, 62)
deleteButton.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
deleteButton.BorderSizePixel = 0
deleteButton.Text = "Enable Delete Mode"
deleteButton.TextColor3 = Color3.fromRGB(240, 240, 240)
deleteButton.Font = Enum.Font.GothamBold
deleteButton.TextSize = 12
deleteButton.Parent = main

Instance.new("UICorner", deleteButton).CornerRadius = UDim.new(0, 5)


undoButton = Instance.new("TextButton")
undoButton.Size = UDim2.new(0.5, -15, 0, 30)
undoButton.Position = UDim2.new(0, 10, 0, 105)
undoButton.BackgroundColor3 = Color3.fromRGB(29, 30, 37)
undoButton.BorderSizePixel = 0
undoButton.Text = "Undo"
undoButton.TextColor3 = Color3.fromRGB(235, 235, 235)
undoButton.Font = Enum.Font.Gotham
undoButton.TextSize = 12
undoButton.Parent = main

Instance.new("UICorner", undoButton).CornerRadius = UDim.new(0, 5)


restoreButton = Instance.new("TextButton")
restoreButton.Size = UDim2.new(0.5, -15, 0, 30)
restoreButton.Position = UDim2.new(0.5, 5, 0, 105)
restoreButton.BackgroundColor3 = Color3.fromRGB(29, 30, 37)
restoreButton.BorderSizePixel = 0
restoreButton.Text = "Restore All"
restoreButton.TextColor3 = Color3.fromRGB(235, 235, 235)
restoreButton.Font = Enum.Font.Gotham
restoreButton.TextSize = 12
restoreButton.Parent = main

Instance.new("UICorner", restoreButton).CornerRadius = UDim.new(0, 5)


info = Instance.new("TextLabel")
info.Size = UDim2.new(1, -20, 0, 25)
info.Position = UDim2.new(0, 10, 0, 142)
info.BackgroundTransparency = 1
info.Text = "Aim at a part and left click to remove"
info.Font = Enum.Font.Gotham
info.TextSize = 10
info.TextColor3 = Color3.fromRGB(140, 140, 145)
info.TextWrapped = true
info.Parent = main


selection = Instance.new("SelectionBox")
selection.Name = "DeleteSelection"
selection.Color3 = Color3.fromRGB(30, 120, 255)
selection.LineThickness = 0.03
selection.SurfaceTransparency = 0.7
selection.SurfaceColor3 = Color3.fromRGB(30, 120, 255)
selection.Parent = workspace


function getTarget()

	local camera = workspace.CurrentCamera

	if not camera then
		return nil
	end


	ray = camera:ScreenPointToRay(
		mouse.X,
		mouse.Y
	)


	params = RaycastParams.new()

	params.FilterType = Enum.RaycastFilterType.Exclude


	ignore = {}

	if player.Character then
		table.insert(ignore, player.Character)
	end

	params.FilterDescendantsInstances = ignore


	result = workspace:Raycast(
		ray.Origin,
		ray.Direction * 1000,
		params
	)


	if result then
		return result.Instance
	end


	return nil
end


function updateSelection()

	if not deleteMode then
		currentTarget = nil
		selection.Adornee = nil

		return
	end


	target = getTarget()


	if target and target:IsA("BasePart") then

		currentTarget = target
		selection.Adornee = target

	else

		currentTarget = nil
		selection.Adornee = nil

	end
end


function deleteTarget()

	if not deleteMode then
		return
	end


	if not currentTarget then
		return
	end


	if not currentTarget.Parent then
		return
	end


	part = currentTarget


	table.insert(deletedParts, {

		part = part,

		parent = part.Parent

	})


	selection.Adornee = nil

	currentTarget = nil


	part.Parent = nil


	info.Text = "Removed: " .. part.Name

end


function setDeleteMode(enabled)

	deleteMode = enabled


	if enabled then

		status.Text = "Delete Mode: ON"

		status.TextColor3 = Color3.fromRGB(
			105,
			175,
			255
		)


		deleteButton.Text = "Disable Delete Mode"

		deleteButton.BackgroundColor3 = Color3.fromRGB(
			150,
			55,
			55
		)

	else

		status.Text = "Delete Mode: OFF"

		status.TextColor3 = Color3.fromRGB(
			180,
			180,
			180
		)


		deleteButton.Text = "Enable Delete Mode"

		deleteButton.BackgroundColor3 = Color3.fromRGB(
			55,
			55,
			60
		)


		currentTarget = nil

		selection.Adornee = nil

	end
end


deleteButton.MouseButton1Click:Connect(function()

	setDeleteMode(
		not deleteMode
	)

end)


UserInputService.InputBegan:Connect(function(input, processed)

	if processed then
		return
	end


	if not deleteMode then
		return
	end


	if input.UserInputType == Enum.UserInputType.MouseButton1 then


		mousePosition = UserInputService:GetMouseLocation()

		guiObjects = playerGui:GetGuiObjectsAtPosition(
			mousePosition.X,
			mousePosition.Y
		)


		for _, object in ipairs(guiObjects) do

			if object:IsDescendantOf(gui) then
				return
			end

		end


		deleteTarget()

	end
end)


undoButton.MouseButton1Click:Connect(function()

	if #deletedParts == 0 then

		info.Text = "Nothing to undo"

		return

	end


	data = table.remove(
		deletedParts
	)


	if data.part and data.parent then

		data.part.Parent = data.parent

		info.Text = "Restored: " .. data.part.Name

	end
end)


restoreButton.MouseButton1Click:Connect(function()

	if #deletedParts == 0 then

		info.Text = "Nothing to restore"

		return

	end


	for i = #deletedParts, 1, -1 do

		data = deletedParts[i]


		if data.part and data.parent then

			data.part.Parent = data.parent

		end

	end


	table.clear(deletedParts)

	info.Text = "All parts restored"

end)


renderConnection = RunService.RenderStepped:Connect(function()

	updateSelection()

end)


closeButton.MouseButton1Click:Connect(function()

	setDeleteMode(false)
	main.Visible = false

	if H4CKDeleteOnClose then
		H4CKDeleteOnClose()
	end

end)

	main.Visible = false
	H4CKDeleteFrame = main
	H4CKDeleteGui = gui
	H4CKDeleteSetVisible = function(state)
		if main and main.Parent then
			if not state then
				setDeleteMode(false)
			end
			main.Visible = state
		end
	end
end

initH4CkDeleteTool()


autoFarmMenuVisible = false
deleteWallsMenuVisible = false

function setAutoFarmMenuVisible(state)
	autoFarmMenuVisible = state == true

	if H4CkAutoFarmSetVisible then
		H4CkAutoFarmSetVisible(autoFarmMenuVisible)
	end

	updateToggle(
		AutoFarmUI,
		autoFarmMenuVisible
	)
end

function setDeleteWallsMenuVisible(state)
	deleteWallsMenuVisible = state == true

	if H4CKDeleteSetVisible then
		H4CKDeleteSetVisible(deleteWallsMenuVisible)
	end

	updateToggle(
		DeleteWallsUI,
		deleteWallsMenuVisible
	)
end

AutoFarmUI.Row.MouseButton1Click:Connect(function()
	if waitingForKey then
		return
	end

	setAutoFarmMenuVisible(
		not autoFarmMenuVisible
	)
end)

DeleteWallsUI.Row.MouseButton1Click:Connect(function()
	if waitingForKey then
		return
	end

	setDeleteWallsMenuVisible(
		not deleteWallsMenuVisible
	)
end)

H4CKDeleteOnClose = function()
	deleteWallsMenuVisible = false

	updateToggle(
		DeleteWallsUI,
		false
	)
end


CursorUI.KeyButton.MouseButton1Click:
	Connect(function()

		animateKeyButton(
			CursorUI
		)

		waitingForKey =
			"Cursor"

		CursorUI.KeyButton.Text =
			"..."
	end)

ShiftUI.KeyButton.MouseButton1Click:
	Connect(function()

		animateKeyButton(
			ShiftUI
		)

		waitingForKey =
			"Shift"

		ShiftUI.KeyButton.Text =
			"..."
	end)

MenuKeyUI.KeyButton.MouseButton1Click:
	Connect(function()

		animateKeyButton(
			MenuKeyUI
		)

		waitingForKey =
			"Menu"

		MenuKeyUI.KeyButton.Text =
			"..."
	end)


mainVisibilityBusy = false
mainShown = true
mainVisualState = {}

function captureMainVisualState()

	mainVisualState = {}

	local objects = {Main}

	for _, object in ipairs(
		Main:GetDescendants()
	) do
		table.insert(
			objects,
			object
		)
	end

	for _, object in ipairs(objects) do

		state = {
			Object = object
		}

		if object:IsA("GuiObject") then
			state.BackgroundTransparency =
				object.BackgroundTransparency
		end

		if object:IsA("TextLabel")
			or object:IsA("TextButton")
			or object:IsA("TextBox") then

			state.TextTransparency =
				object.TextTransparency
		end

		if object:IsA("ImageLabel")
			or object:IsA("ImageButton") then

			state.ImageTransparency =
				object.ImageTransparency
		end

		if object:IsA("UIStroke") then
			state.StrokeTransparency =
				object.Transparency
		end

		table.insert(
			mainVisualState,
			state
		)
	end
end

function forceMainTransparency(value)

	for _, state in ipairs(
		mainVisualState
	) do

		local object =
			state.Object

		if object
			and object.Parent then

			if state.BackgroundTransparency
				~= nil
				and object:IsA("GuiObject") then

				object.BackgroundTransparency =
					value
			end

			if state.TextTransparency
				~= nil then

				object.TextTransparency =
					value
			end

			if state.ImageTransparency
				~= nil then

				object.ImageTransparency =
					value
			end

			if state.StrokeTransparency
				~= nil
				and object:IsA("UIStroke") then

				object.Transparency =
					value
			end
		end
	end
end

function tweenMainToOriginal(
	duration
)

	for _, state in ipairs(
		mainVisualState
	) do

		local object =
			state.Object

		if object
			and object.Parent then

			local properties = {}

			if state.BackgroundTransparency
				~= nil
				and object:IsA("GuiObject") then

				properties.BackgroundTransparency =
					state.BackgroundTransparency
			end

			if state.TextTransparency
				~= nil then

				properties.TextTransparency =
					state.TextTransparency
			end

			if state.ImageTransparency
				~= nil then

				properties.ImageTransparency =
					state.ImageTransparency
			end

			if state.StrokeTransparency
				~= nil
				and object:IsA("UIStroke") then

				properties.Transparency =
					state.StrokeTransparency
			end

			if next(properties) then

				TweenService:Create(
					object,
					TweenInfo.new(
						duration,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out
					),
					properties
				):Play()
			end
		end
	end
end

function tweenMainToInvisible(
	duration
)

	for _, state in ipairs(
		mainVisualState
	) do

		local object =
			state.Object

		if object
			and object.Parent then

			local properties = {}

			if state.BackgroundTransparency
				~= nil
				and object:IsA("GuiObject") then

				properties.BackgroundTransparency = 1
			end

			if state.TextTransparency
				~= nil then

				properties.TextTransparency = 1
			end

			if state.ImageTransparency
				~= nil then

				properties.ImageTransparency = 1
			end

			if state.StrokeTransparency
				~= nil
				and object:IsA("UIStroke") then

				properties.Transparency = 1
			end

			if next(properties) then

				TweenService:Create(
					object,
					TweenInfo.new(
						duration,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out
					),
					properties
				):Play()
			end
		end
	end
end

function setMainPanelVisible(state)

	if mainVisibilityBusy then
		return
	end

	if state == mainShown then
		return
	end

	mainVisibilityBusy = true

	if state then

		Main.Visible = true
		forceMainTransparency(1)
		tweenMainToOriginal(0.24)

		task.wait(0.24)

		mainShown = true

	else

		tweenMainToInvisible(0.22)

		task.wait(0.22)

		Main.Visible = false
		mainShown = false
	end

	mainVisibilityBusy = false
end

captureMainVisualState()


Main.Visible = true

mainEntrance =
	TweenService:Create(
		Main,
		TweenInfo.new(
			0.55,
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		),
		{
			Position =
				MAIN_CENTER_POSITION
		}
	)

-- old UI disabled
Main.Visible = false
if ScreenGui then ScreenGui.Enabled = false end
pcall(function() ScreenGui:Destroy() end)


UserInputService.InputBegan:
	Connect(function(
		input,
		processed
	)


		if waitingForKey then

			if input.UserInputType
				== Enum.UserInputType.Keyboard then

				if input.KeyCode
					~= Enum.KeyCode.Unknown then

					if waitingForKey ==
						"Cursor" then

						CURSOR_KEY =
							input.KeyCode

					elseif waitingForKey ==
						"Shift" then

						SHIFTLOCK_KEY =
							input.KeyCode

					elseif waitingForKey ==
						"Menu" then

						MENU_KEY =
							input.KeyCode
					end
				end


				CursorUI.KeyButton.Text =
					CURSOR_KEY.Name

				ShiftUI.KeyButton.Text =
					SHIFTLOCK_KEY.Name

				MenuKeyUI.KeyButton.Text =
					MENU_KEY.Name

				waitingForKey = nil
			end

			return
		end

		if processed then
			return
		end


		if CURSOR_KEY ==
			SHIFTLOCK_KEY
			and input.KeyCode ==
				CURSOR_KEY then

			newState =
				not (
					cursorEnabled
					and shiftlockEnabled
				)

			setCursorAimbot(
				newState
			)

			setShiftAimbot(
				newState
			)

			return
		end


		if input.KeyCode ==
			CURSOR_KEY then

			setCursorAimbot(
				not cursorEnabled
			)

			return
		end


		if input.KeyCode ==
			SHIFTLOCK_KEY then

			setShiftAimbot(
				not shiftlockEnabled
			)

			return
		end


		if input.KeyCode ==
			MENU_KEY then

			setMainPanelVisible(
				not mainShown
			)
		end
	end)


-- Aimbot humanizado (suave + jitter) — menos "bot perfect"
pcall(function()
	RunService:UnbindFromRenderStep("H4CkDualAimbotLoop")
end)

local aimSmooth = 0
local aimJitterT = 0
local aimJitter = Vector3.zero

local function softAimAtHead(head, strength)
	if not head then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local pos = cam.CFrame.Position
	-- micro jitter humano (cambia cada ~0.12s)
	aimJitterT = aimJitterT + 0.016
	if aimJitterT > 0.12 then
		aimJitterT = 0
		aimJitter = Vector3.new(
			(math.random() - 0.5) * 0.18,
			(math.random() - 0.5) * 0.12,
			(math.random() - 0.5) * 0.18
		)
	end
	local targetPos = head.Position + aimJitter
	local targetCF = CFrame.lookAt(pos, targetPos)
	local alpha = math.clamp(tonumber(strength) or 0.28, 0.08, 0.55)
	cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
end

RunService:BindToRenderStep(
	"H4CkDualAimbotLoop",
	Enum.RenderPriority.Camera.Value + 1,
	function(dt)
		local cam = Workspace.CurrentCamera
		if not cam then return end

		local sens = tonumber(CURSOR_SENSITIVITY) or 1.2
		sens = math.clamp(sens, 0.1, 3)
		-- strength escala con sensitivity pero nunca snap 100%
		local strength = math.clamp(0.16 + sens * 0.11 + (math.random() * 0.04), 0.10, 0.42)

		if shiftlockEnabled == true then
			pcall(updateShiftTarget)
			if validateShiftTarget and validateShiftTarget() then
				local head = getHead(shiftTarget)
				if head then
					softAimAtHead(head, strength + 0.05)
					return
				end
			end
		end

		if cursorEnabled ~= true then
			return
		end

		-- adquirir target con throttle ligero
		aimSmooth = aimSmooth + (dt or 0.016)
		if aimSmooth > 0.03 or not cursorTarget then
			aimSmooth = 0
			pcall(updateCursorTarget)
			if not cursorTarget then
				cursorTarget = select(1, findCursorTarget())
			end
		end
		if not cursorTarget then return end

		local head = getHead(cursorTarget)
		if not head then
			cursorTarget = nil
			return
		end
		local hum = cursorTarget:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			cursorTarget = nil
			return
		end

		softAimAtHead(head, strength)

		if typeof(mousemoverel) == "function" then
			local sp, on = cam:WorldToViewportPoint(head.Position)
			if on and sp.Z > 0 then
				local mp = UserInputService:GetMouseLocation()
				-- mouse suave (no full correction)
				pcall(mousemoverel, (sp.X - mp.X) * sens * 0.35, (sp.Y - mp.Y) * sens * 0.35)
			end
		end
	end
)


LocalPlayer.CharacterAdded:
	Connect(function()

		cursorTarget = nil
		shiftTarget = nil
	end)


-- legacy TopBar drag (UI ya destruida → no crashear)
pcall(function()
	if not TopBar or not Main then return end
	local dragging, dragStart, startPosition = false, nil, nil
	TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			dragStart = input.Position
			startPosition = Main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or not startPosition then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = input.Position - dragStart
			Main.Position = UDim2.new(
				startPosition.X.Scale, startPosition.X.Offset + delta.X,
				startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
			)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)
end)

pcall(function() setCursorAimbot(false) end)
pcall(function() setShiftAimbot(false) end)
pcall(function() if FriendsUI then updateToggle(FriendsUI, AIM_FRIENDS) end end)
pcall(function() if DistanceUI then updateToggle(DistanceUI, UNLIMITED_DISTANCE) end end)
pcall(function() if WallCheckUI then updateToggle(WallCheckUI, WALL_CHECK) end end)
pcall(function() if HideNameUI then updateToggle(HideNameUI, HIDE_OWN_NAME) end end)
pcall(function() if HideFriendsUI then updateToggle(HideFriendsUI, HIDE_FRIEND_NAMES) end end)
pcall(function() if AutoFarmUI then updateToggle(AutoFarmUI, false) end end)
pcall(function() if DeleteWallsUI then updateToggle(DeleteWallsUI, false) end end)


-- Export for H4Ck UI chunk (sin locals extra)
getgenv().H4CkHitboxPart = getgenv().H4CkHitboxPart or "Head"
getgenv().H4CkEnv = {
	setCursorAimbot = setCursorAimbot,
	setShiftAimbot = setShiftAimbot,
	saveConfig = saveConfig,
	loadConfig = loadConfig,
	CURSOR_KEY = CURSOR_KEY,
	SHIFTLOCK_KEY = SHIFTLOCK_KEY,
	MENU_KEY = MENU_KEY,
	CURSOR_FOV_RADIUS = function() return CURSOR_FOV_RADIUS end,
	set_CURSOR_FOV = function(v) CURSOR_FOV_RADIUS = v end,
	CURSOR_MAX_DISTANCE = function() return CURSOR_MAX_DISTANCE end,
	set_CURSOR_DIST = function(v) CURSOR_MAX_DISTANCE = v end,
	CURSOR_SENSITIVITY = function() return CURSOR_SENSITIVITY end,
	set_CURSOR_SENS = function(v) CURSOR_SENSITIVITY = v end,
	SHIFT_FOV_RADIUS = function() return SHIFT_FOV_RADIUS end,
	set_SHIFT_FOV = function(v) SHIFT_FOV_RADIUS = v end,
	SHIFT_MAX_DISTANCE = function() return SHIFT_MAX_DISTANCE end,
	set_SHIFT_DIST = function(v) SHIFT_MAX_DISTANCE = v end,
	get_AIM_FRIENDS = function() return AIM_FRIENDS end,
	set_AIM_FRIENDS = function(v) AIM_FRIENDS = v end,
	get_UNLIMITED = function() return UNLIMITED_DISTANCE end,
	set_UNLIMITED = function(v) UNLIMITED_DISTANCE = v end,
	get_WALL = function() return WALL_CHECK end,
	set_WALL = function(v) WALL_CHECK = v end,
	get_HIDE_OWN = function() return HIDE_OWN_NAME end,
	set_HIDE_OWN = function(v) HIDE_OWN_NAME = v end,
	get_HIDE_FRIENDS = function() return HIDE_FRIEND_NAMES end,
	set_HIDE_FRIENDS = function(v) HIDE_FRIEND_NAMES = v end,
	ExtraUtilitySystems = ExtraUtilitySystems,
	setAutoFarmMenuVisible = setAutoFarmMenuVisible,
	setDeleteWallsMenuVisible = setDeleteWallsMenuVisible,
	H4CkAutoFarmSetVisible = H4CkAutoFarmSetVisible,
	H4CKDeleteSetVisible = H4CKDeleteSetVisible,
	cursorEnabled = function() return cursorEnabled end,
	shiftlockEnabled = function() return shiftlockEnabled end,
	Players = Players,
	LocalPlayer = LocalPlayer,
	Workspace = Workspace,
	RunService = RunService,
	UserInputService = UserInputService,
	CoreGui = CoreGui,
	Camera = function() return Workspace.CurrentCamera end,
	-- ESP
	ESP = getgenv().H4CkESP,
	get_ESP = function() return getgenv().H4CkESP and getgenv().H4CkESP.Enabled() end,
	set_ESP = function(v) if getgenv().H4CkESP then getgenv().H4CkESP.SetEnabled(v) end end,
}




pcall(function()
	setMainPanelVisible = function() end
end)
-- Destruir UI vieja (solo queda Kiwisense)
pcall(function()
	local g = game:GetService("CoreGui"):FindFirstChild("H4CkAimbot")
	if g then g:Destroy() end
	g2 = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
	if g2 then
		x = g2:FindFirstChild("H4CkAimbot")
		if x then x:Destroy() end
	end
end)

task.defer(function()
	local fn, err = loadstring([====[

task.spawn(function()
	local E = getgenv().H4CkEnv
	if not E then
		warn("[H4Ck] Env no listo")
		return
	end

	local Players = E.Players
	local LocalPlayer = E.LocalPlayer
	local Workspace = E.Workspace
	local RunService = E.RunService
	local UserInputService = E.UserInputService
	local CoreGui = E.CoreGui

	local FX = {
		CursorShowFOV = false,
		ShiftShowFOV = false,
		CursorSmooth = 0.35,
		ShiftSmooth = 0.35,
		CursorCircle = nil,
		ShiftCircle = nil,
	}
	getgenv().H4CkAimFX = FX

	local P = {
		Spinbot = false,
		SpinSpeed = 15,
		SpinRightClick = false,
		Instant = false,
		ClickDelete = false,
		SpinConn = nil,
		InstantConn = nil,
		HitboxPart = "Head",
	}
	getgenv().H4CkPlayer = P

	local function ensureCircle(name, color)
		local gui = CoreGui:FindFirstChild("H4CkFOVOverlay")
		if not gui then
			gui = Instance.new("ScreenGui")
			gui.Name = "H4CkFOVOverlay"
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true
			gui.DisplayOrder = 999998
			pcall(function() gui.Parent = CoreGui end)
			if not gui.Parent then
				pcall(function() gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end)
			end
		end
		circle = gui:FindFirstChild(name)
		if not circle then
			circle = Instance.new("Frame")
			circle.Name = name
			circle.AnchorPoint = Vector2.new(0.5, 0.5)
			circle.BackgroundTransparency = 1
			circle.Visible = false
			circle.Parent = gui
			stroke = Instance.new("UIStroke")
			stroke.Name = "Stroke"
			stroke.Thickness = 1.5
			stroke.Color = color
			stroke.Transparency = 0.15
			stroke.Parent = circle
			Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
		end
		return circle
	end

	function updateCircle(circle, radius, visible, followMouse)
		if not circle then return end
		circle.Visible = visible == true
		if not visible then return end
		size = math.max(10, (tonumber(radius) or 100) * 2)
		circle.Size = UDim2.fromOffset(size, size)
		if followMouse then
			mp = UserInputService:GetMouseLocation()
			circle.Position = UDim2.fromOffset(mp.X, mp.Y)
		else
			cam = Workspace.CurrentCamera
			vs = cam and cam.ViewportSize or Vector2.new(1920, 1080)
			circle.Position = UDim2.fromOffset(vs.X / 2, vs.Y / 2)
		end
	end

	RunService.RenderStepped:Connect(function()
		pcall(function()
			FX.CursorCircle = FX.CursorCircle or ensureCircle("CursorFOV", Color3.fromRGB(30, 120, 255))
			FX.ShiftCircle = FX.ShiftCircle or ensureCircle("ShiftFOV", Color3.fromRGB(80, 200, 255))
			updateCircle(FX.CursorCircle, E.CURSOR_FOV_RADIUS(), FX.CursorShowFOV, true)
			updateCircle(FX.ShiftCircle, E.SHIFT_FOV_RADIUS(), FX.ShiftShowFOV, false)
		end)
		do
			local shouldSpin = P.Spinbot
			if P.SpinRightClick then
				shouldSpin = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			end
			if shouldSpin then
				char = LocalPlayer.Character
				root = char and char:FindFirstChild("HumanoidRootPart")
				hum = char and char:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 then
					spd = tonumber(P.SpinSpeed) or 15
					root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(spd), 0)
				end
			end
		end
	end)

	-- Hook smooth into mouse via getgenv for original loop if needed
	getgenv().H4CkSmoothCursor = function(dx, dy)
		local s = math.clamp(FX.CursorSmooth, 0.05, 1)
		if typeof(mousemoverel) == "function" then
			mousemoverel(dx * s, dy * s)
		end
	end

	function setSpinbot(state)
		P.Spinbot = state == true
	end

	function applyInstant(prompt)
		if prompt and prompt:IsA("ProximityPrompt") then
			pcall(function()
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 30)
				prompt.RequiresLineOfSight = false
			end)
		end
	end

	function setInstantInteract(state)
		P.Instant = state == true
		if P.InstantConn then pcall(function() P.InstantConn:Disconnect() end) P.InstantConn = nil end
		if not P.Instant then return end
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d:IsA("ProximityPrompt") then applyInstant(d) end
		end
		P.InstantConn = Workspace.DescendantAdded:Connect(function(d)
			if P.Instant and d:IsA("ProximityPrompt") then task.defer(applyInstant, d) end
		end)
	end

	function setClickDelete(state)
		P.ClickDelete = state == true
		pcall(function()
			if E.H4CKDeleteSetVisible then E.H4CKDeleteSetVisible(P.ClickDelete) end
			if E.setDeleteWallsMenuVisible then E.setDeleteWallsMenuVisible(P.ClickDelete) end
		end)
	end

	-- ===== Kiwisense UI =====
	okLib, Library = pcall(function()
		return loadstring(game:HttpGet("https://raw.githubusercontent.com/sametexe001/sametlibs/refs/heads/main/Kiwisense/Library.lua"))()
	end)
	if not okLib or not Library then
		warn("[H4Ck] Kiwisense fail: ", Library)
		return
	end

	StrongBlue = Color3.fromRGB(30, 120, 255)
	Window = Library:Window({ Name = "H4CK BYPASS", Version = "V3", Logo = "135215559087473", FadeSpeed = 0.25 })
	pcall(function() Library:ChangeTheme("Accent", StrongBlue) end)

	Watermark = Library:Watermark("H4CK BYPASS", "135215559087473")
	pcall(function() Watermark:SetVisibility(false) end)
	KeybindList = Library:KeybindsList()
	pcall(function() KeybindList:SetVisibility(true) end)

	-- ESP Preview oficial de Kiwisense (tiempo real)
	ESPPreview = nil
	pcall(function()
		ESPPreview = Library:ESPPreview({
			MainFrame = Window.Items["MainFrame"]
		})
		ESPPreview:SetVisibility(false)
		-- estado inicial limpio
		pcall(function()
			ESPPreview:Set("BoxHolder", "BackgroundTransparency", 1)
			ESPPreview:Set("BoxHolder", "Visible", false)
			ESPPreview:Set("Corners", "Visible", false)
			ESPPreview:Set("WeaponText", "Visible", false)
			ESPPreview:Set("Distance", "Visible", false)
			ESPPreview:Set("Name", "Visible", false)
			ESPPreview:Set("HealthBar", "Visible", false)
			ESPPreview:Set("HealthBarText", "Visible", false)
		end)
	end)

	ChatSystem = nil
	pcall(function()
		ChatSystem = Library:ChatSystem({
			MainFrame = Window.Items["MainFrame"]
		})
		-- chat visible por defecto
		if ChatSystem.SetVisibility then
			ChatSystem:SetVisibility(true)
		end
		-- responder mensajes demo (como el ejemplo)
		chatCount = 0
		chatName = "H4CK BYPASS"
		chatAvatar = "rbxassetid://135215559087473"
		chatStatus = true
		if ChatSystem.OnMessageSendPressed then
			ChatSystem:OnMessageSendPressed(function()
				chatCount += 1
				if chatCount == 1 then
					chatName = "H4CK BYPASS"
					chatStatus = true
				elseif chatCount == 2 then
					chatName = LocalPlayer.Name
					chatStatus = true
				else
					chatName = "H4CK"
					chatStatus = false
					chatCount = 0
				end
				pcall(function()
					ChatSystem:SendMessage(chatAvatar, chatName, ChatSystem:GetTypedMessage(), chatStatus)
				end)
			end)
		end
	end)

	function addKey(toggle, opts)
		if toggle then pcall(function() toggle:Keybind(opts) end) end
	end

	-- ========== SAFE MODE (límites suaves — NO bloquea) ==========
	SafeMode = false
	getgenv().H4CkSafeMode = false

	-- caps cuando Safe Mode está ON (se puede usar todo, pero limitado)
	local SAFE_CAPS = {
		HitboxScale = 3.0,
		SpeedValue = 20,
		CursorFOV = 180,
		ShiftFOV = 180,
		Sens = 1.25,
	}

	function applySafeMode(on)
		SafeMode = on == true
		getgenv().H4CkSafeMode = SafeMode
		if not SafeMode then
			pcall(function()
				Library:Notification("Safe Mode", "OFF — sin límites extra", 3)
			end)
			return
		end
		-- solo limita valores actuales; NO apaga toggles
		pcall(function()
			if E.ExtraUtilitySystems then
				local cfg = E.ExtraUtilitySystems.GetConfig()
				if cfg.HitboxScale then
					cfg.HitboxScale = math.min(tonumber(cfg.HitboxScale) or 2.5, SAFE_CAPS.HitboxScale)
				end
				if cfg.SpeedValue then
					cfg.SpeedValue = math.min(tonumber(cfg.SpeedValue) or 18, SAFE_CAPS.SpeedValue)
				end
				E.ExtraUtilitySystems.ApplyConfig(cfg)
				if E.ExtraUtilitySystems.SetSpeedValue then
					E.ExtraUtilitySystems.SetSpeedValue(math.min(E.ExtraUtilitySystems.GetSpeedValue() or 18, SAFE_CAPS.SpeedValue))
				end
			end
		end)
		pcall(function()
			if E.set_CURSOR_FOV then
				E.set_CURSOR_FOV(math.min(E.CURSOR_FOV_RADIUS() or 180, SAFE_CAPS.CursorFOV))
			end
			if E.set_SHIFT_FOV then
				E.set_SHIFT_FOV(math.min(E.SHIFT_FOV_RADIUS() or 180, SAFE_CAPS.ShiftFOV))
			end
			if E.set_CURSOR_SENS then
				E.set_CURSOR_SENS(math.min(E.CURSOR_SENSITIVITY() or 1.1, SAFE_CAPS.Sens))
			end
		end)
		pcall(function()
			Library:Notification("Safe Mode", "ON — puedes usar todo, con límites", 4)
		end)
	end

	-- Al aplicar config: solo clamp, nunca forzar OFF
	pcall(function()
		local oldApply = E.ExtraUtilitySystems and E.ExtraUtilitySystems.ApplyConfig
		if oldApply then
			E.ExtraUtilitySystems.ApplyConfig = function(data)
				if getgenv().H4CkSafeMode and type(data) == "table" then
					if data.HitboxScale ~= nil then
						data.HitboxScale = math.min(tonumber(data.HitboxScale) or 2.5, SAFE_CAPS.HitboxScale)
					end
					if data.SpeedValue ~= nil then
						data.SpeedValue = math.min(tonumber(data.SpeedValue) or 18, SAFE_CAPS.SpeedValue)
					end
				end
				return oldApply(data)
			end
		end
	end)
	-- FOV/sens setters con clamp en safe
	pcall(function()
		local oldFov = E.set_CURSOR_FOV
		if oldFov then
			E.set_CURSOR_FOV = function(v)
				v = tonumber(v) or 180
				if getgenv().H4CkSafeMode then v = math.min(v, SAFE_CAPS.CursorFOV) end
				return oldFov(v)
			end
		end
		local oldSFov = E.set_SHIFT_FOV
		if oldSFov then
			E.set_SHIFT_FOV = function(v)
				v = tonumber(v) or 180
				if getgenv().H4CkSafeMode then v = math.min(v, SAFE_CAPS.ShiftFOV) end
				return oldSFov(v)
			end
		end
		local oldSens = E.set_CURSOR_SENS
		if oldSens then
			E.set_CURSOR_SENS = function(v)
				v = tonumber(v) or 1.1
				if getgenv().H4CkSafeMode then v = math.min(v, SAFE_CAPS.Sens) end
				return oldSens(v)
			end
		end
		local oldSp = E.ExtraUtilitySystems and E.ExtraUtilitySystems.SetSpeedValue
		if oldSp then
			E.ExtraUtilitySystems.SetSpeedValue = function(v)
				v = tonumber(v) or 18
				if getgenv().H4CkSafeMode then v = math.min(v, SAFE_CAPS.SpeedValue) end
				return oldSp(v)
			end
		end
	end)

	PageCombat = Window:Page({ Name = "aimbot", Icon = "126028986879491", SubPages = true })
	PagePlayer = Window:Page({ Name = "player", Icon = "109463522861706", Columns = 2 })
	PageESP = Window:Page({ Name = "esp", Icon = "115907015044719", Columns = 2 })
	PageFPS = Window:Page({ Name = "fps", Icon = "130045183204879", Columns = 2 })
	PageAutoFarm = Window:Page({ Name = "autofarm", Icon = "135799335731002", Columns = 2 })
	PageSettings = Window:Page({ Name = "settings", Icon = "137300573942266", Columns = 2, SubPages = true })
	SubMain = PageCombat:SubPage({ Name = "main", Icon = "111386589037485", Columns = 2 })
	SubGun = PageCombat:SubPage({ Name = "gun", Icon = "126028986879491", Columns = 2 })

	do
		safeSec = SubMain:Section({ Name = "safe mode", Icon = "137300573942266", Side = 1 })
		safeSec:Toggle({
			Name = "Safe Mode (anti-ban)",
			Flag = "H4Ck_SafeMode",
			Default = false,
			Callback = function(v)
				applySafeMode(v == true)
			end
		})
		safeSec:Label("ON = limits only (still usable)", "Left")
		safeSec:Label("Hitbox max 3x | Speed max 20 | FOV 180", "Left")

		cursorSec = SubMain:Section({ Name = "cursor aimbot", Icon = "111386589037485", Side = 1 })
		shiftSec = SubMain:Section({ Name = "shiftlock aimbot", Icon = "126028986879491", Side = 1 })

		tC = cursorSec:Toggle({ Name = "enabled", Flag = "H4Ck_Cursor", Default = false, Callback = function(v) E.setCursorAimbot(v == true) end })
		addKey(tC, { Name = "cursor key", Flag = "H4Ck_CursorKey", Default = E.CURSOR_KEY, Mode = "toggle", Callback = function(s)
			if type(s) == "boolean" then E.setCursorAimbot(s) else E.setCursorAimbot(not E.cursorEnabled()) end
		end })
		cursorSec:Toggle({ Name = "show fov", Flag = "H4Ck_CursorShowFOV", Default = false, Callback = function(v) FX.CursorShowFOV = v == true end })
		pcall(function() cursorSec:Dropdown({ Name = "mode", Flag = "H4Ck_CursorMode", Items = {"Toggle","Always"}, Default = "Toggle", MaxSize = 120, Multi = false, Callback = function() end }) end)
		pcall(function() cursorSec:Dropdown({ Name = "target", Flag = "H4Ck_CursorTarget", Items = {"Head","Torso","HumanoidRootPart"}, Default = "Head", MaxSize = 140, Multi = false, Callback = function() end }) end)
		cursorSec:Slider({ Name = "FOV", Flag = "H4Ck_CursorFOV", Min = 20, Max = 500, Default = E.CURSOR_FOV_RADIUS(), Suffix = " px", Decimals = 1, Callback = function(v) E.set_CURSOR_FOV(tonumber(v) or 180) end })
		cursorSec:Slider({ Name = "distance", Flag = "H4Ck_CursorDist", Min = 50, Max = 2000, Default = E.CURSOR_MAX_DISTANCE(), Suffix = " studs", Decimals = 1, Callback = function(v) E.set_CURSOR_DIST(tonumber(v) or 250) end })
		cursorSec:Slider({ Name = "sensitivity", Flag = "H4Ck_CursorSens", Min = 0.1, Max = 3, Default = E.CURSOR_SENSITIVITY(), Suffix = " x", Decimals = 0.01, Callback = function(v) E.set_CURSOR_SENS(tonumber(v) or 1) end })
		cursorSec:Slider({ Name = "smooth", Flag = "H4Ck_CursorSmooth", Min = 0.05, Max = 1, Default = 0.35, Suffix = "", Decimals = 0.01, Callback = function(v) FX.CursorSmooth = tonumber(v) or 0.35 end })

		tS = shiftSec:Toggle({ Name = "enabled", Flag = "H4Ck_Shift", Default = false, Callback = function(v) E.setShiftAimbot(v == true) end })
		addKey(tS, { Name = "shiftlock key", Flag = "H4Ck_ShiftKey", Default = E.SHIFTLOCK_KEY, Mode = "toggle", Callback = function(s)
			if type(s) == "boolean" then E.setShiftAimbot(s) else E.setShiftAimbot(not E.shiftlockEnabled()) end
		end })
		shiftSec:Toggle({ Name = "show fov", Flag = "H4Ck_ShiftShowFOV", Default = false, Callback = function(v) FX.ShiftShowFOV = v == true end })
		pcall(function() shiftSec:Dropdown({ Name = "mode", Flag = "H4Ck_ShiftMode", Items = {"Toggle","Always"}, Default = "Toggle", MaxSize = 120, Multi = false, Callback = function() end }) end)
		pcall(function() shiftSec:Dropdown({ Name = "target", Flag = "H4Ck_ShiftTarget", Items = {"Head","Torso","HumanoidRootPart"}, Default = "Head", MaxSize = 140, Multi = false, Callback = function() end }) end)
		shiftSec:Slider({ Name = "FOV", Flag = "H4Ck_ShiftFOV", Min = 20, Max = 500, Default = E.SHIFT_FOV_RADIUS(), Suffix = " px", Decimals = 1, Callback = function(v) E.set_SHIFT_FOV(tonumber(v) or 180) end })
		shiftSec:Slider({ Name = "distance", Flag = "H4Ck_ShiftDist", Min = 50, Max = 2000, Default = E.SHIFT_MAX_DISTANCE(), Suffix = " studs", Decimals = 1, Callback = function(v) E.set_SHIFT_DIST(tonumber(v) or 250) end })
		shiftSec:Slider({ Name = "smooth", Flag = "H4Ck_ShiftSmooth", Min = 0.05, Max = 1, Default = 0.35, Suffix = "", Decimals = 0.01, Callback = function(v) FX.ShiftSmooth = tonumber(v) or 0.35 end })
	end

	do
		optSec = SubMain:Section({ Name = "combat options", Icon = "103174889897193", Side = 2 })
		hitSec = SubMain:Section({ Name = "hitbox", Icon = "126028986879491", Side = 2 })
		optSec:Toggle({ Name = "aim friends", Flag = "H4Ck_AimFriends", Default = E.get_AIM_FRIENDS(), Callback = function(v) E.set_AIM_FRIENDS(v == true) end })
		optSec:Toggle({ Name = "unlimited distance", Flag = "H4Ck_UnlDist", Default = E.get_UNLIMITED(), Callback = function(v) E.set_UNLIMITED(v == true) end })
		optSec:Toggle({ Name = "wall check", Flag = "H4Ck_WallCheck", Default = E.get_WALL(), Callback = function(v) E.set_WALL(v == true) end })
		optSec:Toggle({ Name = "hide own name", Flag = "H4Ck_HideName", Default = E.get_HIDE_OWN(), Callback = function(v) E.set_HIDE_OWN(v == true) end })
		optSec:Toggle({ Name = "hide friend names", Flag = "H4Ck_HideFriends", Default = E.get_HIDE_FRIENDS(), Callback = function(v) E.set_HIDE_FRIENDS(v == true) end })
		hitSec:Toggle({ Name = "hitbox enabled", Flag = "H4Ck_Hitbox", Default = false, Callback = function(v)
			pcall(function()
				local c = E.ExtraUtilitySystems.GetConfig()
				c.HitboxEnabled = v == true
				c.HitboxPart = P.HitboxPart
				E.ExtraUtilitySystems.ApplyConfig(c)
			end)
			getgenv().H4CkHitboxPart = P.HitboxPart
		end })
		pcall(function()
			hitSec:Dropdown({
				Name = "hitbox part",
				Flag = "H4Ck_HitboxPart",
				Items = { "Head", "Torso" },
				Default = "Head",
				MaxSize = 120,
				Multi = false,
				Callback = function(v)
					P.HitboxPart = (v == "Torso") and "Torso" or "Head"
					getgenv().H4CkHitboxPart = P.HitboxPart
					pcall(function()
						local cfg = E.ExtraUtilitySystems.GetConfig()
						cfg.HitboxPart = P.HitboxPart
						-- ApplyConfig llama updateAllHitboxes que ahora restaura Head+Torso
						E.ExtraUtilitySystems.ApplyConfig(cfg)
					end)
				end
			})
		end)
		hitSec:Toggle({ Name = "hitbox friends", Flag = "H4Ck_HitboxFriends", Default = false, Callback = function(v)
			pcall(function() local c = E.ExtraUtilitySystems.GetConfig() c.HitboxFriends = v == true E.ExtraUtilitySystems.ApplyConfig(c) end)
		end })
		hitSec:Slider({ Name = "hitbox scale", Flag = "H4Ck_HitboxScale", Min = 1, Max = 12, Default = 2.5, Suffix = " x", Decimals = 0.1, Callback = function(v)
			pcall(function() local c = E.ExtraUtilitySystems.GetConfig() c.HitboxScale = tonumber(v) or 2.5 c.HitboxPart = P.HitboxPart E.ExtraUtilitySystems.ApplyConfig(c) end)
		end })
		hitSec:Slider({ Name = "hitbox transparency", Flag = "H4Ck_HitboxTrans", Min = 0, Max = 1, Default = 0.5, Suffix = "", Decimals = 0.01, Callback = function(v)
			pcall(function() local c = E.ExtraUtilitySystems.GetConfig() c.HitboxTransparency = tonumber(v) or 0.5 E.ExtraUtilitySystems.ApplyConfig(c) end)
		end })
		hitSec:Label("Head = forma cabeza + dano headshot", "Left")
	end

	-- ========== GUN TAB (no recoil / sound / colored bullets) ==========
	do
		local GunConfig = {
			NoRecoil = false,
			FireSound = true,
			ColoredBullets = true,
		}
		getgenv().H4CkGun = GunConfig

		local lastCamLook = nil
		local fireSoundObj = nil
		pcall(function()
			fireSoundObj = Instance.new("Sound")
			fireSoundObj.Name = "FX_Audio"
			fireSoundObj.SoundId = "rbxassetid://130791043" -- gun shot-ish
			fireSoundObj.Volume = 1.2
			fireSoundObj.PlaybackSpeed = 1
			fireSoundObj.Parent = game:GetService("SoundService")
		end)
		-- fallback parent
		if not fireSoundObj or not fireSoundObj.Parent then
			pcall(function()
				fireSoundObj = Instance.new("Sound")
				fireSoundObj.Name = "FX_Audio"
				fireSoundObj.SoundId = "rbxassetid://130791043"
				fireSoundObj.Volume = 1.2
				fireSoundObj.Parent = LocalPlayer:WaitForChild("PlayerGui")
			end)
		end

		local bulletColors = {
			Color3.fromRGB(0, 255, 255),
			Color3.fromRGB(255, 50, 50),
			Color3.fromRGB(50, 255, 80),
			Color3.fromRGB(255, 200, 0),
			Color3.fromRGB(180, 80, 255),
			Color3.fromRGB(255, 100, 200),
		}

		local function playFireSound()
			if not GunConfig.FireSound or not fireSoundObj then return end
			pcall(function()
				fireSoundObj.PlaybackSpeed = 0.9 + math.random() * 0.3
				fireSoundObj:Play()
			end)
		end

		local function getEquippedGun()
			local char = LocalPlayer.Character
			if not char then return nil, nil end
			for _, tool in ipairs(char:GetChildren()) do
				if tool:IsA("Tool") then
					local handle = tool:FindFirstChild("Handle")
					if handle and handle:IsA("BasePart") then
						-- priorizar attachment de cañón
						local muzzle = tool:FindFirstChild("Muzzle", true)
							or tool:FindFirstChild("MuzzlePoint", true)
							or tool:FindFirstChild("GunFirePoint", true)
							or tool:FindFirstChild("Fire", true)
							or handle:FindFirstChild("Muzzle")
							or handle
						return tool, muzzle
					end
				end
			end
			return nil, nil
		end

		local function spawnColoredTracer()
			if not GunConfig.ColoredBullets then return end
			pcall(function()
				local cam = Workspace.CurrentCamera
				local tool, muzzle = getEquippedGun()
				-- solo si hay pistola/arma equipada
				if not tool or not muzzle then
					return
				end
				local origin
				if typeof(muzzle) == "Instance" and muzzle:IsA("Attachment") then
					origin = muzzle.WorldPosition
				elseif typeof(muzzle) == "Instance" and muzzle:IsA("BasePart") then
					origin = muzzle.Position
				else
					origin = cam and (cam.CFrame.Position + cam.CFrame.LookVector * 2) or Vector3.zero
				end
				local dir = (cam and cam.CFrame.LookVector) or Vector3.new(0, 0, -1)
				-- si el handle tiene look, usarlo
				if typeof(muzzle) == "Instance" and muzzle:IsA("BasePart") then
					dir = muzzle.CFrame.LookVector
				end
				local col = bulletColors[math.random(1, #bulletColors)]

				local p = Instance.new("Part")
				p.Name = "FX_Trace"
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.Material = Enum.Material.Neon
				p.Color = col
				p.Size = Vector3.new(0.12, 0.12, 3.5)
				p.CFrame = CFrame.lookAt(origin, origin + dir) * CFrame.new(0, 0, -1.7)
				p.Parent = Workspace

				local light = Instance.new("PointLight")
				light.Color = col
				light.Brightness = 2.5
				light.Range = 14
				light.Parent = p

				task.spawn(function()
					local t0 = os.clock()
					while os.clock() - t0 < 0.4 and p and p.Parent do
						local dt = task.wait()
						p.CFrame = p.CFrame * CFrame.new(0, 0, -140 * dt)
					end
					if p then p:Destroy() end
				end)
			end)
		end

		-- colorear balas reales del juego si aparecen
		Workspace.DescendantAdded:Connect(function(obj)
			if not GunConfig.ColoredBullets then return end
			pcall(function()
				if not obj:IsA("BasePart") then return end
				local n = string.lower(obj.Name)
				if n:find("bullet") or n:find("projectile") or n:find("pellet") or n:find("round") then
					task.defer(function()
						if not obj.Parent then return end
						local col = bulletColors[math.random(1, #bulletColors)]
						obj.Color = col
						obj.Material = Enum.Material.Neon
						if not obj:FindFirstChild("FX_L") then
							local light = Instance.new("PointLight")
							light.Name = "FX_L"
							light.Color = col
							light.Brightness = 2
							light.Range = 10
							light.Parent = obj
						end
					end)
				end
			end)
		end)

		-- No recoil suave: reduce kick vertical, no congela mira (menos flag)
		RunService.RenderStepped:Connect(function()
			local cam = Workspace.CurrentCamera
			if not cam then return end
			local holding = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			if GunConfig.NoRecoil and holding and lastCamLook then
				local pos = cam.CFrame.Position
				local cur = cam.CFrame.LookVector
				-- mezcla 70% look estable + 30% actual (anti-recoil parcial)
				local mixed = (lastCamLook * 0.72 + cur * 0.28).Unit
				cam.CFrame = CFrame.lookAt(pos, pos + mixed)
				lastCamLook = mixed
			else
				lastCamLook = cam.CFrame.LookVector
			end
		end)

		-- Disparo detectado
		local lastShot = 0
		UserInputService.InputBegan:Connect(function(input, gp)
			if gp then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				local now = os.clock()
				if now - lastShot < 0.05 then return end
				local tool = select(1, getEquippedGun())
				if not tool then return end -- solo con arma equipada
				lastShot = now
				playFireSound()
				spawnColoredTracer()
			end
		end)

		-- UI
		local g1 = SubGun:Section({ Name = "weapon", Icon = "126028986879491", Side = 1 })
		local g2 = SubGun:Section({ Name = "effects", Icon = "103174889897193", Side = 2 })

		g1:Toggle({
			Name = "no recoil",
			Flag = "H4Ck_NoRecoil",
			Default = false,
			Callback = function(v)
				GunConfig.NoRecoil = v == true
			end
		})
		g1:Label("Soft anti-recoil (not full lock)", "Left")

		g2:Toggle({
			Name = "fire sound",
			Flag = "H4Ck_FireSound",
			Default = true,
			Callback = function(v)
				GunConfig.FireSound = v == true
			end
		})
		g2:Toggle({
			Name = "colored bullets",
			Flag = "H4Ck_ColorBullets",
			Default = true,
			Callback = function(v)
				GunConfig.ColoredBullets = v == true
			end
		})
		g2:Label("Neon tracers on shoot", "Left")
	end


	-- ========== ESP TAB + LIVE PREVIEW (Kiwisense oficial) ==========
	do
		espMain = PageESP:Section({ Name = "esp", Icon = "115907015044719", Side = 1 })
		espOpt = PageESP:Section({ Name = "options", Icon = "103174889897193", Side = 2 })

		function getESP()
			return getgenv().H4CkESP
		end

		-- Helpers para el preview oficial de Kiwisense
		function previewSet(item, prop, value)
			if not ESPPreview then return end
			pcall(function()
				ESPPreview:Set(item, prop, value)
			end)
		end

		function previewVisible(state)
			if not ESPPreview then return end
			pcall(function()
				ESPPreview:SetVisibility(state == true)
			end)
		end

		function syncPreviewFromSettings()
			local esp = getESP()
			local s = (esp and esp.Settings) or {}

			-- Box
			local showBox = s.ShowBox ~= false
			previewSet("BoxHolder", "Visible", showBox)
			previewSet("Corners", "Visible", false)

			-- Name
			previewSet("Name", "Visible", s.ShowName ~= false)

			-- Distance
			previewSet("Distance", "Visible", s.ShowDistance ~= false)

			-- Health
			previewSet("HealthBar", "Visible", false)
			previewSet("HealthBarText", "Visible", false)

			-- Tracer no existe en el preview de Kiwisense (se ignora visualmente)
			-- Text size
			local textSize = tonumber(s.TextSize) or 10
			previewSet("Name", "TextSize", textSize)
			previewSet("Distance", "TextSize", math.max(8, textSize - 1))
			previewSet("HealthBarText", "TextSize", math.max(8, textSize - 1))
		end

		-- ===== CONTROLES ESP =====
		espMain:Toggle({
			Name = "enabled",
			Flag = "H4Ck_ESP",
			Default = false,
			Callback = function(v)
				local on = v == true
				local esp = getESP()
				if esp and esp.SetEnabled then
					esp.SetEnabled(on)
				end
				-- al activar ESP también muestra el preview
				previewVisible(on)
				if on then
					syncPreviewFromSettings()
				end
			end
		})

		espMain:Toggle({
			Name = "box",
			Flag = "H4Ck_ESP_Box",
			Default = true,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowBox = v == true
				end
				t = (esp and esp.Settings and esp.Settings.BoxType) or "2D"
				previewSet("BoxHolder", "Visible", v == true and t ~= "Corner")
				previewSet("Corners", "Visible", v == true and t == "Corner")
			end
		})

		pcall(function()
			espMain:Dropdown({
				Name = "box type",
				Flag = "H4Ck_ESP_BoxType",
				Items = { "2D", "3D", "Corner" },
				Default = "2D",
				MaxSize = 120,
				Multi = false,
				Callback = function(v)
					local esp = getESP()
					if esp and esp.Settings then
						esp.Settings.BoxType = tostring(v or "2D")
					end
					local show = esp and esp.Settings and esp.Settings.ShowBox
					local t = tostring(v or "2D")
					previewSet("BoxHolder", "Visible", show and t ~= "Corner")
					previewSet("Corners", "Visible", show and t == "Corner")
				end
			})
		end)

		espMain:Toggle({
			Name = "filled (45%)",
			Flag = "H4Ck_ESP_Filled",
			Default = false,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowFilled = v == true
					esp.Settings.FilledTransparency = 0.45
				end
			end
		})

		espMain:Toggle({
			Name = "name",
			Flag = "H4Ck_ESP_Name",
			Default = true,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowName = v == true
				end
				previewSet("Name", "Visible", v == true)
			end
		})

		espMain:Toggle({
			Name = "distance",
			Flag = "H4Ck_ESP_Distance",
			Default = true,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowDistance = v == true
				end
				previewSet("Distance", "Visible", v == true)
			end
		})

		-- health number removido (no toggle, no texto)
		pcall(function()
			previewSet("HealthBar", "Visible", false)
			previewSet("HealthBarText", "Visible", false)
		end)

		espMain:Toggle({
			Name = "tracer",
			Flag = "H4Ck_ESP_Tracer",
			Default = false,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowTracer = v == true
				end
			end
		})

		espMain:Toggle({
			Name = "skeleton",
			Flag = "H4Ck_ESP_Skeleton",
			Default = true,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.ShowSkeleton = v == true
				end
			end
		})

		espOpt:Toggle({
			Name = "team check",
			Flag = "H4Ck_ESP_TeamCheck",
			Default = true,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.TeamCheck = v == true
				end
			end
		})

		espOpt:Toggle({
			Name = "show preview",
			Flag = "H4Ck_ESP_Preview",
			Default = false,
			Callback = function(v)
				previewVisible(v == true)
				if v == true then
					syncPreviewFromSettings()
				end
			end
		})

		espOpt:Slider({
			Name = "max distance",
			Flag = "H4Ck_ESP_MaxDist",
			Min = 100,
			Max = 3000,
			Default = 1500,
			Suffix = " studs",
			Decimals = 1,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.MaxDistance = tonumber(v) or 1500
				end
			end
		})

		espOpt:Slider({
			Name = "text size",
			Flag = "H4Ck_ESP_TextSize",
			Min = 8,
			Max = 18,
			Default = 10,
			Suffix = "",
			Decimals = 1,
			Callback = function(v)
				local n = tonumber(v) or 14
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.TextSize = n
				end
				previewSet("Name", "TextSize", n)
				previewSet("Distance", "TextSize", math.max(10, n - 1))
				previewSet("HealthBarText", "TextSize", math.max(10, n - 1))
			end
		})

		espOpt:Slider({
			Name = "box thickness",
			Flag = "H4Ck_ESP_BoxThick",
			Min = 0.5,
			Max = 3,
			Default = 1.2,
			Suffix = "",
			Decimals = 0.1,
			Callback = function(v)
				local esp = getESP()
				if esp and esp.Settings then
					esp.Settings.BoxThickness = tonumber(v) or 1.2
				end
			end
		})
	end

	do
		pSec = PagePlayer:Section({ Name = "movement", Icon = "109463522861706", Side = 1 })
		pSec2 = PagePlayer:Section({ Name = "utilities", Icon = "93007870315593", Side = 2 })
		tSpeed = pSec:Toggle({ Name = "Speed Bypass", Flag = "H4Ck_Speed", Default = false, Callback = function(v)
			pcall(function() local cfg = E.ExtraUtilitySystems.GetConfig() cfg.SpeedBoost = v == true E.ExtraUtilitySystems.ApplyConfig(cfg) end)
		end })
		addKey(tSpeed, { Name = "speed key", Flag = "H4Ck_SpeedKey", Default = Enum.KeyCode.K, Mode = "toggle", Callback = function(s)
			local on = s
			if type(s) ~= "boolean" then
				local cfg = E.ExtraUtilitySystems.GetConfig()
				on = not (cfg.SpeedBoost == true)
			end
			pcall(function() local cfg = E.ExtraUtilitySystems.GetConfig() cfg.SpeedBoost = on == true E.ExtraUtilitySystems.ApplyConfig(cfg) end)
		end })
		pSec:Slider({
			Name = "speed amount",
			Flag = "H4Ck_SpeedAmount",
			Min = 5,
			Max = 30,
			Default = 25,
			Suffix = " studs/s",
			Decimals = 1,
			Callback = function(v)
				pcall(function()
					if E.ExtraUtilitySystems.SetSpeedValue then
						E.ExtraUtilitySystems.SetSpeedValue(v)
					else
						local cfg = E.ExtraUtilitySystems.GetConfig()
						cfg.SpeedValue = tonumber(v) or 25
						E.ExtraUtilitySystems.ApplyConfig(cfg)
					end
				end)
			end
		})
		pSec:Label("Speed Bypass = CFrame (key K)", "Left")

		tNoclip = pSec:Toggle({ Name = "noclip", Flag = "H4Ck_Noclip", Default = false, Callback = function(v)
			pcall(function()
				if E.ExtraUtilitySystems.SetNoclip then
					E.ExtraUtilitySystems.SetNoclip(v == true)
				else
					local cfg = E.ExtraUtilitySystems.GetConfig()
					cfg.Noclip = v == true
					E.ExtraUtilitySystems.ApplyConfig(cfg)
				end
			end)
		end })
		addKey(tNoclip, { Name = "noclip key", Flag = "H4Ck_NoclipKey", Default = Enum.KeyCode.X, Mode = "toggle", Callback = function(s)
			local on = s
			if type(s) ~= "boolean" then
				on = not (E.ExtraUtilitySystems.GetNoclip and E.ExtraUtilitySystems.GetNoclip())
			end
			pcall(function()
				if E.ExtraUtilitySystems.SetNoclip then
					E.ExtraUtilitySystems.SetNoclip(on == true)
				end
			end)
		end })
		pSec:Label("Noclip map-parts (key X) — Dashh style", "Left")
		tSpin = pSec:Toggle({ Name = "spinbot (F3)", Flag = "H4Ck_Spinbot", Default = false, Callback = function(v)
			setSpinbot(v == true)
			P.SpinRightClick = false
		end })
		addKey(tSpin, { Name = "spinbot key", Flag = "H4Ck_SpinbotKey", Default = Enum.KeyCode.F3, Mode = "toggle", Callback = function(s)
			if type(s) == "boolean" then setSpinbot(s) else setSpinbot(not P.Spinbot) end
		end })
		pSec:Slider({ Name = "spin speed", Flag = "H4Ck_SpinSpeed", Min = 1, Max = 40, Default = 15, Suffix = " deg", Decimals = 1, Callback = function(v)
			P.SpinSpeed = tonumber(v) or 15
		end })
		tDel = pSec2:Toggle({ Name = "click delete (F4)", Flag = "H4Ck_ClickDelete", Default = false, Callback = function(v)
			P.ClickDelete = v == true
			-- sin menu: modo directo
			pcall(function()
				if E.H4CKDeleteSetVisible then E.H4CKDeleteSetVisible(false) end
			end)
		end })
		addKey(tDel, { Name = "delete key", Flag = "H4Ck_DeleteKey", Default = Enum.KeyCode.F4, Mode = "toggle", Callback = function(s)
			if type(s) == "boolean" then
				P.ClickDelete = s
			else
				P.ClickDelete = not P.ClickDelete
			end
		end })
		pSec2:Toggle({ Name = "instant interact", Flag = "H4Ck_InstantInteract", Default = false, Callback = function(v) setInstantInteract(v == true) end })
	end

	do
		farmSec = PageAutoFarm:Section({ Name = "auto farm", Icon = "135799335731002", Side = 1 })
		toolsSec = PageAutoFarm:Section({ Name = "tools", Icon = "103174889897193", Side = 2 })
		farmSec:Toggle({ Name = "open auto farm menu", Flag = "H4Ck_AutoFarmMenu", Default = false, Callback = function(v)
			pcall(function() if E.setAutoFarmMenuVisible then E.setAutoFarmMenuVisible(v == true) elseif E.H4CkAutoFarmSetVisible then E.H4CkAutoFarmSetVisible(v == true) end end)
		end })
		toolsSec:Toggle({ Name = "delete tool menu", Flag = "H4Ck_DeleteMenu", Default = false, Callback = function(v)
			pcall(function() if E.setDeleteWallsMenuVisible then E.setDeleteWallsMenuVisible(v == true) elseif E.H4CKDeleteSetVisible then E.H4CKDeleteSetVisible(v == true) end end)
		end })
	end





	-- Click delete + caja roja en lo que vas a borrar
	local deleteHoverBox = Instance.new("SelectionBox")
	deleteHoverBox.Name = "SelHover"
	deleteHoverBox.Color3 = Color3.fromRGB(255, 60, 60)
	deleteHoverBox.LineThickness = 0.06
	deleteHoverBox.SurfaceTransparency = 0.65
	deleteHoverBox.SurfaceColor3 = Color3.fromRGB(255, 40, 40)
	deleteHoverBox.Parent = game:GetService("CoreGui")
	local deleteHoverPart = nil

	local function getDeleteTarget()
		local cam = Workspace.CurrentCamera
		if not cam then return nil end
		local mouse = UserInputService:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mouse.X, mouse.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LocalPlayer.Character }
		local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
		if result and result.Instance and result.Instance:IsA("BasePart") then
			local part = result.Instance
			if LocalPlayer.Character and part:IsDescendantOf(LocalPlayer.Character) then
				return nil
			end
			return part
		end
		return nil
	end

	RunService.RenderStepped:Connect(function()
		if not P.ClickDelete then
			deleteHoverBox.Adornee = nil
			deleteHoverPart = nil
			return
		end
		local part = getDeleteTarget()
		deleteHoverPart = part
		deleteHoverBox.Adornee = part
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.F3 then
			setSpinbot(not P.Spinbot)
			return
		end
		if input.KeyCode == Enum.KeyCode.F4 then
			P.ClickDelete = not P.ClickDelete
			if not P.ClickDelete then
				deleteHoverBox.Adornee = nil
				deleteHoverPart = nil
			end
			return
		end
		if P.ClickDelete and input.UserInputType == Enum.UserInputType.MouseButton1 then
			pcall(function()
				local part = deleteHoverPart or getDeleteTarget()
				if part and part.Parent then
					part:Destroy()
				end
				deleteHoverBox.Adornee = nil
				deleteHoverPart = nil
			end)
		end
	end)



	-- ========== FPS BOOST ==========
	Lighting = game:GetService("Lighting")
	FPS = {
		Enabled = false,
		LowGFX = false,
		NoShadows = false,
		NoParticles = false,
		Unlock = false,
		ShowFPS = false,
		TargetFPS = 60,
	}
	getgenv().H4CkFPS = FPS

	fpsText = nil
	pcall(function()
		if Drawing then
			fpsText = Drawing.new("Text")
			fpsText.Size = 16
			fpsText.Position = Vector2.new(20, 20)
			fpsText.Color = Color3.fromRGB(30, 220, 120)
			fpsText.Outline = true
			fpsText.Center = false
			fpsText.Visible = false
			fpsText.Text = "FPS: --"
		end
	end)

	frames, lastFpsUpdate = 0, tick()
	RunService.RenderStepped:Connect(function()
		frames = frames + 1
		local now = tick()
		if now - lastFpsUpdate >= 1 then
			local fpsVal = frames
			frames = 0
			lastFpsUpdate = now
			if fpsText then
				fpsText.Text = "FPS: " .. tostring(fpsVal)
				fpsText.Visible = FPS.ShowFPS == true
			end
		end
	end)

	function applyFPSLight()
		pcall(function()
			if FPS.NoShadows or FPS.LowGFX then
				Lighting.GlobalShadows = false
			end
			if FPS.LowGFX then
				pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
				pcall(function()
					Lighting.FogEnd = 1000000
					Lighting.Brightness = 1
				end)
			end
			if FPS.Unlock then
				cap = tonumber(FPS.TargetFPS) or 60
				if cap < 1 then cap = 0 end
				pcall(function()
					if setfpscap then setfpscap(cap) end
				end)
			end
		end)
		if FPS.NoParticles then
			task.spawn(function()
				local n = 0
				for _, d in ipairs(Workspace:GetDescendants()) do
					if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire") then
						pcall(function() d.Enabled = false end)
						n = n + 1
						if n % 50 == 0 then task.wait() end
					end
				end
			end)
		end
	end

	do
		f1 = PageFPS:Section({ Name = "fps boost", Icon = "130045183204879", Side = 1 })
		f2 = PageFPS:Section({ Name = "display", Icon = "115907015044719", Side = 2 })

		f1:Toggle({ Name = "enabled", Flag = "H4Ck_FPS", Default = false, Callback = function(v)
			FPS.Enabled = v == true
			if FPS.Enabled then applyFPSLight() end
		end })
		f1:Toggle({ Name = "low gfx", Flag = "H4Ck_FPSLow", Default = false, Callback = function(v)
			FPS.LowGFX = v == true
			if FPS.Enabled then applyFPSLight() end
		end })
		f1:Toggle({ Name = "no shadows", Flag = "H4Ck_FPSShadow", Default = false, Callback = function(v)
			FPS.NoShadows = v == true
			if FPS.Enabled then applyFPSLight() end
		end })
		f1:Toggle({ Name = "no particles", Flag = "H4Ck_FPSPart", Default = false, Callback = function(v)
			FPS.NoParticles = v == true
			if FPS.Enabled then applyFPSLight() end
		end })
		f1:Toggle({ Name = "unlock fps", Flag = "H4Ck_FPSUnlock", Default = false, Callback = function(v)
			FPS.Unlock = v == true
			pcall(function()
				if setfpscap then
					if FPS.Unlock then
						local cap = tonumber(FPS.TargetFPS) or 0
						setfpscap(cap)
					else
						setfpscap(60)
					end
				end
			end)
		end })
		f1:Slider({
			Name = "fps cap",
			Flag = "H4Ck_FPSCap",
			Min = 0,
			Max = 240,
			Default = 60,
			Suffix = " fps",
			Decimals = 1,
			Callback = function(v)
				local n = tonumber(v)
				if not n or n ~= n then n = 60 end -- NaN check
				n = math.clamp(math.floor(n + 0.5), 0, 240)
				FPS.TargetFPS = n
				if FPS.Unlock then
					pcall(function()
						if setfpscap then setfpscap(n) end
					end)
				end
			end
		})
		f2:Toggle({ Name = "show fps", Flag = "H4Ck_ShowFPS", Default = false, Callback = function(v)
			FPS.ShowFPS = v == true
			if fpsText then fpsText.Visible = FPS.ShowFPS end
		end })
		f2:Button({ Name = "apply", Callback = function() applyFPSLight() end })
		f2:Label("0 fps = uncapped", "Left")
	end

	do
		SubCfg = PageSettings:SubPage({ Name = "configs", Icon = "96491224522405", Columns = 2 })
		SubMenu = PageSettings:SubPage({ Name = "menu", Icon = "93007870315593", Columns = 2 })
		cfg = SubCfg:Section({ Name = "save / load", Icon = "96491224522405", Side = 1 })
		cfg:Button({ Name = "save config", Callback = function()
			pcall(E.saveConfig)
			pcall(function() if Library.GetConfig and writefile then writefile("H4Ck_Kiwisense_Config.json", Library:GetConfig()) end end)
			pcall(function() Library:Notification({ Name = "H4CK BYPASS", Description = "Config guardada", Duration = 3 }) end)
		end })
		cfg:Button({ Name = "load config", Callback = function()
			pcall(E.loadConfig)
			pcall(function() if Library.LoadConfig and isfile and isfile("H4Ck_Kiwisense_Config.json") then Library:LoadConfig(readfile("H4Ck_Kiwisense_Config.json")) end end)
			pcall(function() Library:Notification({ Name = "H4CK BYPASS", Description = "Config cargada", Duration = 3 }) end)
		end })
		menu = SubMenu:Section({ Name = "menu", Icon = "93007870315593", Side = 1 })
		menu:Toggle({ Name = "keybind list", Flag = "H4Ck_KeyList", Default = true, Callback = function(v) pcall(function() KeybindList:SetVisibility(v == true) end) end })
		menu:Toggle({ Name = "watermark", Flag = "H4Ck_Watermark", Default = false, Callback = function(v) pcall(function() Watermark:SetVisibility(v == true) end) end })
		menu:Toggle({ Name = "kiwisense chat", Flag = "H4Ck_Chat", Default = true, Callback = function(v)
			pcall(function()
				if ChatSystem and ChatSystem.SetVisibility then
					ChatSystem:SetVisibility(v == true)
				end
			end)
		end })
		-- esp preview de libreria desactivado
		menu:Toggle({ Name = "roblox chat", Flag = "H4Ck_RobloxChat", Default = true, Callback = function(v)
			pcall(function()
				local StarterGui = game:GetService("StarterGui")
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, v == true)
			end)
		end })
		menu:Button({ Name = "hide ui", Callback = function()
			pcall(function()
				if Window and Window.Items and Window.Items["MainFrame"] then
					Window.Items["MainFrame"].Visible = false
				end
			end)
		end })
		menu:Button({ Name = "unload ui only", Callback = function()
			-- Solo quita el menu visual; el aimbot SIGUE funcionando
			pcall(function() Library:Unload() end)
		end })
	end

	pcall(function() Library:Notification({ Name = "H4CK BYPASS", Description = "UI lista | Z = hide/show | aimbot siempre activo", Duration = 4 }) end)
	Library:Init()

	-- Z solo oculta/muestra el UI; NO apaga el aimbot
	uiVisible = true
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.Z then
			uiVisible = not uiVisible
			pcall(function()
				local mf = Window and Window.Items and Window.Items["MainFrame"]
				if mf then
					mf.Visible = uiVisible
				end
				-- intentar otras rutas de la lib
				if Window and Window.SetVisible then
					Window:SetVisible(uiVisible)
				end
			end)
		end
	end)
end)

]====])
	if not fn then
		warn('[H4Ck] chunk error: ', err)
		return
	end
	ok, e = pcall(fn)
	if not ok then warn('[H4Ck] chunk run: ', e) end
end)
]======]

local mainFn, mainErr = loadstring(mainSrc)
if not mainFn then
    warn("[H4CK] Load error:", mainErr)
else
    local ok, err = pcall(mainFn)
    if not ok then
        warn("[H4CK] Runtime error:", err)
    end
end
