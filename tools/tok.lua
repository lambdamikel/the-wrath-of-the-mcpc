-- LOAD an ASCII BASIC file, then dump the tokenised program (from &0170 to
-- the 0000 end marker) to T_OUT.  Env: T_SRC, T_OUT, T_LOG
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
SRC, OUTF, LOG = env("T_SRC"), env("T_OUT"), env("T_LOG")
NK  = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]
MEM = CPU.spaces["program"]
RAM = emu.item(manager.machine.devices[":ram"].items["0/m_pointer"])
function ram(a) return RAM:read(a) end
OUT = {}
TAPO = MEM:install_read_tap(0xBB5A, 0xBB5A, "txtout", function(offset, data, mask)
  if CPU.state["PC"].value == 0xBB5A then OUT[#OUT + 1] = string.char(CPU.state["A"].value) end
  return data end)
F, STAGE = 0, 0
local function finish(msg)
  local f = io.open(LOG, "w"); f:write((msg or "") .. table.concat(OUT)); f:close()
  manager.machine:exit()
end
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  local s = table.concat(OUT)
  if STAGE == 0 and F == 150 then NK:post_coded(' LOAD"' .. SRC .. '"{ENTER}'); STAGE = 1; MARK = #s
  elseif STAGE == 1 and not NK.is_posting and s:sub(MARK + 1):find("Ready") then
    STAGE = 2; DONE = F
  elseif STAGE == 2 and F > DONE + 10 then
    local a, t = 0x170, {}
    while true do
      local l = ram(a) | (ram(a + 1) << 8)
      if l == 0 then break end
      for i = 0, l - 1 do t[#t + 1] = string.char(ram(a + i)) end
      a = a + l
    end
    t[#t + 1] = "\0\0"
    local f = io.open(OUTF, "wb"); f:write(table.concat(t)); f:close()
    finish()
  end
  if F > 60000 then finish("TIMEOUT\n") end
end)
