-- LOAD and RUN an ASCII BASIC file, capture everything it prints to R_OUT
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
NK = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]; MEM = CPU.spaces["program"]
OUT = {}; ARMED = false
TAPO = MEM:install_read_tap(0xBB5A, 0xBB5A, "txtout", function(o, d, m)
  if CPU.state["PC"].value == 0xBB5A and ARMED then OUT[#OUT + 1] = string.char(CPU.state["A"].value) end
  return d end)
F = 0
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if F == 150 then NK:post_coded(' RUN"' .. env("R_SRC") .. '"{ENTER}'); ARMED = true end
  local s = table.concat(OUT)
  if (F > 200 and s:find("END\r")) or F > 60000 then
    local f = io.open(env("R_OUT"), "w"); f:write(s); f:close(); manager.machine:exit()
  end
end)
