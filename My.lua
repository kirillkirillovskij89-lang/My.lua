-- ========== ЧАСТЬ 1: RAYFIELD UI + CONFIG ==========
shared.Lokeii = shared.Lokeii or {}

if shared.Lokeii.Rayfield then
    pcall(function() shared.Lokeii.Rayfield:Destroy() end)
    shared.Lokeii.Rayfield = nil
end

local CONFIG = {
    AutoSlap = true,
    SlapRate = 0.08,
    AntiKnockback = true,
    AntiRagdoll = true,
    FallSaveEnabled = true,
    AutoMeteor = true,
    MeteorTpOffset = 3,
    FallTimeThreshold = 0.45,
    MinSafeY = -30,
    MaxNormalHorizSpeed = 42,
    KnockbackHoldTime = 0.12,
}
shared.Lokeii.CONFIG = CONFIG

local ok, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)

if not ok or not Rayfield then
    warn("[Lokeii] Rayfield не загрузился: " .. tostring(Rayfield))
    return
end

shared.Lokeii.Rayfield = Rayfield

local lastNotify = 0
shared.Lokeii.notify = function(title, content, duration)
    if tick() - lastNotify < 1.2 then return end
    lastNotify = tick()
    pcall(function()
        Rayfield:Notify({
            Title = title,
            Content = content,
            Duration = duration or 1.8,
        })
    end)
end

local Window = Rayfield:CreateWindow({
    Name = "Lokeii — TEB Control",
    LoadingTitle = "Lokeii TEB",
    LoadingSubtitle = "The Eternal BOB",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})
shared.Lokeii.Window = Window

local TabMain = Window:CreateTab("Основное", 4483362458)
TabMain:CreateSection("Слапы")
TabMain:CreateToggle({
    Name = "Авто-слап (DamageEvent)",
    CurrentValue = CONFIG.AutoSlap,
    Flag = "AutoSlap",
    Callback = function(v) CONFIG.AutoSlap = v end,
})
TabMain:CreateSlider({
    Name = "Частота слапа",
    Range = { 0.02, 0.5 },
    Increment = 0.01,
    Suffix = " сек",
    CurrentValue = CONFIG.SlapRate,
    Flag = "SlapRate",
    Callback = function(v) CONFIG.SlapRate = v end,
})

local TabCombat = Window:CreateTab("Бой", 4483362458)
TabCombat:CreateSection("Метеоры")
TabCombat:CreateToggle({
    Name = "Авто-метеор",
    CurrentValue = CONFIG.AutoMeteor,
    Flag = "AutoMeteor",
    Callback = function(v) CONFIG.AutoMeteor = v end,
})
TabCombat:CreateSlider({
    Name = "Отступ от метеора",
    Range = { 1, 8 },
    Increment = 0.5,
    Suffix = " стадов",
    CurrentValue = CONFIG.MeteorTpOffset,
    Flag = "MeteorTpOffset",
    Callback = function(v) CONFIG.MeteorTpOffset = v end,
})
TabCombat:CreateButton({
    Name = "TP к боссу",
    Callback = function()
        if shared.Lokeii.F and shared.Lokeii.F.teleportToBoss then
            shared.Lokeii.F.teleportToBoss()
        end
    end,
})

local TabSurvival = Window:CreateTab("Выживание", 4483362458)
TabSurvival:CreateSection("Защита")
TabSurvival:CreateToggle({
    Name = "Анти-нокбэк",
    CurrentValue = CONFIG.AntiKnockback,
    Flag = "AntiKnockback",
    Callback = function(v) CONFIG.AntiKnockback = v end,
})
TabSurvival:CreateToggle({
    Name = "Анти-рагдолл",
    CurrentValue = CONFIG.AntiRagdoll,
    Flag = "AntiRagdoll",
    Callback = function(v) CONFIG.AntiRagdoll = v end,
})
TabSurvival:CreateToggle({
    Name = "ТП-страховка от падения",
    CurrentValue = CONFIG.FallSaveEnabled,
    Flag = "FallSave",
    Callback = function(v) CONFIG.FallSaveEnabled = v end,
})

print("[Lokeii] Часть 1 загружена: Rayfield UI")
-- ========== ЧАСТЬ 2: УТИЛИТЫ ==========
shared.Lokeii = shared.Lokeii or {}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local U = {}
U.LocalPlayer = LocalPlayer
U.Workspace = Workspace

function U.getChar()
    return LocalPlayer.Character
end

function U.getHum()
    local char = U.getChar()
    return char and char:FindFirstChildOfClass("Humanoid") or nil
end

function U.getHRP()
    local char = U.getChar()
    return char and char:FindFirstChild("HumanoidRootPart") or nil
end

function U.findBoss()
    return Workspace:FindFirstChild("bobBoss")
end

function U.hasGround(hrp)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { U.getChar() }
    return Workspace:Raycast(hrp.Position, Vector3.new(0, -8, 0), params) ~= nil
end

U.state = {
    safePosition = nil,
    lastGroundedTime = 0,
    kbUntil = 0,
    lastSlap = 0,
    fallSaveCooldown = 0,
    meteorCooldown = 0,
}

shared.Lokeii.U = U
print("[Lokeii] Часть 2 загружена: утилиты")
-- ========== ЧАСТЬ 3: БОЕВЫЕ ФУНКЦИИ ==========
shared.Lokeii = shared.Lokeii or {}

local Workspace = game:GetService("Workspace")
local CONFIG = shared.Lokeii.CONFIG
local U = shared.Lokeii.U
local state = U.state
local notify = shared.Lokeii.notify

local F = {}

-- Анти-нокбэк: гасим только горизонталь, вертикаль не трогаем
function F.updateAntiKnockback()
    if not CONFIG.AntiKnockback then return end
    local hrp = U.getHRP()
    local hum = U.getHum()
    if not hrp or not hum then return end

    local vel = hrp.AssemblyLinearVelocity
    local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
    local isRagdoll = hum:GetState() == Enum.HumanoidStateType.Ragdoll or hum.PlatformStand

    local now = tick()
    if isRagdoll or horiz > CONFIG.MaxNormalHorizSpeed then
        state.kbUntil = now + CONFIG.KnockbackHoldTime
    end

    if now < state.kbUntil then
        hrp.AssemblyLinearVelocity = Vector3.new(0, vel.Y, 0)

        local char = U.getChar()
        if char then
            for _, v in ipairs(char:GetDescendants()) do
                if v:IsA("LinearVelocity") or v:IsA("VectorForce") or v:IsA("BodyVelocity") then
                    v:Destroy()
                end
            end
        end
    end
end

function F.antiRagdoll()
    if not CONFIG.AntiRagdoll then return end
    local hum = U.getHum()
    if hum and (hum:GetState() == Enum.HumanoidStateType.Ragdoll or hum.PlatformStand) then
        hum.PlatformStand = false
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
end

function F.autoSlap()
    if not CONFIG.AutoSlap then return end
    local now = tick()
    if now - state.lastSlap < CONFIG.SlapRate then return end
    state.lastSlap = now

    local boss = U.findBoss()
    if not boss then return end
    local ev = boss:FindFirstChild("DamageEvent")
    if ev and ev:IsA("RemoteEvent") then
        ev:FireServer()
    end
end

function F.findStuckMeteors()
    local found = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower():find("meteor") then
            local isStuck = obj.AssemblyLinearVelocity.Magnitude < 2
            local isBlue = false
            local hl = obj:FindFirstChildOfClass("Highlight")
            if hl and hl.FillColor.B > 0.7 and hl.FillColor.R < 0.5 then
                isBlue = true
            end
            if isStuck or isBlue then
                table.insert(found, obj)
            end
        end
    end
    return found
end

function F.handleAutoMeteor()
    if not CONFIG.AutoMeteor then return end
    local now = tick()
    if now - state.meteorCooldown < 1.2 then return end

    local hrp = U.getHRP()
    if not hrp then return end
    local boss = U.findBoss()
    if not boss then return end
    local bossPart = boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChildWhichIsA("BasePart")
    if not bossPart then return end

    local meteors = F.findStuckMeteors()
    if #meteors == 0 then return end

    local nearest, minDist = nil, math.huge
    for _, m in ipairs(meteors) do
        local d = (hrp.Position - m.Position).Magnitude
        if d < minDist then
            minDist = d
            nearest = m
        end
    end
    if not nearest then return end

    local dirBossToMeteor = (nearest.Position - bossPart.Position).Unit
    local targetPos = nearest.Position - dirBossToMeteor * CONFIG.MeteorTpOffset

    hrp.CFrame = CFrame.new(targetPos, bossPart.Position)
    hrp.AssemblyLinearVelocity = Vector3.zero
    state.kbUntil = 0
    state.lastGroundedTime = now
    if U.hasGround(hrp) then
        state.safePosition = hrp.CFrame
    end

    local char = U.getChar()
    if char then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then tool:Activate() end
    end

    state.meteorCooldown = now
    if notify then notify("Lokeii", "Метеор → BOB") end
end

function F.teleportToBoss()
    local boss = U.findBoss()
    if not boss then
        if notify then notify("Lokeii", "Босс не найден") end
        return
    end
    local bossPart = boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChildWhichIsA("BasePart")
    local hrp = U.getHRP()
    if not bossPart or not hrp then return end

    hrp.CFrame = bossPart.CFrame * CFrame.new(0, 6, 8)
    hrp.AssemblyLinearVelocity = Vector3.zero
    state.kbUntil = 0
    if notify then notify("Lokeii", "ТП к боссу") end
end

function F.fallSave()
    if not CONFIG.FallSaveEnabled then return end
    local hrp = U.getHRP()
    if not hrp then return end
    local now = tick()
    if now - state.fallSaveCooldown < 0.15 then return end

    if U.hasGround(hrp) then
        state.lastGroundedTime = now
        state.safePosition = hrp.CFrame
        return
    end

    local airTime = now - state.lastGroundedTime
    if (airTime > CONFIG.FallTimeThreshold or hrp.Position.Y < CONFIG.MinSafeY)
        and state.safePosition then
        hrp.CFrame = state.safePosition
        hrp.AssemblyLinearVelocity = Vector3.zero
        state.kbUntil = 0
        state.fallSaveCooldown = now
        state.lastGroundedTime = now
        if notify then notify("Lokeii", "ТП-страховка") end
    end
end

shared.Lokeii.F = F
print("[Lokeii] Часть 3 загружена: боевые функции")
-- ========== ЧАСТЬ 4: ОСНОВНОЙ ЦИКЛ ==========
shared.Lokeii = shared.Lokeii or {}

local RunService = game:GetService("RunService")
local U = shared.Lokeii.U
local F = shared.Lokeii.F

if shared.Lokeii.loopConn then
    shared.Lokeii.loopConn:Disconnect()
end

shared.Lokeii.loopConn = RunService.Heartbeat:Connect(function()
    F.updateAntiKnockback()
    F.antiRagdoll()
    F.autoSlap()
    F.handleAutoMeteor()
    F.fallSave()
end)

print("[Lokeii] Часть 4 загружена: цикл запущен")
