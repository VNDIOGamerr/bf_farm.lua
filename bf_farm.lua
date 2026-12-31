local function __Init_ExecutorPolyfills()
    local env = (type(getgenv) == "function" and getgenv()) or _G
    if type(getgenv) ~= "function" then
        getgenv = function()
            return env
        end
    end
    if type(identifyexecutor) ~= "function" then
        identifyexecutor = function()
            return "Unknown"
        end
    end
    if type(newcclosure) ~= "function" then
        newcclosure = function(fn)
            return fn
        end
    end
    if type(setreadonly) ~= "function" then
        setreadonly = function(tbl, readonly)
            if not readonly and type(make_writeable) == "function" then
                pcall(make_writeable, tbl)
            elseif readonly and type(make_readonly) == "function" then
                pcall(make_readonly, tbl)
            end
        end
    end
    if type(setclipboard) ~= "function" then
        setclipboard = (type(toclipboard) == "function" and toclipboard) or function() end
    end
    if type(isfolder) ~= "function" then
        isfolder = function()
            return false
        end
    end
    if type(makefolder) ~= "function" then
        makefolder = function() end
    end
    if type(isfile) ~= "function" then
        isfile = function()
            return false
        end
    end
    if type(readfile) ~= "function" then
        readfile = function()
            return ""
        end
    end
    if type(writefile) ~= "function" then
        writefile = function() end
    end
    if type(delfile) ~= "function" then
        delfile = (type(deletefile) == "function" and deletefile) or function() end
    end
    if type(delfolder) ~= "function" then
        delfolder = (type(deletefolder) == "function" and deletefolder) or function() end
    end
    if type(listfiles) ~= "function" then
        listfiles = function()
            return {}
        end
    end
    if type(firesignal) ~= "function" then
        firesignal = function() end
    end
    if type(fireproximityprompt) ~= "function" then
        fireproximityprompt = function() end
    end
    if type(firetouchinterest) ~= "function" then
        firetouchinterest = function() end
    end
    if type(sethiddenproperty) ~= "function" then
        sethiddenproperty = function()
            return false
        end
    end
    if type(gethui) ~= "function" then
        gethui = function()
            local ok, coreGui = pcall(function()
                return game:GetService("CoreGui")
            end)
            if ok and coreGui then
                return coreGui
            end
            local players = game:GetService("Players")
            return players.LocalPlayer and players.LocalPlayer:WaitForChild("PlayerGui")
        end
    end

    local reqFn = (type(request) == "function" and request)
        or (type(http_request) == "function" and http_request)
        or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
        or (type(http) == "table" and type(http.request) == "function" and http.request)
        or (type(fluxus) == "table" and type(fluxus.request) == "function" and fluxus.request)
        or nil

    if type(request) ~= "function" and reqFn then
        request = reqFn
    end

    local warnCooldowns = {}
    env.__RealKidWarnOnce = function(tag, msg, cooldownSec)
        local key = tostring(tag or "general")
        local now = os.clock()
        local cd = tonumber(cooldownSec) or 20
        if not warnCooldowns[key] or (now - warnCooldowns[key]) >= cd then
            warnCooldowns[key] = now
            warn("[RealKid Hub] " .. tostring(msg))
        end
    end

    local notifyCooldowns = {}
    env.__RealKidNotify = function(title, text, duration, rateKey, cooldownSec)
        if rateKey then
            local now = os.clock()
            local cd = tonumber(cooldownSec) or 15
            if notifyCooldowns[rateKey] and (now - notifyCooldowns[rateKey]) < cd then
                return false
            end
            notifyCooldowns[rateKey] = now
        end
        if type(env.__RealKidNotifyImpl) == "function" then
            pcall(env.__RealKidNotifyImpl, title, text, duration)
            return true
        end
        return false
    end

    env.__RealKidHttpRequest = function(url, timeoutSec)
        local timeout = tonumber(timeoutSec) or 8
        if type(reqFn) == "function" then
            local ok, res = pcall(reqFn, { Url = url, Method = "GET", Timeout = timeout })
            if not ok then
                return false, tostring(res)
            end
            if type(res) == "table" then
                local code = tonumber(res.StatusCode or res.Status) or 200
                if code < 200 or code >= 300 then
                    return false, "HTTP " .. tostring(code)
                end
                return true, res.Body or res.body or ""
            elseif type(res) == "string" then
                return true, res
            end
            return false, "Invalid HTTP response"
        end
        local ok, body = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(body) == "string" then
            return true, body
        end
        return false, tostring(body)
    end

    env.__RealKidQueueOnTeleport = function(payload)
        local queueFn = (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
            or (type(fluxus) == "table" and type(fluxus.queue_on_teleport) == "function" and fluxus.queue_on_teleport)
            or (type(queue_on_teleport) == "function" and queue_on_teleport)
            or (type(queueteleport) == "function" and queueteleport)
            or nil
        if type(queueFn) == "function" then
            local ok, err = pcall(queueFn, payload)
            if ok then
                return true
            end
            env.__RealKidWarnOnce("queue_err", "queue_on_teleport lỗi: " .. tostring(err), 20)
            return false
        end
        env.__RealKidWarnOnce("queue_missing", "Executor không hỗ trợ queue_on_teleport.", 30)
        return false
    end

    env.__RealKidFetchRobloxPublicServers = function(placeId, mode)
        local pid = tostring(placeId or game.PlaceId)
        local url = "https://games.roblox.com/v1/games/" .. pid .. "/servers/Public?sortOrder=Asc&limit=100"
        local ok, body = env.__RealKidHttpRequest(url, 8)
        if not ok or type(body) ~= "string" or body == "" then
            env.__RealKidWarnOnce("rblx_pub_http", "Roblox Public API fallback lỗi: " .. tostring(body), 20)
            return {}
        end
        local httpService = game:GetService("HttpService")
        local decodedOk, decoded = pcall(httpService.JSONDecode, httpService, body)
        if not decodedOk or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
            return {}
        end
        local curJob = tostring(game.JobId)
        local now = os.time()
        if mode == "menu" then
            local out = {}
            for _, srv in ipairs(decoded.data) do
                if type(srv) == "table" and type(srv.id) == "string" and srv.id ~= "" and srv.id ~= curJob then
                    local playing = tonumber(srv.playing) or 0
                    local maxPlayers = tonumber(srv.maxPlayers) or 12
                    if playing < maxPlayers then
                        out[#out + 1] = {
                            jobId = srv.id,
                            placeId = tonumber(pid) or game.PlaceId,
                            name = string.format("Public (%dms)", tonumber(srv.ping) or 0),
                            player_count = playing,
                            updated_at = now,
                        }
                    end
                end
            end
            return out
        end
        local serverMap = {}
        for _, srv in ipairs(decoded.data) do
            if type(srv) == "table" and type(srv.id) == "string" and srv.id ~= "" and srv.id ~= curJob then
                serverMap[srv.id] = {
                    Count = tonumber(srv.playing) or 0,
                    MaxPlayers = tonumber(srv.maxPlayers) or 12,
                    Ping = tonumber(srv.ping) or 0,
                }
            end
        end
        return serverMap
    end
end
__Init_ExecutorPolyfills()

local function __Load_UINIU()
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local _okCG, CoreGui = pcall(function() return game:GetService("CoreGui") end)
if not _okCG then CoreGui = nil end

local Library = { Controls = {}, Flags = {}, Windows = {}, Version = "2.0" }

local Theme = {
	Background = Color3.fromRGB(27, 30, 36),
	Sidebar = Color3.fromRGB(33, 37, 44),
	Surface = Color3.fromRGB(38, 43, 51),
	Element = Color3.fromRGB(48, 54, 64),
	ElementHover = Color3.fromRGB(60, 67, 79),
	Stroke = Color3.fromRGB(88, 98, 114),
	Text = Color3.fromRGB(248, 249, 252),
	SubText = Color3.fromRGB(205, 210, 222),
	Off = Color3.fromRGB(69, 77, 91),
	Success = Color3.fromRGB(68, 198, 132),
	Warn = Color3.fromRGB(238, 182, 74),
	Error = Color3.fromRGB(235, 87, 99),
	Font = Enum.Font.Gotham,
	FontBold = Enum.Font.GothamBold,
}

Library.Themes = {
	Violet = { Color3.fromRGB(124, 96, 246), Color3.fromRGB(98, 146, 246) },
	Rose = { Color3.fromRGB(228, 92, 136), Color3.fromRGB(238, 142, 102) },
	Emerald = { Color3.fromRGB(54, 190, 134), Color3.fromRGB(64, 158, 228) },
	Sunset = { Color3.fromRGB(232, 106, 72), Color3.fromRGB(224, 68, 124) },
	Ice = { Color3.fromRGB(96, 178, 238), Color3.fromRGB(154, 132, 236) },
}
Library.ThemeNames = { "Violet", "Rose", "Emerald", "Sunset", "Ice" }
Library.EffectNames = { "None", "Snow", "Rain", "Sakura", "Stars", "Embers", "Bubbles", "Fireflies" }

local TabIcons = {
	["ⓘ"] = "rbxassetid://117194610053749",
	["▤"] = "rbxassetid://72203285684743",
	["◆"] = "rbxassetid://74658309187754",
	["◎"] = "rbxassetid://114929017287945",
	["⇄"] = "rbxassetid://119271040819486",
	["▧"] = "rbxassetid://125776467998184",
	["⚔"] = "rbxassetid://89815227241465",
	["✎"] = "rbxassetid://138696307419367",
	["☠"] = "rbxassetid://89401908547230",
	["⚓"] = "rbxassetid://117368273793473",
	["◉"] = "rbxassetid://139722329189430",
	["♣"] = "rbxassetid://130832753420629",
	["⌖"] = "rbxassetid://76100135911825",
	["▥"] = "rbxassetid://86317434523846",
	["↟"] = "rbxassetid://89745363802733",
	["✦"] = "rbxassetid://94036333231756",
	["◇"] = "rbxassetid://93032826374472",
	["⚙"] = "rbxassetid://101463883805422",
	["♢"] = "rbxassetid://111725241873349",
	["≡"] = "rbxassetid://88105946054940",
}

local InputType = Enum.UserInputType
local isTouchDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
Library.IsMobile = isTouchDevice

local infoCache = {}

local function getInfo(t, style, dir)
	style = style or Enum.EasingStyle.Quint
	dir = dir or Enum.EasingDirection.Out
	local key = t .. style.Name .. dir.Name
	local cached = infoCache[key]
	if not cached then
		cached = TweenInfo.new(t, style, dir)
		infoCache[key] = cached
	end
	return cached
end

local function tween(obj, t, props, style, dir)
	local tw = TweenService:Create(obj, getInfo(t, style, dir), props)
	tw:Play()
	return tw
end

local function new(class, props, children)
	local inst = Instance.new(class)
	local parent = nil
	for k, v in pairs(props) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function stroke(parent, color, transparency, thickness)
	return new("UIStroke", {
		Color = color,
		Transparency = transparency,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function pad(parent, l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l),
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r),
		PaddingBottom = UDim.new(0, b),
		Parent = parent,
	})
end

local function label(props)
	local p = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Theme.Font,
		TextSize = 14,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("TextLabel", p)
end

local function rnd(a, b)
	return a + math.random() * (b - a)
end

local function textWidth(text, size, font)
	local ok, v = pcall(function()
		return TextService:GetTextSize(text, size, font, Vector2.new(1000, 100)).X
	end)
	if ok and v then
		return v
	end
	return #text * size * 0.56
end

local function isPress(input)
	return input.UserInputType == InputType.MouseButton1 or input.UserInputType == InputType.Touch
end

local function bindDrag(handle, onBegin, onMove, onEnd)
	local activeInput
	handle.InputBegan:Connect(function(input)
		if activeInput or not isPress(input) then
			return
		end
		activeInput = input
		onBegin(input.Position)
		local move, finish
		move = UserInputService.InputChanged:Connect(function(i)
			if i == input or (input.UserInputType == InputType.MouseButton1 and i.UserInputType == InputType.MouseMovement) then
				onMove(i.Position)
			end
		end)
		finish = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				move:Disconnect()
				finish:Disconnect()
				activeInput = nil
				if input.UserInputType == InputType.Touch then onMove(input.Position) end
				if onEnd then
					onEnd(input.Position, input.UserInputState == Enum.UserInputState.Cancel)
				end
			end
		end)
	end)
end

local function mount(gui)
	local ok = pcall(function()
		if gethui then
			gui.Parent = gethui()
		else
			gui.Parent = CoreGui
		end
	end)
	if not ok or not gui.Parent then
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
end

local function ripple(button, x, scale)
	local width = button.AbsoluteSize.X
	local rel = math.clamp(x - button.AbsolutePosition.X, 0, width)
	local size = width * 1.15 / scale
	local r = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, rel / scale, 0.5, 0),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Parent = button,
	})
	corner(r, 999)
	tween(r, 0.34, { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1 })
	task.delay(0.36, function()
		r:Destroy()
	end)
end

local function opts(o)
	if type(o) == "string" then
		return { Name = o }
	end
	return o or {}
end

function Library:CreateWindow(o)
	o = o or {}
	local name = o.Name or "realkidHub"
	local subtitle = o.Subtitle or "premium"
	local themePair = Library.Themes[o.Theme or "Violet"] or Library.Themes.Violet
	local accent = o.Accent or themePair[1]
	local accent2 = o.Accent2 or themePair[2]
	local toggleKey = o.ToggleKey or Enum.KeyCode.RightShift
	local baseTransparency = o.Transparency or 0.1
	local autoOpen = o.AutoOpen ~= false
	local effectsOn = not isTouchDevice
	if o.Effects ~= nil then
		effectsOn = o.Effects == true
	end

	local env = (getgenv and getgenv()) or _G
	if env.__realkidHub then
		pcall(function()
			env.__realkidHub:Destroy()
		end)
	end

	local Window = {
		Tabs = {},
		Connections = {},
		Open = false,
		Busy = true,
		Alive = true,
		Current = nil,
		Listening = false,
		EffectsEnabled = effectsOn,
		IsMobile = isTouchDevice,
		ThemeName = o.Theme or "Violet",
	}
	env.__realkidHub = Window
	table.insert(Library.Windows, Window)

	local function connect(signal, fn)
		local c = signal:Connect(fn)
		table.insert(Window.Connections, c)
		return c
	end

	local accentRefs = {}
	local searchEntries = {}

	local function A(inst, prop, which)
		table.insert(accentRefs, { inst, prop, which or 1 })
		inst[prop] = (which == 2) and accent2 or accent
		return inst
	end

	local gui = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		DisplayOrder = 999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	mount(gui)
	Window.Gui = gui

	local W, H = 629, 359
	local preferredScale = isTouchDevice and 0.85 or 1.25
	local scaleConfigPath = isTouchDevice and "RealKidUi/MobileScale.txt" or "RealKidUi/PCScale.txt"
	if isfile and readfile and isfile(scaleConfigPath) then
		local ok, savedScale = pcall(readfile, scaleConfigPath)
		savedScale = ok and tonumber(savedScale)
		if savedScale and savedScale > 0 and savedScale < math.huge then preferredScale = savedScale end
	end
	local sidebarW = 162
	local fabSize = 44

	local holder = new("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(W, H),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = baseTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		Parent = gui,
	})
	corner(holder, 12)
	local holderStroke = stroke(holder, Theme.Stroke, 0.15, 1)

	local body = new("Frame", {
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = holder,
	})

	local mainScale = new("UIScale", { Name = "DeviceScale", Parent = holder })
	local viewportConnection
	local function updateScale()
		local viewport = workspace.CurrentCamera.ViewportSize
		local scale = isTouchDevice and preferredScale or preferredScale * math.min(1, viewport.X / 1280, viewport.Y / 720)
		mainScale.Scale = math.max(0.45, math.min(scale, (viewport.X - 24) / W, (viewport.Y - 24) / H))
		local dx = math.max(0, (viewport.X - W * mainScale.Scale) / 2)
		local dy = math.max(0, (viewport.Y - H * mainScale.Scale) / 2)
		holder.Position = UDim2.new(0.5, math.clamp(holder.Position.X.Offset, -dx, dx),
			0.5, math.clamp(holder.Position.Y.Offset, -dy, dy))
	end
	local function watchViewport()
		if viewportConnection then viewportConnection:Disconnect() end
		local camera = workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
			updateScale()
		end
	end
	connect(workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	local effectLayer = new("Frame", {
		Name = "Effects",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 0,
		Parent = holder,
	})

	local fx = {
		Name = "None",
		Amount = isTouchDevice and 24 or 38,
		Speed = 1,
		Area = "Window",
		Color = nil,
	}
	local fxColors = {
		Rain = Color3.fromRGB(150, 190, 255),
		Snow = Color3.fromRGB(255, 255, 255),
		Sakura = Color3.fromRGB(255, 170, 200),
		Stars = Color3.fromRGB(255, 255, 255),
		Embers = Color3.fromRGB(255, 150, 70),
		Bubbles = Color3.fromRGB(160, 215, 255),
		Fireflies = Color3.fromRGB(255, 236, 130),
	}
	local particles = {}
	local fxToken = 0
	local spawners = {}

	local function faller(token, p, dmin, dmax, sway, drift, onStart, extra)
		local first = true
		local function run()
			if token ~= fxToken or not p.Parent then
				return
			end
			local x = math.random()
			local y0 = first and math.random() or 0
			local yOff = first and 0 or -14
			first = false
			if onStart then
				onStart()
			end
			local dur = rnd(dmin, dmax) / fx.Speed
			p.Position = UDim2.new(x, 0, y0, yOff)
			local goal = { Position = UDim2.new(x + (drift or rnd(-sway, sway)), 0, 1, 14) }
			if extra then
				for k, v in pairs(extra()) do
					goal[k] = v
				end
			end
			local tw = tween(p, math.max(0.15, dur * (1 - y0)), goal, Enum.EasingStyle.Linear)
			tw.Completed:Connect(run)
		end
		run()
	end

	local function riser(token, p, dmin, dmax, sway, fadeOut, startTransparency)
		local first = true
		local function run()
			if token ~= fxToken or not p.Parent then
				return
			end
			local x = math.random()
			local y0 = first and math.random() or 1
			local yOff = first and 0 or 14
			first = false
			local dur = rnd(dmin, dmax) / fx.Speed
			p.Position = UDim2.new(x, 0, y0, yOff)
			p.BackgroundTransparency = startTransparency
			local goal = { Position = UDim2.new(x + rnd(-sway, sway), 0, 0, -14) }
			if fadeOut then
				goal.BackgroundTransparency = 1
			end
			local tw = tween(p, math.max(0.2, dur * y0), goal, Enum.EasingStyle.Linear)
			tw.Completed:Connect(run)
		end
		run()
	end

	spawners.Rain = function(token, color)
		local p = new("Frame", {
			Size = UDim2.fromOffset(1, math.random(10, 20)),
			BackgroundColor3 = color,
			BackgroundTransparency = rnd(0.4, 0.75),
			BorderSizePixel = 0,
			Rotation = 10,
			Parent = effectLayer,
		})
		table.insert(particles, p)
		faller(token, p, 0.5, 0.95, 0, -0.05)
	end

	spawners.Snow = function(token, color)
		local size = math.random(3, 7)
		local p = new("Frame", {
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			BackgroundTransparency = rnd(0.1, 0.5),
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, 8)
		table.insert(particles, p)
		faller(token, p, 4.5, 8, 0.09)
	end

	spawners.Sakura = function(token, color)
		local p = new("Frame", {
			Size = UDim2.fromOffset(math.random(7, 11), math.random(5, 7)),
			BackgroundColor3 = color,
			BackgroundTransparency = rnd(0.1, 0.4),
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, 4)
		table.insert(particles, p)
		faller(token, p, 5, 9, 0.14, nil, function()
			p.Rotation = rnd(0, 360)
		end, function()
			return { Rotation = p.Rotation + rnd(180, 540) }
		end)
	end

	spawners.Stars = function(token, color)
		local size = math.random(1, 3)
		local p = new("Frame", {
			Position = UDim2.fromScale(math.random(), math.random()),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			BackgroundTransparency = rnd(0.1, 0.5),
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, 3)
		table.insert(particles, p)
		local tw = TweenService:Create(
			p,
			TweenInfo.new(rnd(1.2, 3) / fx.Speed, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, math.random() * 2),
			{ BackgroundTransparency = 0.95 }
		)
		tw:Play()
	end

	spawners.Embers = function(token, color)
		local size = math.random(2, 4)
		local p = new("Frame", {
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, 4)
		table.insert(particles, p)
		riser(token, p, 2.5, 5, 0.08, true, 0.1)
	end

	spawners.Bubbles = function(token, color)
		local size = math.random(8, 20)
		local p = new("Frame", {
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.93,
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, size)
		stroke(p, color, 0.5, 1)
		table.insert(particles, p)
		riser(token, p, 5, 10, 0.07, false, 0.93)
	end

	spawners.Fireflies = function(token, color)
		local p = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(math.random(), math.random()),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			Parent = effectLayer,
		})
		corner(p, 4)
		stroke(p, color, 0.75, 3)
		table.insert(particles, p)
		local pulse = TweenService:Create(
			p,
			TweenInfo.new(rnd(0.8, 1.8) / fx.Speed, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, math.random()),
			{ BackgroundTransparency = 0.85 }
		)
		pulse:Play()
		local x, y = p.Position.X.Scale, p.Position.Y.Scale
		local function wander()
			if token ~= fxToken or not p.Parent then
				return
			end
			x = math.clamp(x + rnd(-0.14, 0.14), 0.02, 0.98)
			y = math.clamp(y + rnd(-0.14, 0.14), 0.02, 0.98)
			local tw = tween(p, rnd(2, 4) / fx.Speed, { Position = UDim2.fromScale(x, y) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			tw.Completed:Connect(wander)
		end
		wander()
	end

	local function stopEffect()
		fxToken += 1
		for _, p in ipairs(particles) do
			p:Destroy()
		end
		table.clear(particles)
	end

	local function applyEffect()
		stopEffect()
		local spawner = spawners[fx.Name]
		effectLayer.Parent = (fx.Area == "Screen") and gui or holder
		effectLayer.ClipsDescendants = fx.Area ~= "Screen"
		if not spawner or not Window.EffectsEnabled then
			return
		end
		local token = fxToken
		local color = fx.Color or fxColors[fx.Name] or Color3.new(1, 1, 1)
		local count = fx.Amount
		if fx.Name == "Bubbles" or fx.Name == "Fireflies" then
			count = math.min(count, 24)
		end
		for _ = 1, count do
			spawner(token, color)
		end
	end

	local pendingFx = 0
	local function scheduleEffect()
		pendingFx += 1
		local mine = pendingFx
		task.delay(0.25, function()
			if mine == pendingFx and Window.Open and Window.Alive then
				applyEffect()
			end
		end)
	end

	function Window:SetEffect(effectName)
		fx.Name = effectName
		if Window.Open then
			applyEffect()
		end
	end

	function Window:SetEffectOption(key, value)
		fx[key] = value
		scheduleEffect()
	end

	function Window:SetEffectColor(color)
		fx.Color = color
		scheduleEffect()
	end

	local topbar = new("Frame", {
		Name = "Topbar",
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Parent = body,
	})

	local logo = new("Frame", {
		Position = UDim2.new(0, 14, 0.5, -12),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		Parent = topbar,
	})
	A(logo, "BackgroundColor3")
	corner(logo, 999)
	corner(new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "rbxassetid://96220014754961",
		Parent = logo,
	}), 999)

	local titleRow = new("Frame", {
		Position = UDim2.new(0, 48, 0, 0),
		Size = UDim2.new(1, -246, 1, 0),
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Parent = topbar,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = titleRow,
	})
	local titleLabel = label({
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = name,
		Font = Theme.FontBold,
		TextSize = 15,
		TextColor3 = Theme.Text,
		LayoutOrder = 1,
		Parent = titleRow,
	})
	local badge = new("Frame", {
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = titleRow,
	})
	corner(badge, 5)
	stroke(badge, Theme.Stroke, 0.4, 1)
	pad(badge, 6, 0, 6, 0)
	label({
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = subtitle,
		TextSize = 10,
		TextColor3 = Theme.SubText,
		Parent = badge,
	})

	local controls = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
		Parent = topbar,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = controls,
	})

	local function controlButton(image, order, hoverColor)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 0.65,
			AutoButtonColor = false,
			Text = "",
			Font = Theme.FontBold,
			TextSize = 14,
			TextColor3 = Theme.SubText,
			LayoutOrder = order,
			Parent = controls,
		})
		local icon = new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1,
			Image = image, ImageColor3 = Theme.SubText, Parent = b,
		})
		corner(b, 7)
		if not isTouchDevice then
			b.MouseEnter:Connect(function()
				tween(icon, 0.14, { ImageColor3 = Theme.Text })
				tween(b, 0.14, { BackgroundColor3 = hoverColor, BackgroundTransparency = 0.1 })
			end)
			b.MouseLeave:Connect(function()
				tween(icon, 0.16, { ImageColor3 = Theme.SubText })
				tween(b, 0.16, { BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.65 })
			end)
		end
		return b
	end

	local closeBtn = controlButton("rbxassetid://73070135088117", 1, Theme.ElementHover)

	new("Frame", {
		Position = UDim2.new(0, 0, 0, 46),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = body,
	})

	local sidebar = new("Frame", {
		Name = "Sidebar",
		Position = UDim2.new(0, 0, 0, 47),
		Size = UDim2.new(0, sidebarW, 1, -47),
		BackgroundColor3 = Theme.Sidebar,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = body,
	})
	corner(sidebar, 12)
	new("Frame", {
		Position = UDim2.new(0, sidebarW, 0, 47),
		Size = UDim2.new(0, 1, 1, -47),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = body,
	})

	local tabScroll = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -28),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = sidebar,
	})

	local pill_ = new("Frame", {
		Position = UDim2.new(0, 8, 0, 17),
		Size = UDim2.fromOffset(3, 14),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		ZIndex = 2,
		Visible = false,
		Parent = tabScroll,
	})
	corner(pill_, 2)
	A(pill_, "BackgroundColor3")

	local hint = label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -8),
		Size = UDim2.new(1, -24, 0, 14),
		Text = isTouchDevice and "" or (toggleKey.Name .. " to toggle"),
		TextSize = 10,
		TextColor3 = Theme.SubText,
		TextTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = sidebar,
	})

	local content = new("Frame", {
		Name = "Content",
		Position = UDim2.new(0, sidebarW + 1, 0, 47),
		Size = UDim2.new(1, -(sidebarW + 1), 1, -47),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = body,
	})

	local setOpen
	local statusList = {}
	local statusIndex = 1
	local pillMode = "idle"
	local noteQueue = {}
	local pumping = false

	local PILL_H = 42

	local pill = new("Frame", {
		Name = "Pill",
		Visible = false,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(100, PILL_H),
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 20,
		Parent = gui,
	})
	corner(pill, 10)
	stroke(pill, Theme.Stroke, 0.2, 1)

	local idle = new("Frame", {
		Name = "Idle",
		Visible = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = pill,
	})
	local statusDot = new("Frame", {
		Position = UDim2.new(0, 14, 0.5, -3),
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Theme.Success,
		BorderSizePixel = 0,
		Parent = idle,
	})
	corner(statusDot, 3)
	local statusLbl = label({
		Position = UDim2.new(0, 28, 0.5, -7),
		Size = UDim2.new(1, -40, 0, 14),
		Text = "online",
		TextSize = 11,
		TextColor3 = Theme.SubText,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = idle,
	})

	local note = new("Frame", {
		Name = "Note",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = pill,
	})
	local noteIcon = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = note,
	})
	corner(noteIcon, 7)
	local noteGlyph = new("ImageLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		Image = "rbxassetid://117194610053749",
		ImageColor3 = Color3.new(1, 1, 1),
		ImageTransparency = 1,
		Parent = noteIcon,
	})
	local noteTitle = label({
		Position = UDim2.new(0, 44, 0, 6),
		Size = UDim2.new(1, -56, 0, 16),
		Font = Theme.FontBold,
		TextSize = 13,
		TextColor3 = Theme.Text,
		TextTransparency = 1,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = note,
	})
	local noteBody = label({
		Position = UDim2.new(0, 44, 0, 22),
		Size = UDim2.new(1, -56, 0, 15),
		TextSize = 11,
		TextColor3 = Theme.SubText,
		TextTransparency = 1,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = note,
	})

	local idleParts = {
		{ statusDot, "BackgroundTransparency" },
		{ statusLbl, "TextTransparency" },
	}
	local noteParts = {
		{ noteIcon, "BackgroundTransparency" },
		{ noteGlyph, "ImageTransparency" },
		{ noteTitle, "TextTransparency" },
		{ noteBody, "TextTransparency" },
	}

	local function fadeParts(parts, target, t)
		for _, part in ipairs(parts) do
			if t > 0 then
				tween(part[1], t, { [part[2]] = target })
			else
				part[1][part[2]] = target
			end
		end
	end

	local function idleWidth()
		local sw = textWidth(statusLbl.Text, 11, Theme.Font)
		return math.clamp(40 + sw, 100, 320)
	end

	local function statusText()
		local n = #statusList
		if n == 0 then
			return "online", Theme.SubText, Theme.Success
		end
		statusIndex = ((statusIndex - 1) % n) + 1
		return statusList[statusIndex].text, Theme.Text, accent
	end

	local function renderStatus()
		local text, color, dotColor = statusText()
		statusLbl.Text = text
		statusLbl.TextColor3 = color
		statusDot.BackgroundColor3 = dotColor
		if pillMode == "idle" and Window.Alive then
			tween(pill, 0.24, { Size = UDim2.fromOffset(idleWidth(), PILL_H) })
		end
	end

	local dotPulse = TweenService:Create(
		statusDot,
		TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ BackgroundTransparency = 0.7 }
	)

	local function updateDotPulse()
		if pillMode ~= "idle" then
			dotPulse:Cancel()
			return
		end
		if Window.EffectsEnabled and #statusList > 0 then
			dotPulse:Play()
		else
			dotPulse:Cancel()
			statusDot.BackgroundTransparency = 0
		end
	end

	local rotating = false
	local function rotateStatus()
		while Window.Alive and #statusList > 1 do
			task.wait(2.6)
			if Window.Alive and pillMode == "idle" and #statusList > 1 then
				statusIndex += 1
				tween(statusLbl, 0.15, { TextTransparency = 1 })
				task.wait(0.16)
				renderStatus()
				tween(statusLbl, 0.2, { TextTransparency = 0 })
			end
		end
		rotating = false
	end
	function Window:SetStatus(key, text)
		for i, s in ipairs(statusList) do
			if s.key == key then
				if text then
					s.text = text
				else
					table.remove(statusList, i)
				end
				renderStatus()
				updateDotPulse()
				return
			end
		end
		if text then
			table.insert(statusList, { key = key, text = text })
			statusIndex = #statusList
			if #statusList > 1 and not rotating then
				rotating = true
				task.spawn(rotateStatus)
			end
			renderStatus()
			updateDotPulse()
		end
	end

	function Window:ClearStatus(key)
		Window:SetStatus(key, nil)
	end

	fadeParts(noteParts, 1, 0)
	pill.Size = UDim2.fromOffset(idleWidth(), PILL_H)

	local function measureNote(n)
		local tw = textWidth(n.Title, 13, Theme.FontBold)
		local cw = n.Content ~= "" and textWidth(n.Content, 11, Theme.Font) or 0
		local maxW = math.max(220, math.min(400, gui.AbsoluteSize.X - 24))
		local avail = maxW - 64
		local lines = cw > 0 and math.clamp(math.ceil(cw / avail), 1, 2) or 0
		local w
		if lines >= 2 then
			w = maxW
		else
			w = math.clamp(44 + math.max(tw, cw) + 20, 220, maxW)
		end
		local h = lines == 0 and 40 or (29 + lines * 15)
		return w, h, lines
	end

	local function showNote(n)
		local colors = { Info = accent, Success = Theme.Success, Warn = Theme.Warn, Error = Theme.Error }
		local glyphs = { Info = "rbxassetid://117194610053749", Success = "rbxassetid://83827110621355", Warn = "rbxassetid://76712741040235", Error = "rbxassetid://73070135088117" }
		local kind = colors[n.Type] and n.Type or "Info"
		local w, h, lines = measureNote(n)
		if pillMode == "note" then
			fadeParts(noteParts, 1, 0.12)
			task.wait(0.13)
		else
			dotPulse:Cancel()
			fadeParts(idleParts, 1, 0.14)
			pillMode = "note"
			task.wait(0.1)
		end
		if not Window.Alive then
			return
		end
		noteIcon.BackgroundColor3 = colors[kind]
		noteGlyph.Image = glyphs[kind]
		noteTitle.Text = n.Title
		noteBody.Text = n.Content
		noteBody.Visible = lines > 0
		noteBody.Size = UDim2.new(1, -56, 0, math.max(lines, 1) * 15)
		noteTitle.Position = lines > 0 and UDim2.new(0, 44, 0, 6) or UDim2.new(0, 44, 0.5, -8)
		pill.Visible = true
		tween(pill, 0.25, { Size = UDim2.fromOffset(w, h) })
		task.wait(0.1)
		fadeParts(noteParts, 0, 0.18)
		task.wait(#noteQueue > 0 and math.min(n.Duration, 1.5) or n.Duration)
	end

	local function returnToIdle()
		fadeParts(noteParts, 1, 0.12)
		task.wait(0.13)
		if not Window.Alive then
			return
		end
		pillMode = "idle"
		pill.Visible = false
	end

	local function pump()
		if pumping then
			return
		end
		pumping = true
		task.spawn(function()
			while Window.Alive do
				while #noteQueue > 0 and Window.Alive do
					showNote(table.remove(noteQueue, 1))
				end
				if not Window.Alive then
					break
				end
				returnToIdle()
				if #noteQueue == 0 then
					break
				end
			end
			pumping = false
		end)
	end

	function Window:Notify(arg)
		local n = arg or {}
		local item = {
			Title = tostring(n.Title or "Notice"),
			Content = tostring(n.Content or n.Text or ""),
			Type = n.Type or "Info",
			Duration = n.Duration or 3.5,
		}
		if #noteQueue >= 5 then
			table.remove(noteQueue, 1)
		end
		table.insert(noteQueue, item)
		pump()
	end

	local fabHome = o.ButtonPosition or UDim2.new(0, 38, 0.45, 0)
	local fab = new("TextButton", {
		Name = "OpenButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = fabHome,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Theme.Surface,
		BackgroundTransparency = 0.04,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 10,
		Visible = false,
		Parent = gui,
	})
	corner(fab, 999)
	local fabStroke = stroke(fab, Color3.new(1, 1, 1), 0, 1.5)
	corner(new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "rbxassetid://96220014754961",
		Parent = fab,
	}), 999)

	if not isTouchDevice then
		fab.MouseEnter:Connect(function()
			tween(fabStroke, 0.15, { Color = Color3.new(1, 1, 1), Transparency = 0 })
			tween(fab, 0.15, { BackgroundColor3 = Theme.Element })
		end)
		fab.MouseLeave:Connect(function()
			tween(fabStroke, 0.18, { Color = Color3.new(1, 1, 1), Transparency = 0 })
			tween(fab, 0.18, { BackgroundColor3 = Theme.Surface })
		end)
	end

	local function clampFab(pos)
		local vp = gui.AbsoluteSize
		local x = math.clamp(pos.X.Scale * vp.X + pos.X.Offset, fabSize / 2 + 4, vp.X - fabSize / 2 - 4)
		local y = math.clamp(pos.Y.Scale * vp.Y + pos.Y.Offset, fabSize / 2 + 4, vp.Y - fabSize / 2 - 4)
		return UDim2.fromOffset(x, y)
	end

	local fabOrigin, fabMoved, fabStartPos
	bindDrag(fab, function(p)
		fabOrigin = p
		fabMoved = false
		fabStartPos = fab.Position
		if not Window.Busy then
			tween(fab, 0.1, { Size = UDim2.fromOffset(fabSize - 4, fabSize - 4) })
		end
	end, function(p)
		if Window.Busy then
			return
		end
		local d = p - fabOrigin
		if d.Magnitude > 8 then
			fabMoved = true
		end
		if fabMoved then
			fab.Position = clampFab(UDim2.new(fabStartPos.X.Scale, fabStartPos.X.Offset + d.X, fabStartPos.Y.Scale, fabStartPos.Y.Offset + d.Y))
		end
	end, function(_, cancelled)
		if Window.Busy then
			return
		end
		tween(fab, 0.18, { Size = UDim2.fromOffset(fabSize, fabSize) })
		if fabMoved then
			fabHome = fab.Position
		elseif not cancelled then
			setOpen(not Window.Open)
		end
	end)

	function setOpen(v)
		if v == Window.Open or Window.Busy or not Window.Alive then return end
		Window.Open = v
		holder.Visible = v
		fab.Visible = true
		fab.Size = UDim2.fromOffset(fabSize, fabSize)
		if v then
			holder.BackgroundTransparency = baseTransparency
			holderStroke.Transparency = 0.15
			applyEffect()
		else
			stopEffect()
		end
	end

	function Window:Toggle()
		setOpen(not Window.Open)
	end

	function Window:SetVisible(v)
		setOpen(v)
	end

	function Window:SetToggleKey(key)
		toggleKey = key
		if not isTouchDevice then
			hint.Text = key.Name .. " to toggle"
		end
	end

	function Window:SetOpacity(t)
		baseTransparency = t
		if Window.Open and not Window.Busy then
			holder.BackgroundTransparency = t
		end
	end

	function Window:SetBorderAnimation(_) end

	function Window:SetEffectsEnabled(v, silent)
		v = v == true
		Window.EffectsEnabled = v
		if Window.Open then
			applyEffect()
		else
			stopEffect()
		end
		updateDotPulse()
		if not silent then
			Window:Notify({
				Title = "Effects",
				Content = v and (isTouchDevice and "On. May lag on weak phones" or "Enabled") or "Disabled",
				Type = v and (isTouchDevice and "Warn" or "Success") or "Info",
				Duration = 2.5,
			})
		end
	end

	function Window:SetAccent(c1, c2)
		accent, accent2 = c1, c2
		for _, r in ipairs(accentRefs) do
			if r[1].Parent then
				r[1][r[2]] = (r[3] == 2) and accent2 or accent
			end
		end
		if Window.Current then
			Window.Current.IconLabel.ImageColor3 = accent
		end
		renderStatus()
	end

	function Window:SetTheme(themeName)
		local t = Library.Themes[themeName]
		if t then
			Window.ThemeName = themeName
			Window:SetAccent(t[1], t[2])
		end
	end

	function Window:Destroy()
		if not Window.Alive then
			return
		end
		Window.Alive = false
		if viewportConnection then viewportConnection:Disconnect() end
		table.remove(Library.Windows, table.find(Library.Windows, Window))
		for _, c in ipairs(Window.Connections) do
			c:Disconnect()
		end
		stopEffect()
		gui:Destroy()
		if env.__realkidHub == Window then
			env.__realkidHub = nil
		end
	end

	closeBtn.MouseButton1Click:Connect(function()
		setOpen(false)
	end)

	connect(UserInputService.InputBegan, function(input, processed)
		if Window.Listening or UserInputService:GetFocusedTextBox() or (processed and toggleKey ~= Enum.KeyCode.LeftControl) then
			return
		end
		if input.KeyCode == toggleKey then
			setOpen(not Window.Open)
		end
	end)

	local dragStart, startPos
	bindDrag(topbar, function(p)
		dragStart = p
		startPos = holder.Position
	end, function(p)
		local d = p - dragStart
		holder.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end)

	local resizeHandle = new("ImageButton", {
		Name = "ResizeHandle", AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -4), Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1, AutoButtonColor = false,
		Image = "rbxassetid://120997033468887", ImageColor3 = Theme.SubText,
		ZIndex = 5, Parent = holder,
	})
	local resizeOrigin, resizeScale, resizePosition
	bindDrag(resizeHandle, function(position)
		resizeOrigin = position
		resizeScale = mainScale.Scale
		resizePosition = holder.Position
	end, function(position)
		if not Window.Open then return end
		local delta = position - resizeOrigin
		local maxW = math.max(1, gui.AbsoluteSize.X - holder.AbsolutePosition.X - 6)
		local maxH = math.max(1, gui.AbsoluteSize.Y - holder.AbsolutePosition.Y - 6)
		local limit = math.min(maxW / W, maxH / H)
		local change = (delta.X * W + delta.Y * H) / (W * W + H * H)
		local scale = math.clamp(resizeScale + change, math.min(0.45, limit), limit)
		local shift = (scale - resizeScale) / 2
		holder.Position = UDim2.new(0.5, resizePosition.X.Offset + W * shift, 0.5, resizePosition.Y.Offset + H * shift)
		mainScale.Scale = scale
	end, function(_, cancelled)
		if cancelled or not Window.Alive or mainScale.Scale == resizeScale then return end
		local viewport = workspace.CurrentCamera.ViewportSize
		preferredScale = mainScale.Scale / (isTouchDevice and 1 or math.min(1, viewport.X / 1280, viewport.Y / 720))
		if writefile then local ok, err = pcall(function()
			if isfolder and makefolder and not isfolder("RealKidUi") then makefolder("RealKidUi") end
			writefile(scaleConfigPath, tostring(preferredScale))
		end); if not ok then warn("[RealKid UI] Save scale failed", err) end end
	end)

	local function attach(api, parent, scroller)
		local sectionParent = parent
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end

		local function elementFrame(height, fillAccent, searchName)
			local f = new("Frame", {
				Size = UDim2.new(1, 0, 0, height or 38),
				BackgroundColor3 = fillAccent and accent or Theme.Element,
				BackgroundTransparency = fillAccent and 0.08 or 0.35,
				BorderSizePixel = 0,
				LayoutOrder = nextOrder(),
				Parent = parent,
			})
			corner(f, 8)
			local s = stroke(f, fillAccent and accent or Theme.Stroke, fillAccent and 0.25 or 0.65)
			if fillAccent then
				A(f, "BackgroundColor3")
				A(s, "Color")
			end
			if searchName then
				table.insert(searchEntries, { Name = searchName, Query = string.lower(searchName), Frame = f, Page = scroller })
			end
			return f, s
		end

		local function rowHeight(o2)
			return o2.Desc and (isTouchDevice and 46 or 50) or 38
		end

		local function nameBlock(f, o2, default, rightInset)
			if o2.Desc then
				local l = label({
					Position = UDim2.new(0, 12, 0, 7),
					Size = UDim2.new(1, -rightInset, 0, 17),
					Text = o2.Name or default,
					TextSize = 13,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = f,
				})
				label({
					Position = UDim2.new(0, 12, 0, 26),
					Size = UDim2.new(1, -rightInset, 0, 14),
					Name = "Description",
					Text = o2.Desc,
					TextSize = 11,
					TextColor3 = Theme.SubText,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = f,
				})
				return l
			end
			return label({
				Position = UDim2.new(0, 12, 0, 0),
				Size = UDim2.new(1, -rightInset, 1, 0),
				Text = o2.Name or default,
				TextSize = 13,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = f,
			})
		end

		local function interactive(f, s, target, base, isAccent)
			local rest = base or 0.35
			local hover = math.max(rest - 0.16, 0.04)
			local press = math.max(rest - 0.26, 0)
			if not isTouchDevice then
				target.MouseEnter:Connect(function()
					tween(f, 0.14, { BackgroundTransparency = hover })
					if not isAccent then
						tween(s, 0.14, { Color = Theme.Stroke, Transparency = 0.35 })
					end
				end)
				target.MouseLeave:Connect(function()
					tween(f, 0.16, { BackgroundTransparency = rest })
					if not isAccent then
						tween(s, 0.16, { Color = Theme.Stroke, Transparency = 0.65 })
					end
				end)
			end
			target.InputBegan:Connect(function(input)
				if isPress(input) then
					tween(f, 0.08, { BackgroundTransparency = press })
					local c
					c = input.Changed:Connect(function()
						if input.UserInputState == Enum.UserInputState.End then
							c:Disconnect()
							tween(f, 0.16, { BackgroundTransparency = rest })
						end
					end)
				end
			end)
		end

		local function dragTrack(target, update)
			bindDrag(target, function(p)
				scroller.ScrollingEnabled = false
				update(p)
			end, update, function()
				scroller.ScrollingEnabled = true
			end)
		end

		local function setFlag(o2, value)
			if o2.Flag then
				Library.Flags[o2.Flag] = value
			end
		end

		function api:Section(arg)
			local o2 = opts(arg)
			local card = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Theme.Surface,
				BackgroundTransparency = 0.15,
				BorderSizePixel = 0,
				LayoutOrder = nextOrder(),
				Parent = sectionParent,
			})
			corner(card, 10)
			stroke(card, Theme.Stroke, 0.35)
			pad(card, isTouchDevice and 8 or 10, isTouchDevice and 8 or 10, isTouchDevice and 8 or 10, isTouchDevice and 8 or 10)
			new("UIListLayout", { Padding = UDim.new(0, isTouchDevice and 4 or 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card })
			local head = new("Frame", {
				Size = UDim2.new(1, 0, 0, 18),
				BackgroundTransparency = 1,
				LayoutOrder = 0,
				Parent = card,
			})
			label({
				Position = UDim2.new(0, 2, 0, 0),
				Size = UDim2.new(1, -4, 1, 0),
				Text = string.upper(o2.Name or "Section"),
				Font = Theme.FontBold,
				TextSize = 11,
				TextColor3 = Theme.SubText,
				Parent = head,
			})
			if api.Page then parent = card end
			local sec = {}
			attach(sec, card, scroller)
			return sec
		end

		function api:AddParagraph(o2)
			local frame = elementFrame(0)
			frame.AutomaticSize = Enum.AutomaticSize.Y
			frame:SetAttribute("RealKidParagraphText", o2.Text or "")
			pad(frame, 12, 8, 12, 8)
			new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
			label({ Text = o2.Title or "", Font = Theme.FontBold, TextSize = 13, TextWrapped = true,
				Size = UDim2.new(1, 0, 0, 16), AutomaticSize = Enum.AutomaticSize.Y, Parent = frame })
			local body = label({ Name = "ParagraphBody", Text = o2.Text or "", TextColor3 = Theme.SubText,
				TextSize = 12, TextWrapped = true, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, Parent = frame })
			return { Instance = frame, Set = function(_, text)
				if Window.Alive and body.Text ~= text then body.Text = text end
			end }
		end

		function api:Label(arg)
			local o2 = opts(arg)
			local l = label({
				Size = UDim2.new(1, 0, 0, 18),
				AutomaticSize = Enum.AutomaticSize.Y,
				Text = o2.Name or o2.Text or "",
				TextColor3 = Theme.SubText,
				TextSize = 12,
				TextWrapped = true,
				LayoutOrder = nextOrder(),
				Parent = parent,
			})
			pad(l, 2, 2, 2, 2)
			local obj = {}
			function obj:Set(t)
				l.Text = t
			end
			return obj
		end

		function api:Button(arg)
			local o2 = ... (Còn 6 MB)
