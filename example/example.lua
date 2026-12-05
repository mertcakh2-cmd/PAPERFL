-- PaperFl example: every element, with function callbacks.
-- Replace YOUR_USERNAME with your GitHub username.
local PaperFl = loadstring(game:HttpGet("https://raw.githubusercontent.com/mertcakh2-cmd/PAPERFl/main/PaperFl.lua"))()

-- optional custom theme (missing colors fall back to Dark)
PaperFl:AddTheme("Ocean", {
    Background = Color3.fromRGB(8, 20, 28), Surface = Color3.fromRGB(12, 28, 38), Element = Color3.fromRGB(18, 38, 50),
    Hover = Color3.fromRGB(26, 52, 68), Accent = Color3.fromRGB(34, 211, 238), Stroke = Color3.fromRGB(36, 68, 86),
})

local Win = PaperFl:CreateWindow({
    Title = "PaperFl", SubTitle = "demo", Theme = "Dark",
    Size = Vector2.new(600, 420), MinimizeKey = Enum.KeyCode.RightControl,
})

local Main     = Win:AddTab({ Title = "Main", Icon = "M" })
local Controls = Win:AddTab({ Title = "Controls", Icon = "C" })
local Settings = Win:AddTab({ Title = "Settings", Icon = "S" })

-- Main ---------------------------------------------------------------
Main:AddSection("Toggles & sliders")
Main:AddToggle("Feature", { Title = "Feature", Description = "Callback receives the new boolean", Default = false,
    Callback = function(on) print("Feature:", on) end })
Main:AddSlider("Speed", { Title = "Speed", Min = 0, Max = 100, Default = 25, Rounding = 0, Suffix = " %",
    Callback = function(v) print("Speed:", v) end })
Main:AddDropdown("Mode", { Title = "Mode", Values = { "Easy", "Normal", "Hard" }, Default = "Normal",
    Callback = function(v) print("Mode:", v) end })
Main:AddDropdown("Targets", { Title = "Targets (multi)", Values = { "A", "B", "C", "D" }, Multi = true, Default = { "A" },
    Callback = function(set) for k in pairs(set) do print("selected", k) end end })

-- Controls -----------------------------------------------------------
Controls:AddSection("Keybinds")
local kb = Controls:AddKeybind("ToggleKey", { Title = "Toggle feature", Description = "Right-click the box to cycle Toggle/Hold/Press",
    Default = "G", Mode = "Toggle",
    Callback = function(state) PaperFl.Options.Feature:SetValue(state) end,   -- fires on key press
    ChangedCallback = function(key) print("rebound to", key) end })
Controls:AddSection("Buttons & input")
Controls:AddButton({ Title = "Slow task", Description = "Shows a spinner while the callback yields", Callback = function()
    task.wait(2)
    PaperFl:Notify({ Title = "Done", Content = "Task finished", Type = "Success", Duration = 3 })
end })
Controls:AddButton({ Title = "Show every notification type", Callback = function()
    for _, t in ipairs({ "Info", "Success", "Warning", "Error" }) do
        PaperFl:Notify({ Title = t, Content = "This is a " .. t:lower() .. " notification", Type = t, Duration = 4 })
        task.wait(0.3)
    end
end })
Controls:AddInput("Name", { Title = "Name", Placeholder = "type here", Callback = function(v) print("Name:", v) end })
Controls:AddInput("Amount", { Title = "Amount", Numeric = true, Default = 10, Callback = function(v) print("Amount:", v, type(v)) end })
local status = Controls:AddParagraph({ Title = "Status", Content = "idle" })
Controls:AddButton({ Title = "Update status", Callback = function() status:SetDesc("updated at " .. os.date("%X")) end })

-- Settings (theme picker, minimize key, config manager) ----------------
Win:BuildSettings(Settings)
PaperFl:SetFolder("PaperFlDemo")
PaperFl:SetIgnoreIndexes({ "Amount" })   -- options you don't want saved in configs

PaperFl:Notify({ Title = "PaperFl loaded", Content = "Press RightControl to minimize.", Type = "Info" })
