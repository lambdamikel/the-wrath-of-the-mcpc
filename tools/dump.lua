-- Dump screen RAM (&C000-&FFFF) the first time BASIC executes given lines.
-- Env: D_PROG, D_BAS (the .BAS, for line addresses), D_LINES ("2400,290"), D_OUT (prefix)
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
PROG, BAS, OUTP = env("D_PROG"), env("D_BAS"), env("D_OUT")
WANT = {}; NWANT = 0
for n in env("D_LINES"):gmatch("%d+") do WANT[tonumber(n)] = true; NWANT = NWANT + 1 end
NK  = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]; MEM = CPU.spaces["program"]
RAM = emu.item(manager.machine.devices[":ram"].items["0/m_pointer"])
local f = io.open(BAS, "rb"); local s = f:read("a"); f:close(); local p = s:sub(129)
RANGES = {}
local i = 1
while true do
  local l = p:byte(i) | (p:byte(i + 1) << 8); if l == 0 then break end
  local n = p:byte(i + 2) | (p:byte(i + 3) << 8)
  if WANT[n] then RANGES[#RANGES + 1] = { 0x170 + i - 1 + 4, 0x170 + i - 1 + l - 1, n } end
  i = i + l
end
DONE = {}; NDONE = 0; PENDING = nil
TAP = MEM:install_read_tap(0x170, 0x170 + i, "dump", function(offset, data, mask)
  if F > 300 and CPU.state["PC"].value >= 0xC000 then   -- F > 300: not BASIC's own start-up RAM walk
    for _, r in ipairs(RANGES) do
      if offset >= r[1] and offset <= r[2] and not DONE[r[3]] then
        DONE[r[3]] = true; NDONE = NDONE + 1
        local t = {}
        for a = 0xC000, 0xFFFF do t[#t + 1] = string.char(RAM:read(a)) end
        local o = io.open(OUTP .. "-" .. r[3] .. ".bin", "wb"); o:write(table.concat(t)); o:close()
      end
    end
  end
  return data end)
KEYFIELD = {}
for row = 0, 9 do
  local port = manager.machine.ioport.ports[string.format(":kbrow.%d", row)]
  if port then for name, fl in pairs(port.fields) do
    if name ~= "Keyboard" then for bit = 0, 7 do if fl.mask == (1 << bit) then KEYFIELD[row * 8 + bit] = fl end end end
  end end
end
F = 0
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if F == 150 then NK:post_coded(' RUN"' .. PROG .. '{ENTER}') end
  if F > 400 and F % 97 == 0 then KEYFIELD[43]:set_value(1) end
  if F > 400 and F % 97 == 3 then KEYFIELD[43]:set_value(0) end
  if NDONE >= NWANT or F > 20000 then manager.machine:exit() end
end)
