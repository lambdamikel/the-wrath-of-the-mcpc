-- BASIC line profiler.  Every byte BASIC reads from the program text tells us
-- which line it is executing; the emulated time between two such reads is
-- charged to the line of the first.  Only counts while a game is running
-- (from line 520, the main loop, to line 3740+, end of game).
-- Env: P_PROG (program to RUN), P_BAS (its .BAS file, for line addresses),
--      P_FRAMES, P_OUT (report file), P_SEED, P_LS (1 = fake LambdaSpeak)
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
PROG, BAS, MAXF, OUTF = env("P_PROG"), env("P_BAS"), tonumber(env("P_FRAMES", "30000")), env("P_OUT")
math.randomseed(tonumber(env("P_SEED", "7")))
NK  = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]
MEM = CPU.spaces["program"]; IOS = CPU.spaces["io"]
if env("P_LS", "0") == "1" then
  TAPR = IOS:install_read_tap(0xFBEE, 0xFBEE, "lsr", function(o, d, m) return 32 end)
end
-- line table from the .BAS file (AMSDOS header + program loaded at &0170)
local f = io.open(BAS, "rb"); local s = f:read("a"); f:close()
local p = s:sub(129)
STARTS, NUMS = {}, {}
local i = 1
while true do
  local l = p:byte(i) | (p:byte(i + 1) << 8)
  if l == 0 then break end
  STARTS[#STARTS + 1] = 0x170 + i - 1
  NUMS[#NUMS + 1] = p:byte(i + 2) | (p:byte(i + 3) << 8)
  i = i + l
end
PEND = 0x170 + i
local function lineat(a)
  local lo, hi = 1, #STARTS
  while lo < hi do
    local mid = (lo + hi + 1) // 2
    if STARTS[mid] <= a then lo = mid else hi = mid - 1 end
  end
  return NUMS[lo], a - STARTS[lo]
end
TIME, HITS = {}, {}
-- game steps: the main loop calls GRA TEST (&BBF0) twice per step
NTEST = 0
TAPT = MEM:install_read_tap(0xBBF0, 0xBBF0, "test", function(offset, data, mask)
  if ACTIVE and CPU.state["PC"].value == 0xBBF0 then NTEST = NTEST + 1 end
  return data
end)
ACTIVE, LAST, LASTT, TOTAL = false, nil, nil, 0
TAPP = MEM:install_read_tap(0x170, PEND, "prof", function(offset, data, mask)
  if CPU.state["PC"].value < 0xC000 then return data end
  local ln, off = lineat(offset)
  local t = manager.machine.time:as_double()
  if ACTIVE and LAST then
    local dt = t - LASTT
    TIME[LAST] = (TIME[LAST] or 0) + dt; TOTAL = TOTAL + dt
  end
  -- off < 4 is a line header (BASIC walking the lines to find a GOTO
  -- target); only token reads mean the line is executing
  if off >= 4 then
    if ln ~= LAST then HITS[ln] = (HITS[ln] or 0) + 1 end
    if ln == 520 then ACTIVE = true                 -- the main loop (not the game set-up)
    elseif ln >= 3740 and ln <= 3810 then ACTIVE = false end
  end
  LAST, LASTT = ln, t
  return data
end)
KEYFIELD = {}
for row = 0, 9 do
  local port = manager.machine.ioport.ports[string.format(":kbrow.%d", row)]
  if port then for name, fl in pairs(port.fields) do
    if name ~= "Keyboard" then for bit = 0, 7 do if fl.mask == (1 << bit) then KEYFIELD[row * 8 + bit] = fl end end end
  end end
end
DIRS = { 0, 1, 2, 8 }
F, HELD, REL = 0, nil, 0
function press(k, n) if HELD then KEYFIELD[HELD]:set_value(0) end; HELD = k; KEYFIELD[k]:set_value(1); REL = F + n end
FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if HELD and F >= REL then KEYFIELD[HELD]:set_value(0); HELD = nil end
  if F == 150 then NK:post_coded(' RUN"' .. PROG .. '{ENTER}') end
  if F > 400 then
    if F % 97 == 0 then press(43, 3)
    elseif F % 23 == 0 and math.random() < 0.5 then press(DIRS[math.random(4)], 3) end
  end
  if F >= MAXF then
    local rows = {}
    for ln, t in pairs(TIME) do rows[#rows + 1] = { ln, t } end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    local o = io.open(OUTF, "w")
    o:write(string.format("total %.2f s in game, %d steps\n", TOTAL, NTEST // 2))
    for _, r in ipairs(rows) do o:write(string.format("%6d %9.3f %6.2f%% %8d\n", r[1], r[2], 100 * r[2] / TOTAL, HITS[r[1]] or 0)) end
    o:close()
    manager.machine:exit()
  end
end)
