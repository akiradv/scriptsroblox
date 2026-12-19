local ref = cloneref or clonereference or function(i) return i end
local Geno = loadstring(game:HttpGet("https://raw.githubusercontent.com/Golden-Cheater/FraX-Family/refs/heads/main/Collection/Geno/src.luau"))()

Geno.Origin = -360
Geno.Blur = false

local plrs = ref(game:GetService("Players"))
local reps = ref(game:GetService("ReplicatedStorage"))
local runs = ref(game:GetService("RunService"))
local stats = ref(game:GetService("Stats"))

local lplr = plrs.LocalPlayer
local module = reps:WaitForChild("Modules"):WaitForChild("Characters")
local morph = reps:WaitForChild("RemoteEvents"):WaitForChild("GUI"):WaitForChild("Characters"):WaitForChild("Morph")
local teleport = reps:WaitForChild("Teleport")

local morphs = {}
local names = {}
local kevin = {}
local tps = {}
local locations = {}

local rename = {
  ["Blue Prismatic Wenda"] = "Prismatic Wenda",
  ["Green Prismatic Wenda"] = "Prismatic Wenda",
  ["Purple Prismatic Wenda"] = "Prismatic Wenda",
  ["Red Prismatic Wenda"] = "Prismatic Wenda",
  ["Yellow Prismatic Wenda"] = "Prismatic Wenda",
}

local overrides = {
  ["Prismatic Wenda"] = "Wenda",
  ["Gubby John Doe"] = "Gubby",
  ["New Joke Bambi"] = "Bambi",
  ["New Joke Water Bambi"] = "Bambi",
  ["New Olho"] = "Olho",
  ["No Model"] = "No Model",
  ["Uranium Man"] = "Uranium Man",
  ["Valentines Cheatsus"] = "Cheatsus",
  ["gooby John Doe"] = "John Doe",
}

local function preload(source,list,map,filter,rename)
  local n = 0
  local seen = {}
  if typeof(source) == "Instance" then
    local children = source:GetChildren()
    for i = 1, #children do
      local child = children[i]
      if not filter or filter(child) then
        local name = (rename and rename[child.Name]) or child.Name
        if not seen[name] then
          seen[name] = true
          n += 1
          list[n] = name
          if map then
            map[name] = child.CFrame
          end
        end
      end
    end
  else
    for name,group in source do
      local cat = tostring(name)
      for _,info in group do
        if not info.Repeat then
          local raw = tostring(info.Name)
          local char = (rename and rename[raw]) or raw
          if not seen[char] then
            seen[char] = true
            n += 1
            list[n] = char
            if map then
              map[char] = cat
            end
          end
        end
      end
    end
  end
  table.sort(list)
end

local res,obj = pcall(require,module)
if res and type(obj) == "table" and obj.GetMod then
  obj:GetMod(nil,"All")
  preload(obj.Modules,names,morphs)
else
  local main = lplr:WaitForChild("PlayerGui"):WaitForChild("MainGui")
  local seen = {}
  local n = 0
  for _,inst in main:GetDescendants() do
    if inst:IsA("TextButton") or inst:IsA("ImageButton") then
      local cat = inst.Parent and inst.Parent.Name
      local name = inst.Name
      if cat and name ~= "" and not seen[name] and module:FindFirstChild(cat,true) then
        seen[name] = true
        n += 1
        names[n] = name
        morphs[name] = cat
      end
    end
  end
  table.sort(names)
end

preload(reps:WaitForChild("CharactersKevin"),kevin,nil,function(child)
  return string.lower(child.Name) ~= "okay we are just making morphs"
end,rename)
preload(lplr:WaitForChild("PlayerGui"):WaitForChild("MainGui"):WaitForChild("Frames"):WaitForChild("Locations"):WaitForChild("Frame"):WaitForChild("TeleportHandler"):WaitForChild("ASSETS"):WaitForChild("Teleports"),locations,tps,function(part)
  return part:IsA("BasePart")
end)

local main = Geno:Window("Main")

main:Dropdown("Morph",{Searchable = true,Column = names},function(selected)
  local category = morphs[selected]
  if category then
    morph:FireServer(selected,category)
  end
end)

main:Dropdown("Morph+",{Searchable = true,Column = kevin},function(selected)
  local target = overrides[selected] or selected
  morph:FireServer(target,"CharactersKevin")
end)

main:Dropdown("Teleport",{Searchable = true,Column = locations},function(selected)
  local cf = tps[selected]
  if cf then
    teleport:FireServer(cf)
  end
end)

local misc = main:Folder("Misc")
local Fps = misc:Label("FPS: 0")
local Ms = misc:Label("PING: 0MS")

local res,ping = pcall(function()
  return stats.Network.ServerStatsItem["Data Ping"]
end)

local frames = 0
local conn;conn = runs.RenderStepped:Connect(function()
  frames += 1
end)

local alive = true
main.Frame.Destroying:Once(function()
  alive = false
  conn:Disconnect()
end)

task.spawn(function()
  while alive do
    task.wait(1)
    if not alive then break end
    Fps:Set(`FPS: {frames}`)
    frames = 0
    if res and ping then
      local ready,val = pcall(ping.GetValue,ping)
      if ready then
        Ms:Set(`PING: {math.round(val)}MS`)
      end
    end
  end
end)

misc:Dropdown("Theme",{Column = {"Moss","Magma","Volcano"}},function(opt)
  local selected = type(opt) == "table" and opt[1] or opt
  if selected then Geno.Theme:Set(selected) end
end)

misc:Checkbox("UI Blur",function(state)
  Geno.Blur = state
end,{
  Default = false
})

Geno.Keybind = Enum.KeyCode.RightShift

local map = {["0"] = "Zero",["1"] = "One",["2"] = "Two",["3"] = "Three",["4"] = "Four",["5"] = "Five",["6"] = "Six",["7"] = "Seven",["8"] = "Eight",["9"] = "Nine",["["] = "LeftBracket",["]"] = "RightBracket",["-"] = "Minus",["="] = "Equals",[";"] = "Semicolon",["'"] = "Quote",[","] = "Comma",["."] = "Period",["/"] = "Slash",["\\"] = "BackSlash",["`"] = "Backquote",LBRACKET = "LeftBracket",RBRACKET = "RightBracket",BSLASH = "BackSlash",BQUOTE = "Backquote",LCONTROL = "LeftControl",RCONTROL = "RightControl",LSHIFT = "LeftShift",RSHIFT = "RightShift",LALT = "LeftAlt",RALT = "RightAlt",ESC = "Escape",DEL = "Delete",INS = "Insert",M1 = "MouseButton1",M2 = "MouseButton2",M3 = "MouseButton3"}
local short = {MouseButton1 = "M1",MouseButton2 = "M2",MouseButton3 = "M3",LeftShift = "LShift",RightShift = "RShift",LeftControl = "LControl",RightControl = "RControl",LeftAlt = "LAlt",RightAlt = "RAlt",LeftBracket = "LBracket",RightBracket = "RBracket",BackSlash = "BSlash",Backquote = "BQuote"}
local mouse = {MouseButton1 = 1,MouseButton2 = 1,MouseButton3 = 1}
local block = {W = 1,A = 1,S = 1,D = 1,Unknown = 1}
local clear = {NONE = 1,CLEAR = 1,UNBIND = 1,[""] = 1}
local input
local function set(v)
  input:Text(v)
  input:Placeholder(v)
end
input = misc:Input("Keybind",function(k)
  local code = tostring(k):gsub("%s+",""):upper()
  code = map[code] or code
  if clear[code] then
    Geno.Keybind = nil
    return set("NONE")
  end
  if block[code] or code:find("^World%d") or code:find("^Button") or code:find("^DPad") then
    input:Text("")
    return input:Placeholder("Invalid")
  end
  local enum = Enum.KeyCode[code] or (mouse[code] and Enum.UserInputType[code])
  if enum then
    Geno.Keybind = enum
    set(short[enum.Name] or enum.Name)
  else
    input:Text("")
    input:Placeholder("Invalid")
  end
end)

set(short[Geno.Keybind.Name] or Geno.Keybind.Name)

misc:Button("Output Kevin List",function()
  local list = {}
  local children = reps:WaitForChild("CharactersKevin"):GetChildren()
  for i=1,#children do
    local name = children[i].Name
    table.insert(list,name)
  end
  table.sort(list)
  print(table.concat(list,"\n"))
end)