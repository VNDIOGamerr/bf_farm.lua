-- bf_farm.lua | Blox Fruits Auto Farm + Fast Attack | Luau
-- v3 — DREADNOUGHT refit
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local lp = Players.LocalPlayer

local CFG = {
    farm         = true,
    quest        = true,
    store        = true,
    range        = 30,
    tp_step      = 6,
    tp_cd        = 0.08,
    quest_range  = 60,
    attack_wait  = 0.12,
    max_targets  = 8,

    fast_attack  = true,
    fast_mode    = "burst",   -- "burst" | "spam" | "cooldown"
    fast_rate    = 0.02,
    fast_burst   = 12,
    fast_m1_lock = true,
}

local char, root, hum
local function bind(c)
    char = c
    root = c:WaitForChild("HumanoidRootPart", 5)
    hum  = c:WaitForChild("Humanoid", 5)
end
if lp.Character then bind(lp.Character) end
lp.CharacterAdded:Connect(bind)

-- ─────────────────────────────────────────────
-- 1. REMOTE CATALOG
-- ─────────────────────────────────────────────
local attack_remote
local remote_catalog = {}

local function is_attack_name(n)
    return n:find("attack") or n:find("combat") or n:find("hit")
        or n:find("damage") or n:find("m1") or n:find("skill")
end

local function remember_remote(self)
    local n = self.Name:lower()
    remote_catalog[n] = self
    if not attack_remote and is_attack_name(n) then
        attack_remote = self
    end
end

local old_namecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    if getnamecallmethod() == "FireServer" and self:IsA("RemoteEvent") then
        remember_remote(self)
    end
    return old_namecall(self, ...)
end))

local function find_attack_remote()
    if attack_remote then return attack_remote end
    for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("RemoteEvent") then
            local n = d.Name:lower()
            remote_catalog[n] = d
            if is_attack_name(n) then
                attack_remote = d
                return d
            end
        end
    end
    return nil
end

-- ─────────────────────────────────────────────
-- 2. FAST ATTACK
-- ─────────────────────────────────────────────
local fast_state = { hits = 0, last_send = 0 }

local function fast_burst()
    local r = find_attack_remote()
    if not r then return end
    for i = 1, CFG.fast_burst do
        if not CFG.fast_attack or not CFG.farm then break end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton1(Vector2.new(0, 0))
            r:FireServer()
        end)
        fast_state.hits = fast_state.hits + 1
        task.wait(CFG.fast_rate)
    end
end

local function fast_spam()
    if not CFG.fast_attack or not root or not hum or hum.Health <= 0 then return end
    local r = find_attack_remote()
    if not r then return end
    local now = tick()
    if now - fast_state.last_send < CFG.fast_rate then return end
    fast_state.last_send = now
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(0, 0))
        r:FireServer()
    end)
    fast_state.hits = fast_state.hits + 1
end

local skill_remotes = {}
local function track_skill_remotes()
    for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("RemoteEvent") then
            local n = d.Name:lower()
            if n:find("skill") or n:find("ability") or n:find("move") then
                skill_remotes[#skill_remotes + 1] = d
            end
        end
    end
end
track_skill_remotes()

local function fast_cooldown_fire()
    if not CFG.fast_attack or CFG.fast_mode ~= "cooldown" then return end
    if not root or not hum or hum.Health <= 0 then return end
    for _, r in ipairs(skill_remotes) do
        pcall(function() r:FireServer() end)
        task.wait(CFG.fast_rate)
    end
end

local m1_lock_off = false
local function install_m1_unlock()
    if not CFG.fast_m1_lock or m1_lock_off then return end
    local animator = hum and hum:FindFirstChildOfClass("Animator")
    if not animator then return end
    m1_lock_off = true
    local old_anim = animator.LoadAnimation
    animator.LoadAnimation = newcclosure(function(self, anim)
        local track = old_anim(self, anim)
        pcall(function() track:AdjustSpeed(2.5) end)
        return track
    end)
end

-- ─────────────────────────────────────────────
-- 3. AURA
-- ─────────────────────────────────────────────
local last_tp = 0
local function aura()
    if not CFG.farm or not root or not hum or hum.Health <= 0 then return end
    local now = tick()
    if now - last_tp < CFG.tp_cd then return end

    local targets = {}
    for _, o in ipairs(Workspace:GetChildren()) do
        if o:IsA("Model") and o ~= char then
            local h   = o:FindFirstChildOfClass("Humanoid")
            local hrp = o:FindFirstChild("HumanoidRootPart")
            if h and hrp and h.Health > 0 and not Players:GetPlayerFromCharacter(o) then
                local d = (hrp.Position - root.Position).Magnitude
                if d < CFG.range then
                    targets[#targets + 1] = { model = o, dist = d }
                end
            end
        end
    end
    if #targets == 0 then return end

    table.sort(targets, function(a, b) return a.dist < b.dist end)
    last_tp = now

    local count = 0
    for _, t in ipairs(targets) do
        if count >= CFG.max_targets then break end
        local hrp = t.model:FindFirstChild("HumanoidRootPart")
        if not hrp then continue end

        local dir  = hrp.Position - root.Position
        local step = dir.Unit * math.min(CFG.tp_step, dir.Magnitude)
        root.CFrame = CFrame.new(root.Position + step, hrp.Position)

        if CFG.fast_attack and CFG.fast_mode == "burst" then
            fast_burst()
        else
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton1(Vector2.new(0, 0))
                local r = find_attack_remote()
                if r then r:FireServer() end
            end)
        end
        count = count + 1
        task.wait(CFG.attack_wait)
    end
end

-- ─────────────────────────────────────────────
-- 4. QUEST + STORE
-- ─────────────────────────────────────────────
local function quest()
    if not CFG.quest or not root then return end
    for _, o in ipairs(Workspace:GetChildren()) do
        if o:IsA("Model") and o:FindFirstChild("Humanoid") then
            local n = o.Name:lower()
            if n:find("quest") or n:find("doing")
                or n:find("fighter") or n:find("sword") or n:find("knife") then
                local p = o:FindFirstChildOfClass("ProximityPrompt")
                if p then
                    local head = o:FindFirstChild("Head")
                    local pos  = head and head.Position or o:GetPivot().Position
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

-- ─────────────────────────────────────────────
-- 5. MAIN LOOPS
-- ─────────────────────────────────────────────
RunService.Heartbeat:Connect(function()
    pcall(aura)
    if CFG.fast_mode == "spam" then pcall(fast_spam) end
end)

task.spawn(function()
    while task.wait(3) do
        pcall(quest)
        pcall(store)
        if hum then install_m1_unlock() end
    end
end)

task.spawn(function()
    while task.wait(CFG.fast_rate * 2) do
        if CFG.fast_mode == "cooldown" then pcall(fast_cooldown_fire) end
    end
end)

-- ─────────────────────────────────────────────
-- 6. API
-- ─────────────────────────────────────────────
getgenv().BF = {
    toggle      = function(v) CFG.farm = v end,
    stop        = function() CFG.farm = false end,
    cfg         = CFG,
    remote      = function() return attack_remote end,
    remotes     = function() return remote_catalog end,
    skills      = function() return skill_remotes end,
    hits        = function() return fast_state.hits end,

    fast = {
        on    = function() CFG.fast_attack = true end,
        off   = function() CFG.fast_attack = false end,
        mode  = function(m)
            if m == "burst" or m == "spam" or m == "cooldown" then
                CFG.fast_mode = m
            end
        end,
        rate  = function(v) CFG.fast_rate = v end,
        burst = function(v) CFG.fast_burst = v end,
        reset = function() fast_state.hits = 0 end,
    },

    reset = function()
        CFG.farm  = true
        CFG.quest = true
        CFG.store = true
        CFG.fast_attack = true
    end,
}

print("[BF] v3 ready — mode=" .. CFG.fast_mode
    .. " rate=" .. CFG.fast_rate
    .. " burst=" .. CFG.fast_burst
    .. " remotes=" .. tostring(#remote_catalog))
