-- bf_farm.lua | Blox Fruits Auto Farm | Luau
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local lp = Players.LocalPlayer

local CFG = {
    farm = true,
    quest = true,
    store = true,
    range = 30,
    tp_step = 6,
    tp_cd = 0.08,
    quest_range = 60,
}

local char, root, hum
local function bind(c)
    char = c
    root = c:WaitForChild("HumanoidRootPart", 5)
    hum = c:WaitForChild("Humanoid", 5)
end
if lp.Character then bind(lp.Character) end
lp.CharacterAdded:Connect(bind)

-- hook namecall: bắt remote attack thật
local attack_remote
local old_namecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local m = getnamecallmethod()
    if m == "FireServer" and self:IsA("RemoteEvent") then
        local n = self.Name:lower()
        if n:find("attack") or n:find("combat") or n:find("hit") or n:find("damage") then
            attack_remote = self
        end
    end
    return old_namecall(self, ...)
end))

-- fallback: dò remote attack trong ReplicatedStorage
local function find_attack_remote()
    if attack_remote then return attack_remote end
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if remotes then
        for _, r in ipairs(remotes:GetChildren()) do
            if r:IsA("RemoteEvent") then
                local n = r.Name:lower()
                if n:find("attack") or n:find("combat") or n:find("hit") then
                    attack_remote = r
                    return r
                end
            end
        end
    end
    return nil
end

-- kill aura: teleport từng bước + attack
local last_tp = 0
local function aura()
    if not CFG.farm or not root or not hum or hum.Health <= 0 then return end
    local now = tick()
    if now - last_tp < CFG.tp_cd then return end

    local best, bd = nil, CFG.range
    for _, o in ipairs(Workspace:GetChildren()) do
        if o:IsA("Model") and o ~= char then
            local h, hrp = o:FindFirstChildOfClass("Humanoid"), o:FindFirstChild("HumanoidRootPart")
            if h and hrp and h.Health > 0 and not Players:GetPlayerFromCharacter(o) then
                local d = (hrp.Position - root.Position).Magnitude
                if d < bd then best, bd = o, d end
            end
        end
    end
    if not best then return end
    last_tp = now

    local hrp = best:FindFirstChild("HumanoidRootPart")
    local dir = hrp.Position - root.Position
    local step = dir.Unit * math.min(CFG.tp_step, dir.Magnitude)
    root.CFrame = CFrame.new(root.Position + step, hrp.Position)

    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(0, 0))
        local r = find_attack_remote()
        if r then r:FireServer() end
    end)
end

-- auto quest
local function quest()
    if not CFG.quest or not root then return end
    for _, o in ipairs(Workspace:GetDescendants()) do
        if o:IsA("Model") and o:FindFirstChild("Humanoid") then
            local n = o.Name:lower()
            if n:find("quest") or n:find("doing") or n:find("fighter") or n:find("sword") then
                local p = o:FindFirstChildOfClass("ProximityPrompt")
                if p then
                    local pos = o:FindFirstChild("Head") and o.Head.Position or o:GetPivot().Position
                    if (pos - root.Position).Magnitude > CFG.quest_range then
                        root.CFrame = CFrame.new(pos + Vector3.new(0, 0, 5))
                        task.wait(0.3)
                    end
                    pcall(function()
                        p:InputHoldBegin()
                        task.wait(p.HoldDuration + 0.05)
                        p:InputHoldEnd()
                    end)
                    task.wait(0.5)
                    return
                end
            end
        end
    end
end

-- auto store fruit
local function store()
    if not CFG.store or not hum then return end
    local bp = lp:FindFirstChild("Backpack")
    if not bp then return end
    for _, it in ipairs(bp:GetChildren()) do
        if it:IsA("Tool") and it.Name:lower():find("fruit") then
            hum:EquipTool(it)
            task.wait(0.15)
            pcall(function()
                local s = lp:FindFirstChild("StoreFruit", true)
                if s and s:IsA("RemoteEvent") then s:FireServer(it.Name) end
            end)
        end
    end
end

-- main loops
RunService.Heartbeat:Connect(function() pcall(aura) end)
task.spawn(function()
    while task.wait(3) do
        pcall(quest)
        pcall(store)
    end
end)

-- API điều khiển
getgenv().BF = {
    toggle = function(v) CFG.farm = v end,
    stop = function() CFG.farm = false end,
    cfg = CFG,
    remote = function() return attack_remote end,
    reset = function()
        CFG.farm = true
        CFG.quest = true
        CFG.store = true
    end,
}

print("[BF] ready — farm=" .. tostring(CFG.farm) .. " range=" .. CFG.range)
