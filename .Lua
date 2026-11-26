--[[
    VeySell Hub | Steal a Nightmare Egg
    Mentahan: Auto Steal (10 zone), Auto Hatch, Auto Buy Trail, Sell All
    + Metode: Teleport + Quick Step  /  Teleport & Fast Tween
    UI: Airflow (Glacier)   Key: VEYSELLKEY-<kode>
]]
local Players  = game:GetService("Players")
local RS       = game:GetService("ReplicatedStorage")
local RunS     = game:GetService("RunService")
local UIS      = game:GetService("UserInputService")
local TS       = game:GetService("TweenService")
local HttpS    = game:GetService("HttpService")
local VIM      = game:GetService("VirtualInputManager")
local CoreGui  = game:GetService("CoreGui")
local LP       = Players.LocalPlayer

local ICON    = "rbxassetid://13026626364"
local GETKEY  = "https://getkey-veysell-hub.netlify.app"
local KEYFILE = "VeySellHub_NightmareEgg_Key.txt"
local ZFILE   = "VeySellHub_NightmareZones.json"
local ZONES   = { "Cemetery", "Pizzeria", "Verity", "Forest", "Siren Head", "Temple", "Backrooms", "Circus", "Cosmic", "Inferno" }

local genv = (getgenv and getgenv()) or _G
if genv.VeySellEggStop then pcall(genv.VeySellEggStop) end

local S = {
    dead = false, auto = false, hatch = false, trail = false, busy = false,
    method = "Teleport + Quick Step", tweenSpeed = 900,
    antiRagdoll = true, antiKick = true,
    zones = {}, selZone = "Cemetery",
}
local saved = {}                       -- posisi zone yg disimpan { Name = {x,y,z} }
pcall(function()
    if isfile and isfile(ZFILE) then saved = HttpS:JSONDecode(readfile(ZFILE)) end
end)
local function saveZones() pcall(function() if writefile then writefile(ZFILE, HttpS:JSONEncode(saved)) end end) end

-- ================= helpers =================
local function root() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function alive() local h = hum() return h ~= nil and h.Health > 0 end
local function norm(s) return (tostring(s):lower():gsub("[%s_%-]", "")) end
local function validKey(k) return type(k) == "string" and k:match("^VEYSELLKEY%-[%w%-_]+$") ~= nil and #k >= 17 end
local function copy(t) pcall(function() if setclipboard then setclipboard(t) end end) end
local function mount()
    local ok, p = pcall(function() return (gethui and gethui()) or CoreGui end)
    return ok and p or LP:WaitForChild("PlayerGui")
end
local function wait(t) task.wait(t + math.random() * 0.04) end

local spawnPos
task.spawn(function()
    local r
    repeat r = root() task.wait(.2) until r or S.dead
    spawnPos = r and r.Position
end)

-- ================= PROTEKSI (aktif otomatis) =================
local conns = {}
local function track(c) conns[#conns + 1] = c return c end

-- anti kick (hook)
pcall(function()
    if hookmetamethod and getnamecallmethod then
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            if S.antiKick and self == LP and getnamecallmethod():lower() == "kick" then return end
            return old(self, ...)
        end)
    end
end)

-- anti ragdoll: normalkan, bukan balik-balik ke tempat
local function normalizeChar()
    local c, h, r = LP.Character, hum(), root()
    if not c or not h or not r then return end
    pcall(function()
        for _, st in ipairs({ Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.PlatformStanding }) do
            h:SetStateEnabled(st, false)
        end
        h.PlatformStand = false
        local s = h:GetState()
        if s == Enum.HumanoidStateType.Ragdoll or s == Enum.HumanoidStateType.FallingDown or s == Enum.HumanoidStateType.PlatformStanding then
            h:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("BallSocketConstraint") or d:IsA("HingeConstraint") and d.Name:lower():find("ragdoll") then d:Destroy()
            elseif d:IsA("Motor6D") and not d.Enabled then d.Enabled = true end
        end
        if r.Anchored and not S.busy then r.Anchored = false end
        if not S.busy then
            local v = r.AssemblyLinearVelocity
            if v.Magnitude > 150 then r.AssemblyLinearVelocity = Vector3.new(0, math.min(v.Y, 50), 0) end
            r.AssemblyAngularVelocity = Vector3.zero
        end
    end)
end
track(RunS.Heartbeat:Connect(function() if S.antiRagdoll then normalizeChar() end end))
track(RunS.Stepped:Connect(function()
    if S.busy and LP.Character then
        for _, p in ipairs(LP.Character:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
    end
end))
track(LP.Idled:Connect(function()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController() vu:ClickButton2(Vector2.new())
    end)
end))

-- ================= zona =================
local zcache = {}
local function toPos(o)
    if o:IsA("BasePart") then return o.Position end
    if o:IsA("Model") then return o:GetPivot().Position end
end
local function zonePos(name)
    if saved[name] then local p = saved[name] return Vector3.new(p[1], p[2], p[3]) end
    local c = zcache[name]
    if c and os.clock() - c.t < 60 then return c.p end
    local want, best = norm(name), nil
    for _, o in ipairs(workspace:GetDescendants()) do
        if (o:IsA("Model") or o:IsA("BasePart")) and norm(o.Name) == want then
            local par = o.Parent and norm(o.Parent.Name) or ""
            local score = (par:find("zone") or par:find("area") or par:find("map") or par:find("world")) and 2 or 1
            if o:IsA("Model") then score = score + 0.5 end
            if not best or score > best.s then best = { s = score, o = o } end
        end
    end
    local p = best and toPos(best.o)
    if p then zcache[name] = { p = p, t = os.clock() } end
    return p
end
local function safePos()
    if saved.Safe then local p = saved.Safe return Vector3.new(p[1], p[2], p[3]) end
    for _, o in ipairs(workspace:GetDescendants()) do
        if (o:IsA("BasePart") or o:IsA("Model")) and norm(o.Name):find("safe") then
            local p = toPos(o)
            if p then return p end
        end
    end
    return spawnPos
end

-- ================= gerakan =================
local function tp(pos)
    local r = root()
    if not r or not pos then return false end
    local target = pos + Vector3.new(0, 3, 0)
    -- quick step: lompatan bertahap kalau jauh (lebih aman)
    local d = (target - r.Position).Magnitude
    local hops = math.max(1, math.ceil(d / 250))
    for i = 1, hops do
        r = root()
        if not r or S.dead then return false end
        local p = r.Position:Lerp(target, i / hops)
        r.CFrame = CFrame.new(p) * (r.CFrame - r.Position)
        r.AssemblyLinearVelocity = Vector3.zero
        if hops > 1 then wait(0.03) end
    end
    return true
end
local function fastTween(pos) -- gerak paksa mulus
    local target = pos + Vector3.new(0, 3, 0)
    while not S.dead and root() and (root().Position - target).Magnitude > 3 do
        local dt = RunS.Heartbeat:Wait()
        local r = root()
        local d = target - r.Position
        local step = S.tweenSpeed * dt
        r.CFrame = (d.Magnitude <= step) and CFrame.new(target) or (CFrame.new(r.Position + d.Unit * step) * (r.CFrame - r.Position))
        r.AssemblyLinearVelocity = Vector3.zero
    end
end

-- ================= egg =================
local function eggTool(parent)
    if not parent then return nil end
    for _, t in ipairs(parent:GetChildren()) do
        if t:IsA("Tool") and t.Name:lower():find("egg") then return t end
    end
end
local function carrying() return eggTool(LP.Character) ~= nil end
local function hasEgg() return carrying() or eggTool(LP:FindFirstChild("Backpack")) ~= nil end

local EGG_KEYS = { "egg", "steal", "telur", "grab", "take" }
local function promptPos(p)
    local par = p.Parent
    if par and par:IsA("BasePart") then return par.Position end
    if par and par:IsA("Attachment") then return par.WorldPosition end
    if par and par:IsA("Model") then return par:GetPivot().Position end
end
local function nearestEggPrompt(maxd)
    local r = root()
    if not r then return end
    local best, bd = nil, maxd or 120
    for _, p in ipairs(workspace:GetDescendants()) do
        if p:IsA("ProximityPrompt") and p.Enabled then
            local s = ((p.ActionText or "") .. " " .. (p.ObjectText or "") .. " " .. (p.Parent and p.Parent.Name or "") ..
                " " .. ((p.Parent and p.Parent.Parent) and p.Parent.Parent.Name or "")):lower()
            for _, k in ipairs(EGG_KEYS) do
                if s:find(k, 1, true) then
                    local pos = promptPos(p)
                    if pos then
                        local d = (pos - r.Position).Magnitude
                        if d < bd then best, bd = p, d end
                    end
                    break
                end
            end
        end
    end
    return best
end
local function grabEgg()
    for _ = 1, 4 do
        if S.dead or not S.auto then return false end
        local p = nearestEggPrompt(150)
        if p then
            local pos = promptPos(p)
            local r = root()
            if pos and r and (pos - r.Position).Magnitude > (p.MaxActivationDistance or 10) - 2 then tp(pos + Vector3.new(0, 1, 3)) wait(0.1) end
            pcall(function() p.HoldDuration = 0 end)
            if fireproximityprompt then pcall(fireproximityprompt, p) end
            wait(0.25)
            if hasEgg() then return true end
        else
            wait(0.5)
        end
    end
    return hasEgg()
end
local function dropEgg()
    local t = eggTool(LP.Character)
    if not t then return false end
    pcall(function()
        VIM:SendKeyEvent(true, Enum.KeyCode.Backspace, false, game)
        wait(0.05)
        VIM:SendKeyEvent(false, Enum.KeyCode.Backspace, false, game)
    end)
    wait(0.15)
    if t.Parent == LP.Character then pcall(function() t.Parent = workspace end) end
    wait(0.15)
    return true
end
local function pickDropped()
    local r = root()
    if not r then return false end
    local best, bd = nil, 80
    for _, t in ipairs(workspace:GetChildren()) do
        if t:IsA("Tool") and t.Name:lower():find("egg") then
            local h = t:FindFirstChild("Handle")
            if h then
                local d = (h.Position - r.Position).Magnitude
                if d < bd then best, bd = t, d end
            end
        end
    end
    if not best then
        -- fallback: prompt/pickup terdekat
        local p = nearestEggPrompt(60)
        if p then
            pcall(function() p.HoldDuration = 0 end)
            if fireproximityprompt then pcall(fireproximityprompt, p) end
            wait(0.25)
            return hasEgg()
        end
        return false
    end
    local h = best:FindFirstChild("Handle")
    tp(h.Position + Vector3.new(0, 1, 2))
    wait(0.1)
    if firetouchinterest then pcall(function() firetouchinterest(root(), h, 0) firetouchinterest(root(), h, 1) end) end
    pcall(function() hum():EquipTool(best) end)
    wait(0.25)
    return hasEgg()
end

local function toSafe()
    local sp = safePos()
    if not sp then return end
    if S.method == "Teleport & Fast Tween" then fastTween(sp) else tp(sp) end
end

local function stealZone(name)
    local zp = zonePos(name)
    if not zp then
        genv.VeySellNotify("Posisi zone '" .. name .. "' belum ketemu. Set di tab Setting.")
        wait(1.5)
        return
    end
    S.busy = true
    local ok, err = pcall(function()
        tp(zp) wait(0.5)                              -- tunggu map render
        if not grabEgg() then return end              -- ambil egg
        local fp = zonePos("Forest")
        if fp and name ~= "Forest" then
            tp(fp) wait(0.35)                         -- ke zone forest
            dropEgg()                                 -- egg yg dipegang di-drop
            wait(0.2)
            pickDropped()                             -- ambil lagi yg di-drop (bukan egg sekitar)
        end
        if S.auto then toSafe() wait(0.4) end         -- ke safe zone
    end)
    S.busy = false
    if not ok then warn("[VeySell] " .. tostring(err)) end
end

task.spawn(function()
    local i = 0
    while not S.dead do
        if S.auto and alive() then
            local list = {}
            for _, z in ipairs(ZONES) do if S.zones[z] then list[#list + 1] = z end end
            if #list > 0 then
                i = i % #list + 1
                stealZone(list[i])
            end
        end
        task.wait(0.4)
    end
end)

-- ================= hatch / trail / sell =================
local function guiClick(kw)
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then return false end
    for _, b in ipairs(pg:GetDescendants()) do
        if (b:IsA("TextButton") or b:IsA("ImageButton")) and b.Visible then
            local t = (b:IsA("TextButton") and b.Text or ""):lower() .. " " .. b.Name:lower()
            if t:find(kw, 1, true) then
                local fired = false
                if getconnections then
                    for _, ev in ipairs({ "Activated", "MouseButton1Click" }) do
                        local ok, l = pcall(getconnections, b[ev])
                        if ok then for _, c in ipairs(l) do pcall(function() c:Fire() end) fired = true end end
                    end
                end
                if not fired then
                    local p, s = b.AbsolutePosition, b.AbsoluteSize
                    VIM:SendMouseButtonEvent(p.X + s.X / 2, p.Y + s.Y / 2 + 36, 0, true, game, 0)
                    VIM:SendMouseButtonEvent(p.X + s.X / 2, p.Y + s.Y / 2 + 36, 0, false, game, 0)
                end
                return true
            end
        end
    end
    return false
end
local function fireRemotes(kw)
    local n = 0
    for _, o in ipairs(RS:GetDescendants()) do
        if (o:IsA("RemoteEvent") or o:IsA("RemoteFunction")) and o.Name:lower():find(kw, 1, true) then
            n = n + 1
            task.spawn(function()
                pcall(function()
                    if o:IsA("RemoteFunction") then o:InvokeServer() else o:FireServer() end
                end)
            end)
        end
    end
    return n
end
local function doAction(kw)
    if not guiClick(kw) then fireRemotes(kw) end
end
task.spawn(function()
    while not S.dead do
        if S.hatch then doAction("hatch") end
        task.wait(0.6)
    end
end)
task.spawn(function()
    while not S.dead do
        if S.trail then doAction("trail") end
        task.wait(1.2)
    end
end)

-- ================= floating icon + key + airflow =================
local gui = Instance.new("ScreenGui")
gui.Name = "VeySellEggGui" gui.ResetOnSpawn = false gui.IgnoreGuiInset = true gui.DisplayOrder = 999
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) elseif protectgui then protectgui(gui) end end)
gui.Parent = mount()

local Window, keyFrame, stage = nil, nil, "key"
local airGuis = {}
local uiOn = true
local function toggleUI()
    if stage == "key" and keyFrame then
        keyFrame.Visible = not keyFrame.Visible
        return
    end
    uiOn = not uiOn
    local any = false
    for _, g in ipairs(airGuis) do if g.Parent then any = true pcall(function() g.Enabled = uiOn end) end end
    if not any and Window then pcall(function() Window:Toggle() end) end
end

local float = Instance.new("ImageButton")
float.Size = UDim2.fromOffset(55, 55) float.Position = UDim2.new(0, 15, .4, 0)
float.BackgroundColor3 = Color3.new(0, 0, 0) float.BackgroundTransparency = .45
float.Image = ICON float.ScaleType = Enum.ScaleType.Fit float.AutoButtonColor = false float.ZIndex = 50
float.Parent = gui
Instance.new("UICorner", float).CornerRadius = UDim.new(0, 12)
local fst = Instance.new("UIStroke", float) fst.Color = Color3.fromRGB(120, 200, 255) fst.Thickness = 2.5
local fsc = Instance.new("UIScale", float)
do
    local drag, ds, dp, moved
    float.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            drag, ds, dp, moved = true, i.Position, float.Position, 0
            TS:Create(fsc, TweenInfo.new(.12), { Scale = .88 }):Play()
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - ds
            moved = math.max(moved, d.Magnitude)
            float.Position = UDim2.new(dp.X.Scale, dp.X.Offset + d.X, dp.Y.Scale, dp.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            drag = false
            TS:Create(fsc, TweenInfo.new(.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
            if moved < 8 then toggleUI() end
        end
    end)
end

local function buildAirflow()
    stage = "main"
    local before = {}
    for _, g in ipairs(mount():GetChildren()) do before[g] = true end
    local ok, Airflow = pcall(function()
        return loadstring(game:HttpGet("https://raw.githubusercontent.com/PookiePepelsss/Airflow-UI/refs/heads/main/Source.luau"))()
    end)
    if not ok or not Airflow then warn("[VeySell] Gagal load Airflow") return end

    Window = Airflow:CreateWindow({
        Name = "VeySell Hub | Steal Egg Nightmare", Theme = "Amber",
        ConfigurationSaving = { Enabled = true, FolderName = "VeySellHub" },
    })
    task.delay(.6, function()
        for _, g in ipairs(mount():GetChildren()) do
            if g:IsA("ScreenGui") and not before[g] and g ~= gui then airGuis[#airGuis + 1] = g end
        end
    end)
    genv.VeySellNotify = function(msg)
        pcall(function() Window:Notify({ Title = "VeySell Hub", Content = msg, Type = "Info", Duration = 4 }) end)
    end

    -- ===== Steal =====
    local T = Window:CreateTab({ Name = "Steal", Icon = "gamepad-2" })
    T:CreateSection("Auto Steal")
    T:CreateDropdown({
        Name = "Metode", Desc = "Pilih cara ambil & kirim egg",
        Options = { "Teleport + Quick Step", "Teleport & Fast Tween" }, Default = "Teleport + Quick Step", Flag = "Method",
        Callback = function(v) S.method = (type(v) == "table") and v[1] or v end,
    })
    T:CreateSlider({
        Name = "Kecepatan Fast Tween", Desc = "Gerak paksa ke Safe Zone", Min = 100, Max = 1500, Default = 900, Step = 50,
        Flag = "TweenSpeed", Callback = function(v) S.tweenSpeed = v end,
    })
    T:CreateToggle({
        Name = "Auto Steal", Desc = "TP zone → ambil egg → Forest → ambil lagi → Safe Zone", Default = false,
        Callback = function(v) S.auto = v if not v then S.busy = false end end,
    })
    T:CreateSection("Zone")
    for _, z in ipairs(ZONES) do
        T:CreateToggle({
            Name = z, Default = false, Flag = "Zone_" .. z,
            Callback = function(v) S.zones[z] = v end,
        })
    end

    -- ===== Auto =====
    local A = Window:CreateTab({ Name = "Auto", Icon = "zap" })
    A:CreateToggle({ Name = "Auto Hatch", Default = false, Callback = function(v) S.hatch = v end })
    A:CreateToggle({ Name = "Auto Buy Trail", Default = false, Callback = function(v) S.trail = v end })
    A:CreateButton({ Name = "Sell All", Callback = function() doAction("sell") end })

    -- ===== Proteksi =====
    local P = Window:CreateTab({ Name = "Proteksi", Icon = "shield" })
    P:CreateToggle({
        Name = "Anti Ragdoll", Desc = "Gerakan aneh dinormalkan, bukan balik-balik ke tempat", Default = true,
        Callback = function(v) S.antiRagdoll = v end,
    })
    P:CreateToggle({ Name = "Anti Kick", Desc = "Blokir kick dari client", Default = true, Callback = function(v) S.antiKick = v end })
    P:CreateParagraph({ Name = "Info", Content = "Anti Ragdoll & Anti Kick aktif otomatis saat script jalan. Tidak ada jaminan 100% lolos anti-cheat game." })

    -- ===== Setting =====
    local G = Window:CreateTab({ Name = "Setting", Icon = "settings" })
    G:CreateSection("Posisi Zone (set manual kalau tidak terdeteksi)")
    local opts = {}
    for _, z in ipairs(ZONES) do opts[#opts + 1] = z end
    G:CreateDropdown({
        Name = "Pilih Zone", Options = opts, Default = "Cemetery",
        Callback = function(v) S.selZone = (type(v) == "table") and v[1] or v end,
    })
    G:CreateButton({ Name = "Set Posisi Zone = posisi saya", Callback = function()
        local r = root()
        if r then saved[S.selZone] = { r.Position.X, r.Position.Y, r.Position.Z } saveZones() genv.VeySellNotify("Zone " .. S.selZone .. " disimpan") end
    end })
    G:CreateButton({ Name = "TP ke Zone terpilih", Callback = function()
        local p = zonePos(S.selZone)
        if p then tp(p) else genv.VeySellNotify("Zone belum ketemu") end
    end })
    G:CreateButton({ Name = "Set Safe Zone = posisi saya", Callback = function()
        local r = root()
        if r then saved.Safe = { r.Position.X, r.Position.Y, r.Position.Z } saveZones() genv.VeySellNotify("Safe Zone disimpan") end
    end })
    G:CreateButton({ Name = "Dump Remote & Prompt (F9)", Callback = function()
        for _, o in ipairs(RS:GetDescendants()) do
            if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then print("[Remote]", o:GetFullName()) end
        end
        for _, z in ipairs(ZONES) do print("[Zone]", z, zonePos(z)) end
        print("[Safe]", safePos())
        genv.VeySellNotify("Dump dicetak ke console")
    end })
    G:CreateSection("Credits")
    G:CreateParagraph({ Name = "VeySell Hub", Content = "Dev: VeySell / GGSIHLUH\nIkon bulat = buka/tutup UI" })

    pcall(function() Window:LoadConfig() end)
    genv.VeySellNotify("Key valid. VeySell Hub aktif!")
end

-- ================= Key System (VEYSELLKEY-) =================
local function buildKey()
    keyFrame = Instance.new("Frame")
    keyFrame.AnchorPoint = Vector2.new(.5, .5) keyFrame.Position = UDim2.fromScale(.5, .5)
    keyFrame.Size = UDim2.fromOffset(340, 230) keyFrame.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
    keyFrame.BorderSizePixel = 0 keyFrame.Parent = gui
    Instance.new("UICorner", keyFrame).CornerRadius = UDim.new(0, 18)
    local ks = Instance.new("UIStroke", keyFrame) ks.Color = Color3.fromRGB(120, 200, 255) ks.Thickness = 1.5
    local sc = Instance.new("UIScale", keyFrame) sc.Scale = 0
    TS:Create(sc, TweenInfo.new(.55, Enum.EasingStyle.Back), { Scale = math.clamp((workspace.CurrentCamera.ViewportSize.Y - 20) / 230, .5, 1) }):Play()

    local function mk(cl, props)
        local o = Instance.new(cl)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = keyFrame
        return o
    end
    local ic = mk("ImageLabel", { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(48, 48), Image = ICON, BackgroundColor3 = Color3.fromRGB(30, 38, 54) })
    Instance.new("UICorner", ic).CornerRadius = UDim.new(0, 12)
    mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(76, 16), Size = UDim2.new(1, -90, 0, 26), Text = "VeySell Hub",
        TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left })
    mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(76, 42), Size = UDim2.new(1, -90, 0, 20), Text = "Key System • Steal a Nightmare Egg",
        TextColor3 = Color3.fromRGB(160, 175, 200), Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left })
    local box = mk("TextBox", { Position = UDim2.fromOffset(16, 80), Size = UDim2.new(1, -32, 0, 40), BackgroundColor3 = Color3.fromRGB(30, 38, 54), Text = "",
        PlaceholderText = "VEYSELLKEY-xxxxxx", PlaceholderColor3 = Color3.fromRGB(120, 135, 160), TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamMedium, TextSize = 14, ClearTextOnFocus = false })
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
    local status = mk("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 126), Size = UDim2.new(1, -32, 0, 18),
        Text = "Masukkan key lalu tekan Verify.", TextColor3 = Color3.fromRGB(160, 175, 200), Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left })
    local function btn(txt, x, w, col)
        local b = mk("TextButton", { Position = UDim2.fromOffset(x, 156), Size = UDim2.fromOffset(w, 46), BackgroundColor3 = col, Text = txt,
            TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = true })
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
        return b
    end
    local getB = btn("Get Key", 16, 120, Color3.fromRGB(40, 50, 72))
    local verB = btn("Verify Key", 146, 178, Color3.fromRGB(60, 140, 230))
    getB.MouseButton1Click:Connect(function()
        copy(GETKEY)
        pcall(function() game:GetService("GuiService"):OpenBrowserWindow(GETKEY) end)
        status.Text = "Link disalin: " .. GETKEY
    end)
    local function finish(k)
        pcall(function() if writefile then writefile(KEYFILE, k) end end)
        status.Text = "Key valid ✓" status.TextColor3 = Color3.fromRGB(90, 210, 130)
        task.wait(.5)
        TS:Create(sc, TweenInfo.new(.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Scale = 0 }):Play()
        task.wait(.35)
        keyFrame:Destroy() keyFrame = nil
        buildAirflow()
    end
    verB.MouseButton1Click:Connect(function()
        local k = box.Text:gsub("%s", "")
        if validKey(k) then finish(k)
        else status.Text = "Key tidak valid! Format: VEYSELLKEY-kode" status.TextColor3 = Color3.fromRGB(255, 100, 100) end
    end)
    pcall(function()
        if isfile and isfile(KEYFILE) then
            local k = readfile(KEYFILE):gsub("%s", "")
            if validKey(k) then box.Text = k task.defer(finish, k) end
        end
    end)
end
genv.VeySellNotify = function(m) print("[VeySell] " .. m) end
buildKey()

genv.VeySellEggStop = function()
    S.dead = true S.busy = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    pcall(function() if Window and Window.Destroy then Window:Destroy() end end)
end
