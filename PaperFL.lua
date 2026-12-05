--[[
    PaperFl v1.0 - a Fluent-style UI library for Roblox (Luau), written from scratch.

    Features: tabs (categories), sections, toggles, sliders, dropdowns (single/multi),
    keybinds (Toggle/Hold/Press), text inputs, buttons with a real loading spinner,
    paragraphs, notifications, 7 built-in themes + custom themes, live theme switching,
    draggable/minimizable/responsive window, config save/load, function callbacks everywhere.

    Usage:   local PaperFl = loadstring(readfile("PaperFl.lua"))()   -- or host it and HttpGet
    See PaperFl_Example.lua for every element.
]]

local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local Players      = game:GetService("Players")
local HttpService  = game:GetService("HttpService")
local CoreGui      = game:GetService("CoreGui")

local ENV = (getgenv and getgenv()) or _G
if ENV.__PaperFl and ENV.__PaperFl.Destroy then pcall(ENV.__PaperFl.Destroy, ENV.__PaperFl) end

local PaperFl = {
    Version = "1.0.0", Options = {}, Windows = {}, Folder = "PaperFl",
    _binds = {}, _refresh = {}, _conns = {}, _guis = {}, _keybinds = {}, _ignore = {},
}
ENV.__PaperFl = PaperFl

---------------------------------------------------------------------- themes
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function theme(bg, surf, elem, hov, acc, txt, sub, strk)
    return { Background = bg, Surface = surf, Element = elem, Hover = hov, Accent = acc, Text = txt,
             SubText = sub, Stroke = strk, Success = rgb(74, 222, 128), Warning = rgb(251, 191, 36), Error = rgb(248, 113, 113) }
end
PaperFl.Themes = {
    Dark     = theme(rgb(16, 16, 20), rgb(23, 23, 29), rgb(31, 31, 39), rgb(41, 41, 51), rgb(99, 162, 255), rgb(236, 236, 242), rgb(148, 148, 163), rgb(56, 56, 70)),
    Light    = theme(rgb(244, 245, 249), rgb(234, 236, 242), rgb(255, 255, 255), rgb(240, 242, 248), rgb(59, 130, 246), rgb(28, 30, 38), rgb(100, 106, 125), rgb(208, 212, 224)),
    Midnight = theme(rgb(8, 10, 22), rgb(13, 16, 34), rgb(20, 24, 48), rgb(30, 36, 68), rgb(129, 140, 248), rgb(226, 230, 255), rgb(130, 138, 180), rgb(44, 52, 92)),
    Rose     = theme(rgb(22, 14, 18), rgb(30, 19, 25), rgb(40, 26, 34), rgb(54, 35, 45), rgb(244, 114, 182), rgb(250, 232, 240), rgb(176, 138, 156), rgb(72, 46, 60)),
    Emerald  = theme(rgb(11, 19, 17), rgb(16, 27, 24), rgb(22, 37, 33), rgb(31, 51, 46), rgb(52, 211, 153), rgb(224, 247, 240), rgb(128, 170, 156), rgb(38, 66, 58)),
    Amber    = theme(rgb(21, 17, 10), rgb(30, 24, 14), rgb(41, 33, 19), rgb(56, 45, 26), rgb(251, 191, 36), rgb(252, 244, 224), rgb(176, 160, 124), rgb(72, 58, 32)),
    Mono     = theme(rgb(12, 12, 12), rgb(20, 20, 20), rgb(28, 28, 28), rgb(40, 40, 40), rgb(235, 235, 235), rgb(240, 240, 240), rgb(140, 140, 140), rgb(52, 52, 52)),
}
PaperFl.ThemeName, PaperFl.Theme = "Dark", PaperFl.Themes.Dark

function PaperFl:AddTheme(name, t)
    local full = {}
    for k, v in pairs(self.Themes.Dark) do full[k] = t[k] or v end
    self.Themes[name] = full
end

function PaperFl:SetTheme(name, instant)
    local t = self.Themes[name]
    if not t then return false end
    self.ThemeName, self.Theme = name, t
    local alive = {}
    for _, b in ipairs(self._binds) do
        local inst, prop, key = b[1], b[2], b[3]
        if inst.Parent then
            table.insert(alive, b)
            if instant then inst[prop] = t[key]
            else TweenService:Create(inst, TweenInfo.new(0.25), { [prop] = t[key] }):Play() end
        end
    end
    self._binds = alive
    for _, f in ipairs(self._refresh) do pcall(f, instant) end
    return true
end

------------------------------------------------------------------- utilities
local function new(class, props, parent)
    local i = Instance.new(class)
    for k, v in pairs(props or {}) do i[k] = v end
    if parent then i.Parent = parent end
    return i
end
local function themed(inst, map)
    for prop, key in pairs(map) do
        inst[prop] = PaperFl.Theme[key]
        table.insert(PaperFl._binds, { inst, prop, key })
    end
    return inst
end
local function tween(inst, t, props, style)
    local tw = TweenService:Create(inst, TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    tw:Play(); return tw
end
local function conn(signal, fn)
    local c = signal:Connect(fn); table.insert(PaperFl._conns, c); return c
end
local function corner(inst, r) return new("UICorner", { CornerRadius = r == "full" and UDim.new(1, 0) or UDim.new(0, r) }, inst) end
local function stroke(inst) return themed(new("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst), { Color = "Stroke" }) end
local function pad(inst, l, r, t, b)
    return new("UIPadding", { PaddingLeft = UDim.new(0, l), PaddingRight = UDim.new(0, r), PaddingTop = UDim.new(0, t), PaddingBottom = UDim.new(0, b) }, inst)
end
local function safe(f, ...)
    local ok, err = pcall(f, ...)
    if not ok then warn("[PaperFl] callback error: " .. tostring(err)) end
end
local function refreshOn(f) table.insert(PaperFl._refresh, f); f(true) end
local function viewport()
    local c = workspace.CurrentCamera
    return c and c.ViewportSize or Vector2.new(800, 600)
end
local function mount(gui)
    if syn and syn.protect_gui then pcall(syn.protect_gui, gui) end
    local ok = pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
    if not ok or not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
    table.insert(PaperFl._guis, gui)
end

--------------------------------------------------------------------- options
local function newOption(id, kind, default, cfg)
    local o = { Id = id, Type = kind, Value = default, _cbs = {} }
    function o:OnChanged(f) table.insert(self._cbs, f); return self end
    function o:_changed()
        if cfg.Callback then task.spawn(safe, cfg.Callback, self.Value) end
        for _, f in ipairs(self._cbs) do task.spawn(safe, f, self.Value) end
    end
    if id then
        if PaperFl.Options[id] then warn("[PaperFl] duplicate option id '" .. id .. "' replaced") end
        PaperFl.Options[id] = o
    end
    return o
end

------------------------------------------------------------------ notifications
function PaperFl:_notifHost()
    if self._host and self._host.Parent then return self._host end
    local gui = new("ScreenGui", { Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    mount(gui)
    local w = math.min(290, viewport().X - 28)
    local host = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14),
        Size = UDim2.fromOffset(w, 0), AutomaticSize = Enum.AutomaticSize.Y }, gui)
    new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }, host)
    self._host = host
    return host
end

function PaperFl:Notify(cfg)
    cfg = cfg or {}
    local host = self:_notifHost()
    local dur = cfg.Duration or 4
    local key = ({ Info = "Accent", Success = "Success", Warning = "Warning", Error = "Error" })[cfg.Type or "Info"] or "Accent"
    local n = themed(new("CanvasGroup", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, GroupTransparency = 1 }, host), { BackgroundColor3 = "Surface" })
    corner(n, 8); stroke(n)
    themed(new("Frame", { Size = UDim2.new(0, 3, 1, 0), BorderSizePixel = 0 }, n), { BackgroundColor3 = key })
    local body = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, n)
    pad(body, 14, 10, 8, 12)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, body)
    themed(new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.GothamBold,
        TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = cfg.Title or "Notice", LayoutOrder = 0 }, body), { TextColor3 = "Text" })
    if cfg.Content and cfg.Content ~= "" then
        themed(new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Gotham,
            TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = cfg.Content, LayoutOrder = 1 }, body), { TextColor3 = "SubText" })
    end
    local prog = themed(new("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BorderSizePixel = 0 }, n), { BackgroundColor3 = key })
    tween(n, 0.2, { GroupTransparency = 0 })
    tween(prog, dur, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
    local closed = false
    local function close()
        if closed then return end; closed = true
        tween(n, 0.2, { GroupTransparency = 1 }).Completed:Wait()
        n:Destroy()
    end
    task.delay(dur, close)
    local click = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 5 }, n)
    click.MouseButton1Click:Connect(function() task.spawn(close) end)
end

---------------------------------------------------------------- keybind engine
local function keyName(i)
    if i.UserInputType == Enum.UserInputType.Keyboard then return i.KeyCode.Name end
    local n = i.UserInputType.Name
    if n == "MouseButton1" or n == "MouseButton2" or n == "MouseButton3" then return n end
end
function PaperFl:_ensureKeys()
    if self._keysOn then return end
    self._keysOn = true
    conn(UIS.InputBegan, function(i)
        local name = keyName(i)
        if not name then return end
        if self._listening then
            local o = self._listening; self._listening = nil
            o:SetValue(name == "Escape" and "None" or name)
            return
        end
        if UIS:GetFocusedTextBox() then return end
        for _, w in ipairs(self.Windows) do
            if w.MinimizeKey and name == w.MinimizeKey.Name then w:SetMinimized(not w.Minimized) end
        end
        for _, o in ipairs(self._keybinds) do
            if o.Value == name then o:_press() end
        end
    end)
    conn(UIS.InputEnded, function(i)
        local name = keyName(i)
        if not name then return end
        for _, o in ipairs(self._keybinds) do
            if o.Value == name and o.Mode == "Hold" then o:_release() end
        end
    end)
end

local TabMT, WinMT = {}, {}
TabMT.__index, WinMT.__index = TabMT, WinMT

-------------------------------------------------------------------- card helper
local function makeCard(tab, title, desc, rw)
    local card = themed(new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, LayoutOrder = tab._order }, tab.Page), { BackgroundColor3 = "Element" })
    tab._order += 1
    corner(card, 8); stroke(card); pad(card, 12, 12, 9, 9)
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, card)
    card.MouseEnter:Connect(function() tween(card, 0.12, { BackgroundColor3 = PaperFl.Theme.Hover }) end)
    card.MouseLeave:Connect(function() tween(card, 0.12, { BackgroundColor3 = PaperFl.Theme.Element }) end)
    local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 0 }, card)
    local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -(rw and rw + 10 or 0), 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, row)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
    local t = themed(new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.GothamMedium, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = title or "", LayoutOrder = 0 }, holder), { TextColor3 = "Text" })
    local d = themed(new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Enum.Font.Gotham,
        TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = desc or "",
        Visible = desc ~= nil and desc ~= "", LayoutOrder = 1 }, holder), { TextColor3 = "SubText" })
    return card, row, t, d
end
local RIGHT = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, 13) }

------------------------------------------------------------------------ elements
function TabMT:AddSection(title)
    local l = themed(new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(title or ""), LayoutOrder = self._order }, self.Page), { TextColor3 = "Accent" })
    self._order += 1
    return { SetTitle = function(_, s) l.Text = string.upper(s) end }
end

function TabMT:AddParagraph(cfg)
    local card, _, t, d = makeCard(self, cfg.Title, cfg.Content or cfg.Description)
    return {
        SetTitle = function(_, s) t.Text = s end,
        SetDesc = function(_, s) d.Text = s; d.Visible = s ~= "" end,
        Destroy = function() card:Destroy() end,
    }
end
TabMT.AddLabel = function(self, text) return self:AddParagraph({ Title = text }) end

function TabMT:AddToggle(id, cfg)
    local o = newOption(id, "Toggle", cfg.Default == true, cfg)
    local card, row = makeCard(self, cfg.Title, cfg.Description, 44)
    local track = new("Frame", { Size = UDim2.fromOffset(40, 20), AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, BorderSizePixel = 0 }, row)
    corner(track, "full")
    local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, track)
    corner(knob, "full")
    local function render(instant)
        local goal = { BackgroundColor3 = o.Value and PaperFl.Theme.Accent or PaperFl.Theme.Stroke }
        local kgoal = { Position = UDim2.new(0, o.Value and 23 or 3, 0.5, 0) }
        if instant then track.BackgroundColor3 = goal.BackgroundColor3; knob.Position = kgoal.Position
        else tween(track, 0.18, goal); tween(knob, 0.18, kgoal) end
    end
    refreshOn(render)
    function o:SetValue(v, silent)
        v = v == true
        if v == self.Value then return end
        self.Value = v; render(); if not silent then self:_changed() end
    end
    o.Serialize = function(s) return s.Value end
    o.Deserialize = function(s, v) s:SetValue(v) end
    local hit = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 3 }, card)
    hit.MouseButton1Click:Connect(function() o:SetValue(not o.Value) end)
    return o
end

function TabMT:AddSlider(id, cfg)
    local min, max, rounding, suffix = cfg.Min or 0, cfg.Max or 100, cfg.Rounding or 0, cfg.Suffix or ""
    local o = newOption(id, "Slider", math.clamp(cfg.Default or min, min, max), cfg)
    local card, row = makeCard(self, cfg.Title, cfg.Description, 70)
    local val = themed(new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(70, 20),
        Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right }, row), { TextColor3 = "SubText" })
    local hit = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1, Active = true }, card)
    local track = themed(new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 6), BorderSizePixel = 0 }, hit), { BackgroundColor3 = "Stroke" })
    corner(track, 3)
    local fill = themed(new("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track), { BackgroundColor3 = "Accent" })
    corner(fill, 3)
    local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }, fill)
    corner(knob, "full")
    local function render()
        local a = max > min and (o.Value - min) / (max - min) or 0
        tween(fill, 0.08, { Size = UDim2.fromScale(a, 1) })
        val.Text = tostring(o.Value) .. suffix
    end
    render()
    function o:SetValue(v, silent)
        local m = 10 ^ rounding
        v = math.clamp(math.floor((tonumber(v) or min) * m + 0.5) / m, min, max)
        if v == self.Value then return end
        self.Value = v; render(); if not silent then self:_changed() end
    end
    o.Serialize = function(s) return s.Value end
    o.Deserialize = function(s, v) s:SetValue(v) end
    local dragging = false
    local function fromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        o:SetValue(min + a * (max - min))
    end
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; self.Page.ScrollingEnabled = false; fromX(i.Position.X)
        end
    end)
    conn(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then fromX(i.Position.X) end
    end)
    conn(UIS.InputEnded, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            dragging = false; self.Page.ScrollingEnabled = true
        end
    end)
    return o
end

function TabMT:AddButton(cfg)
    local card, row = makeCard(self, cfg.Title, cfg.Description, 28)
    local b = { Busy = false }
    local arrow = themed(new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(20, 20),
        Font = Enum.Font.GothamBold, TextSize = 14, Text = ">" }, row), { TextColor3 = "Accent" })
    local spin = new("Frame", { BackgroundTransparency = 1, AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(16, 16), Visible = false }, row)
    corner(spin, "full")
    local ring = themed(new("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, spin), { Color = "Accent" })
    local grad = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.9), NumberSequenceKeypoint.new(1, 1) }) }, ring)
    local spinTween
    function b:SetLoading(on)
        self.Busy = on
        arrow.Visible, spin.Visible = not on, on
        if on then
            grad.Rotation = 0
            spinTween = TweenService:Create(grad, TweenInfo.new(0.8, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
            spinTween:Play()
        elseif spinTween then spinTween:Cancel(); spinTween = nil end
    end
    function b:Fire()
        if self.Busy or not cfg.Callback then return end
        self:SetLoading(true)
        task.spawn(function() safe(cfg.Callback); self:SetLoading(false) end)
    end
    local hit = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 3 }, card)
    hit.MouseButton1Click:Connect(function() b:Fire() end)
    return b
end

function TabMT:AddDropdown(id, cfg)
    local multi, values = cfg.Multi == true, cfg.Values or {}
    local init
    if multi then
        init = {}
        if type(cfg.Default) == "table" then
            for k, v in pairs(cfg.Default) do if type(k) == "number" then init[v] = true elseif v then init[k] = true end end
        end
    elseif type(cfg.Default) == "number" then init = values[cfg.Default]
    elseif type(cfg.Default) == "string" then init = cfg.Default end
    local o = newOption(id, "Dropdown", init, cfg)
    local card, row = makeCard(self, cfg.Title, cfg.Description, 150)
    local head = themed(new("TextButton", { AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(150, 26), BorderSizePixel = 0,
        Font = Enum.Font.Gotham, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false }, row), { BackgroundColor3 = "Surface", TextColor3 = "Text" })
    corner(head, 6); stroke(head); pad(head, 8, 22, 0, 0)
    local arrow = themed(new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 16, 0.5, 0), Size = UDim2.fromOffset(14, 14),
        Font = Enum.Font.GothamBold, TextSize = 12, Text = "v" }, head), { TextColor3 = "SubText" })
    local list = themed(new("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 0), BorderSizePixel = 0, Visible = false, LayoutOrder = 1, ScrollBarThickness = 3,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, card), { BackgroundColor3 = "Surface", ScrollBarImageColor3 = "Accent" })
    corner(list, 6); pad(list, 4, 4, 4, 4)
    new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    local items = {}
    local function label()
        if multi then
            local names = {}
            for k in pairs(o.Value) do table.insert(names, k) end
            table.sort(names)
            return #names > 0 and table.concat(names, ", ") or "None"
        end
        return o.Value or "Select..."
    end
    local function isSel(v) if multi then return o.Value[v] == true end return o.Value == v end
    local function render()
        head.Text = label()
        for v, btn in pairs(items) do btn.TextColor3 = isSel(v) and PaperFl.Theme.Accent or PaperFl.Theme.Text end
    end
    refreshOn(render)
    local function build()
        for _, b in pairs(items) do b:Destroy() end
        items = {}
        for idx, v in ipairs(values) do
            local btn = themed(new("TextButton", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13, Text = v,
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = idx, AutoButtonColor = false }, list), { })
            pad(btn, 8, 8, 0, 0); corner(btn, 5)
            btn.MouseEnter:Connect(function() btn.BackgroundTransparency = 0; btn.BackgroundColor3 = PaperFl.Theme.Hover end)
            btn.MouseLeave:Connect(function() btn.BackgroundTransparency = 1 end)
            btn.MouseButton1Click:Connect(function()
                if multi then o:SetValue(v, nil, true) else o:SetValue(v); list.Visible = false; arrow.Text = "v" end
            end)
            items[v] = btn
        end
        list.Size = UDim2.new(1, 0, 0, math.min(#values * 30 + 8, 160))
        render()
    end
    build()
    function o:SetValue(v, silent, toggle)
        if multi then
            if toggle then self.Value[v] = (not self.Value[v]) or nil
            else
                local t = {}
                if type(v) == "table" then for k, x in pairs(v) do if type(k) == "number" then t[x] = true elseif x then t[k] = true end end end
                self.Value = t
            end
        else
            if v == self.Value then return end
            self.Value = v
        end
        render(); if not silent then self:_changed() end
    end
    function o:SetValues(newValues) values = newValues or {}; build() end
    o.Serialize = function(s) return s.Value end
    o.Deserialize = function(s, v) s:SetValue(v) end
    head.MouseButton1Click:Connect(function() list.Visible = not list.Visible; arrow.Text = list.Visible and "^" or "v" end)
    return o
end

function TabMT:AddKeybind(id, cfg)
    local o = newOption(id, "Keybind", cfg.Default or "None", cfg)
    o.Mode, o.State = cfg.Mode or "Toggle", false
    table.insert(PaperFl._keybinds, o)
    PaperFl:_ensureKeys()
    local card, row = makeCard(self, cfg.Title, cfg.Description, 110)
    local btn = themed(new("TextButton", { AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(110, 26), BorderSizePixel = 0,
        Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false }, row), { BackgroundColor3 = "Surface", TextColor3 = "Text" })
    corner(btn, 6); stroke(btn)
    local function render()
        btn.Text = (PaperFl._listening == o) and "press a key..." or (o.Value .. "  -  " .. o.Mode)
    end
    render()
    local function fire(state) if cfg.Callback then task.spawn(safe, cfg.Callback, state) end; for _, f in ipairs(o._stateCbs or {}) do task.spawn(safe, f, state) end end
    function o:OnState(f) self._stateCbs = self._stateCbs or {}; table.insert(self._stateCbs, f); return self end
    function o:_press()
        if self.Mode == "Toggle" then self.State = not self.State; fire(self.State)
        elseif self.Mode == "Hold" then self.State = true; fire(true)
        else fire(true) end
    end
    function o:_release() if self.State then self.State = false; fire(false) end end
    function o:GetState() return self.State end
    function o:SetValue(key)
        self.Value = key; render()
        if cfg.ChangedCallback then task.spawn(safe, cfg.ChangedCallback, key) end
        for _, f in ipairs(self._cbs) do task.spawn(safe, f, key) end
    end
    o.Serialize = function(s) return { Key = s.Value, Mode = s.Mode } end
    o.Deserialize = function(s, v) if type(v) == "table" then s.Mode = v.Mode or s.Mode; s:SetValue(v.Key or "None") end end
    btn.MouseButton1Click:Connect(function() PaperFl._listening = o; render() end)
    btn.MouseButton2Click:Connect(function()
        local order = { Toggle = "Hold", Hold = "Press", Press = "Toggle" }
        o.Mode = order[o.Mode] or "Toggle"; o.State = false; render()
    end)
    return o
end

function TabMT:AddInput(id, cfg)
    local o = newOption(id, "Input", cfg.Default or "", cfg)
    local card, row = makeCard(self, cfg.Title, cfg.Description, 150)
    local box = themed(new("TextBox", { AnchorPoint = RIGHT.AnchorPoint, Position = RIGHT.Position, Size = UDim2.fromOffset(150, 26), BorderSizePixel = 0,
        Font = Enum.Font.Gotham, TextSize = 13, Text = tostring(o.Value), PlaceholderText = cfg.Placeholder or "", ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row), { BackgroundColor3 = "Surface", TextColor3 = "Text", PlaceholderColor3 = "SubText" })
    corner(box, 6); stroke(box); pad(box, 8, 8, 0, 0)
    function o:SetValue(v, silent)
        if cfg.Numeric then v = tonumber(v) or 0 else v = tostring(v) end
        box.Text = tostring(v)
        if v == self.Value then return end
        self.Value = v; if not silent then self:_changed() end
    end
    if cfg.Numeric then o.Value = tonumber(o.Value) or 0; box.Text = tostring(o.Value) end
    o.Serialize = function(s) return s.Value end
    o.Deserialize = function(s, v) s:SetValue(v) end
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if cfg.Numeric then
            local f = box.Text:gsub("[^%d%.%-]", "")
            if f ~= box.Text then box.Text = f; return end
        end
        if cfg.Live then o:SetValue(box.Text) end
    end)
    box.FocusLost:Connect(function() o:SetValue(box.Text) end)
    return o
end

------------------------------------------------------------------------- window
function PaperFl:CreateWindow(cfg)
    cfg = cfg or {}
    if cfg.Theme and self.Themes[cfg.Theme] then self:SetTheme(cfg.Theme, true) end
    local win = setmetatable({ Tabs = {}, Minimized = false, MinimizeKey = cfg.MinimizeKey or Enum.KeyCode.RightControl }, WinMT)
    table.insert(self.Windows, win)
    self:_ensureKeys()

    local gui = new("ScreenGui", { Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    mount(gui)
    win.Gui = gui
    local main = themed(new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, ClipsDescendants = true }, gui), { BackgroundColor3 = "Background" })
    corner(main, 12); stroke(main)
    local scale = new("UIScale", { Scale = 1 }, main)

    local top = themed(new("Frame", { Size = UDim2.new(1, 0, 0, 42), BorderSizePixel = 0 }, main), { BackgroundColor3 = "Surface" })
    local titleRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -90, 1, 0) }, top)
    pad(titleRow, 14, 0, 0, 0)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, titleRow)
    themed(new("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Font = Enum.Font.GothamBold, TextSize = 15,
        Text = cfg.Title or "PaperFl", LayoutOrder = 0 }, titleRow), { TextColor3 = "Text" })
    themed(new("TextLabel", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), Font = Enum.Font.Gotham, TextSize = 12,
        Text = cfg.SubTitle or "", LayoutOrder = 1 }, titleRow), { TextColor3 = "SubText" })

    local function topBtn(text, x)
        local b = themed(new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(28, 28), BorderSizePixel = 0,
            Font = Enum.Font.GothamBold, TextSize = 14, Text = text, AutoButtonColor = false, BackgroundTransparency = 1 }, top), { TextColor3 = "SubText", BackgroundColor3 = "Hover" })
        corner(b, 6)
        b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundTransparency = 0 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundTransparency = 1 }) end)
        return b
    end
    local closeBtn, minBtn = topBtn("X", -8), topBtn("-", -40)

    local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42) }, main)
    local sidebar = themed(new("ScrollingFrame", { Size = UDim2.new(0, 150, 1, 0), BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, body), { BackgroundColor3 = "Surface" })
    pad(sidebar, 8, 8, 8, 8)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
    local content = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(150, 0), Size = UDim2.new(1, -150, 1, 0) }, body)
    win.Main, win.Sidebar, win.Content = main, sidebar, content

    local bubble = themed(new("TextButton", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(42, 42), Text = "P", Font = Enum.Font.GothamBold, TextSize = 18,
        AutoButtonColor = false, Visible = false, BorderSizePixel = 0 }, gui), { BackgroundColor3 = "Accent", TextColor3 = "Background" })
    corner(bubble, "full")

    local baseSize = cfg.Size
    if typeof(baseSize) == "UDim2" then baseSize = Vector2.new(baseSize.X.Offset, baseSize.Y.Offset) end
    baseSize = baseSize or Vector2.new(600, 420)
    function win:_layout()
        local vp = viewport()
        local w, h = math.clamp(baseSize.X, 300, math.max(vp.X - 24, 300)), math.clamp(baseSize.Y, 260, math.max(vp.Y - 24, 260))
        main.Size = UDim2.fromOffset(w, h)
        self.Compact = w < 520
        local sw = self.Compact and 54 or 150
        sidebar.Size = UDim2.new(0, sw, 1, 0)
        content.Position, content.Size = UDim2.fromOffset(sw, 0), UDim2.new(1, -sw, 1, 0)
        for _, t in ipairs(self.Tabs) do t:_label() end
    end
    win:_layout()
    if workspace.CurrentCamera then conn(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function() win:_layout() end) end

    -- dragging
    local dragging, dragStart, startPos
    top.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, main.Position
        end
    end)
    conn(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    conn(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)

    function win:SetMinimized(v)
        if v == self.Minimized then return end
        self.Minimized = v
        if v then
            tween(scale, 0.2, { Scale = 0.92 }); tween(main, 0.2, { GroupTransparency = 1 })
            task.delay(0.2, function() if self.Minimized then main.Visible = false end end)
            bubble.Visible = true
        else
            bubble.Visible = false; main.Visible = true; scale.Scale = 0.92
            tween(scale, 0.2, { Scale = 1 }); tween(main, 0.2, { GroupTransparency = 0 })
        end
    end
    minBtn.MouseButton1Click:Connect(function() win:SetMinimized(true) end)
    bubble.MouseButton1Click:Connect(function() win:SetMinimized(false) end)
    closeBtn.MouseButton1Click:Connect(function() PaperFl:Destroy() end)

    -- intro animation
    main.GroupTransparency, scale.Scale = 1, 0.92
    tween(main, 0.3, { GroupTransparency = 0 }); tween(scale, 0.3, { Scale = 1 })
    return win
end

function WinMT:AddTab(cfg)
    cfg = cfg or {}
    local tab = setmetatable({ Window = self, Title = cfg.Title or "Tab", Icon = cfg.Icon, _order = 0 }, TabMT)
    local btn = themed(new("TextButton", { Size = UDim2.new(1, 0, 0, 34), BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = false,
        BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = #self.Tabs }, self.Sidebar), { BackgroundColor3 = "Element" })
    corner(btn, 7)
    local bar = themed(new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 16), BorderSizePixel = 0, Visible = false }, btn), { BackgroundColor3 = "Accent" })
    corner(bar, 2)
    local page = themed(new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, ScrollBarThickness = 3,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y }, self.Content), { ScrollBarImageColor3 = "Accent" })
    pad(page, 12, 12, 12, 12)
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    tab.Button, tab.Page = btn, page

    function tab:_label()
        local compact = self.Window.Compact
        local icon = self.Icon and tostring(self.Icon) or nil
        btn.Text = compact and (icon or self.Title:sub(1, 2)) or ((icon and (icon .. "  ") or "") .. self.Title)
        btn.TextXAlignment = compact and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
        btn.TextTruncate = Enum.TextTruncate.AtEnd
        self._pad = self._pad or pad(btn, 0, 0, 0, 0)
        self._pad.PaddingLeft = UDim.new(0, compact and 0 or 14)
        self._pad.PaddingRight = UDim.new(0, 4)
    end
    function tab:_refresh(instant)
        local sel = self.Window.Tab == self
        local goal = { BackgroundTransparency = sel and 0 or 1, TextColor3 = sel and PaperFl.Theme.Text or PaperFl.Theme.SubText }
        if instant then for k, v in pairs(goal) do btn[k] = v end else tween(btn, 0.15, goal) end
        bar.Visible = sel
    end
    tab:_label()
    refreshOn(function(i) tab:_refresh(i) end)
    btn.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then self:SelectTab(tab) end
    return tab
end

function WinMT:SelectTab(t)
    if type(t) == "number" then t = self.Tabs[t] end
    if not t or t == self.Tab then return end
    local prev = self.Tab
    self.Tab = t
    for _, tab in ipairs(self.Tabs) do tab.Page.Visible = (tab == t); tab:_refresh() end
    t.Page.Position = UDim2.fromOffset(0, 10)
    tween(t.Page, 0.2, { Position = UDim2.fromOffset(0, 0) })
    if prev then prev:_refresh() end
end

function WinMT:Notify(cfg) PaperFl:Notify(cfg) end
function WinMT:Destroy() PaperFl:Destroy() end

------------------------------------------------------------------------- config
local function fsOk() return writefile and readfile and isfile and true or false end
function PaperFl:SetFolder(name) self.Folder = name end
function PaperFl:SetIgnoreIndexes(list) for _, id in ipairs(list) do self._ignore[id] = true end end
function PaperFl:_ignored(id) return self._ignore[id] or id:sub(1, 8) == "PaperFl_" end
local function cfgName(n) return (tostring(n or ""):gsub("[^%w_%-]", "")) end

function PaperFl:SaveConfig(name)
    if not fsOk() then return false, "executor has no file API" end
    name = cfgName(name)
    if name == "" then return false, "enter a config name" end
    local data = { Theme = self.ThemeName, Options = {} }
    for id, o in pairs(self.Options) do
        if o.Serialize and not self:_ignored(id) then data.Options[id] = o:Serialize() end
    end
    local ok, err = pcall(function()
        if makefolder and isfolder and not isfolder(self.Folder) then makefolder(self.Folder) end
        writefile(self.Folder .. "/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
    return ok, err
end

function PaperFl:LoadConfig(name)
    if not fsOk() then return false, "executor has no file API" end
    local path = self.Folder .. "/" .. cfgName(name) .. ".json"
    if not isfile(path) then return false, "config not found" end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false, "config is corrupt" end
    if data.Theme then self:SetTheme(data.Theme) end
    for id, v in pairs(data.Options or {}) do
        local o = self.Options[id]
        if o and o.Deserialize and not self:_ignored(id) then pcall(o.Deserialize, o, v) end
    end
    return true
end

function PaperFl:DeleteConfig(name)
    if not (delfile and isfile) then return false, "executor has no delfile" end
    local path = self.Folder .. "/" .. cfgName(name) .. ".json"
    if not isfile(path) then return false, "config not found" end
    return pcall(delfile, path)
end

function PaperFl:ListConfigs()
    local out = {}
    if listfiles and isfolder and isfolder(self.Folder) then
        for _, f in ipairs(listfiles(self.Folder)) do
            local n = f:match("([^/\\]+)%.json$")
            if n then table.insert(out, n) end
        end
    end
    table.sort(out)
    return out
end

-- Adds Theme picker, minimize keybind and config manager to a tab
function WinMT:BuildSettings(tab)
    tab:AddSection("Appearance")
    local names = {}
    for n in pairs(PaperFl.Themes) do table.insert(names, n) end
    table.sort(names)
    tab:AddDropdown("PaperFl_Theme", { Title = "Theme", Description = "Switches instantly", Values = names, Default = PaperFl.ThemeName,
        Callback = function(v) PaperFl:SetTheme(v) end })
    tab:AddKeybind("PaperFl_MinimizeKey", { Title = "Minimize key", Description = "Right-click the key box to change mode", Default = self.MinimizeKey.Name, Mode = "Press",
        ChangedCallback = function(k)
            local ok, kc = pcall(function() return Enum.KeyCode[k] end)
            self.MinimizeKey = ok and kc or nil
        end })
    tab:AddSection("Configuration")
    if not fsOk() then
        tab:AddParagraph({ Title = "Configs unavailable", Content = "This executor has no file API (writefile/readfile)." })
        return
    end
    local nameInput = tab:AddInput("PaperFl_ConfigName", { Title = "Config name", Placeholder = "default" })
    local list = tab:AddDropdown("PaperFl_ConfigList", { Title = "Saved configs", Values = PaperFl:ListConfigs() })
    local function refresh() list:SetValues(PaperFl:ListConfigs()) end
    local function pick() local n = cfgName(nameInput.Value); if n == "" then n = list.Value or "" end; return n end
    tab:AddButton({ Title = "Save config", Callback = function()
        local ok, err = PaperFl:SaveConfig(pick())
        PaperFl:Notify({ Title = ok and "Config saved" or "Save failed", Content = ok and pick() or tostring(err), Type = ok and "Success" or "Error" }); refresh()
    end })
    tab:AddButton({ Title = "Load config", Callback = function()
        local ok, err = PaperFl:LoadConfig(pick())
        PaperFl:Notify({ Title = ok and "Config loaded" or "Load failed", Content = ok and pick() or tostring(err), Type = ok and "Success" or "Error" })
    end })
    tab:AddButton({ Title = "Delete config", Callback = function()
        local ok, err = PaperFl:DeleteConfig(pick())
        PaperFl:Notify({ Title = ok and "Config deleted" or "Delete failed", Content = ok and pick() or tostring(err), Type = ok and "Success" or "Error" }); refresh()
    end })
end

------------------------------------------------------------------------ cleanup
function PaperFl:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    for _, c in ipairs(self._conns) do pcall(c.Disconnect, c) end
    for _, g in ipairs(self._guis) do pcall(g.Destroy, g) end
    table.clear(self._conns); table.clear(self._guis); table.clear(self._binds); table.clear(self._refresh)
    table.clear(self._keybinds); table.clear(self.Windows); table.clear(self.Options)
    if ENV.__PaperFl == self then ENV.__PaperFl = nil end
end

return PaperFl
