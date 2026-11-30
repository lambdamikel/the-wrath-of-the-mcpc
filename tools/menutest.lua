-- RUN"DISC", press one digit, then report the length of the BASIC program in
-- RAM (to see which file the menu loaded) and what was printed after the key.
-- Env: M_KEY (CPC key number of the digit)
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
KEY = tonumber(env("M_KEY"))
NK = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]; MEM = CPU.spaces["program"]
RAM = emu.item(manager.machine.devices[":ram"].items["0/m_pointer"])
KF = nil
for row = 0, 9 do
  local port = manager.machine.ioport.ports[string.format(":kbrow.%d", row)]
  if port then for name, f in pairs(port.fields) do
    if name ~= "Keyboard" then for bit = 0, 7 do if f.mask == (1 << bit) and row * 8 + bit == KEY then KF = f end end end
  end end
end
OUT = {}; ARMED = false
TAPO = MEM:install_read_tap(0xBB5A, 0xBB5A, "txtout", function(o, d, m)
  if ARMED and CPU.state["PC"].value == 0xBB5A then OUT[#OUT + 1] = string.char(CPU.state["A"].value) end
  return d end)
F = 0
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if F == 150 then NK:post_coded(' RUN"DISC"{ENTER}') end
  if F == 400 then KF:set_value(1); ARMED = true end
  if F == 404 then KF:set_value(0) end
  if F == 1400 then
    local a, n = 0x170, 0
    while true do
      local l = RAM:read(a) | (RAM:read(a + 1) << 8)
      if l == 0 or n > 2000 then break end
      a = a + l; n = n + 1
    end
    local s = table.concat(OUT):gsub("[\r\n]", " "):gsub("[^%g ]", ""):sub(1, 60)
    print(string.format("RESULT program %d bytes, %d lines | %s", a + 2 - 0x170, n, s))
    manager.machine:exit()
  end
end)
