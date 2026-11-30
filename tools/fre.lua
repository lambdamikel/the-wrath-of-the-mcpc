-- RUN"F_PROG, get into a game, snapshot it, break with ESC ESC and PRINT FRE(0).
-- Prints the program's last output lines (the free memory) on stdout.
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
PROG, SHOT = env("F_PROG"), env("F_SHOT", "")
NK  = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]; MEM = CPU.spaces["program"]
SCR = manager.machine.screens[":screen"]
OUT = {}
TAPO = MEM:install_read_tap(0xBB5A, 0xBB5A, "txtout", function(o, d, m)
  if CPU.state["PC"].value == 0xBB5A then OUT[#OUT + 1] = string.char(CPU.state["A"].value) end
  return d end)
NT = 0
TAPT = MEM:install_read_tap(0xBBF0, 0xBBF0, "test", function(o, d, m)
  if CPU.state["PC"].value == 0xBBF0 then NT = NT + 1 end
  return d end)
KEYFIELD = {}
for row = 0, 9 do
  local port = manager.machine.ioport.ports[string.format(":kbrow.%d", row)]
  if port then for name, fl in pairs(port.fields) do
    if name ~= "Keyboard" then for bit = 0, 7 do if fl.mask == (1 << bit) then KEYFIELD[row * 8 + bit] = fl end end end
  end end
end
F, T0, STAGE = 0, nil, 0
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if F == 150 then NK:post_coded(' RUN"' .. PROG .. '{ENTER}') end
  if STAGE == 0 and F > 400 and F % 97 == 0 then KEYFIELD[43]:set_value(1) end
  if STAGE == 0 and F > 400 and F % 97 == 3 then KEYFIELD[43]:set_value(0) end
  if STAGE == 0 and NT > 20 then STAGE = 1; T0 = F end
  if STAGE == 1 and F == T0 + 100 then
    if SHOT ~= "" then SCR:snapshot(SHOT) end
    KEYFIELD[66]:set_value(1)
  end
  if STAGE == 1 and F == T0 + 104 then KEYFIELD[66]:set_value(0) end
  if STAGE == 1 and F == T0 + 110 then KEYFIELD[66]:set_value(1) end
  if STAGE == 1 and F == T0 + 114 then KEYFIELD[66]:set_value(0); STAGE = 2; MARK = #OUT end
  if STAGE == 2 and F == T0 + 160 then NK:post_coded(' PRINT FRE(0){ENTER}') end
  if STAGE == 2 and F == T0 + 400 then
    local s = table.concat(OUT, "", MARK + 1):gsub("\r", "")
    print("[" .. PROG .. "] " .. s:gsub("\n", " | ")); manager.machine:exit()
  end
  if F > 20000 then print("[" .. PROG .. "] TIMEOUT stage " .. STAGE); manager.machine:exit() end
end)
