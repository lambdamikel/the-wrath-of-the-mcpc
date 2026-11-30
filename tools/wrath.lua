-- Drive "The Wrath of the MCPC" in MAME: type RUN"<prog>, play like a
-- (simple) player, take snapshots, measure.  Used by tools/run.sh.  Env:
--   W_PROG      program to RUN                W_FRAMES  frames to run (50 = 1 s)
--   W_SHOTS     directory for snapshots       W_EVERY   snapshot every N frames
--   W_SEED      seed for the bot              W_LS      1 = simulated LambdaSpeak,
--               (always ready, logs utterances to ls-out.txt)
--   W_KEYS_FROM no keys before this frame     W_YKEY    key number of the "any key"
--   W_YSTOP     no "any key" after this frame             (43 = Y, 57 = 3)
--   W_POKE      "7804=3": write RAM at frame 1500 (the Z80 game's level)
--   W_SMART     "x2,y2,dir1" hex addresses from build/wrathz80.sym: steer the
--               player away from visited cells in the Z80 game's map
--   W_SPACE     1 = teleport when boxed in (with W_SMART)
--   W_DUMPHEAD  "addr,n,file": dump screen RAM when the byte at addr (the Z80
--               game's headleft) counts down to n
--   W_AYLOG     file: every AY register write
--   W_SNDLOG    file: every SOUND QUEUE packet
-- Writes speed.txt (steps/s from the GRA TEST calls, long pauses) into W_SHOTS.
local function env(n, d) local v = os.getenv(n); if v == nil or v == "" then return d end; return v end
PROG   = env("W_PROG", "WRATHJOY")
MAXF   = tonumber(env("W_FRAMES", "6000"))
SHOTS  = env("W_SHOTS", "")
EVERY  = tonumber(env("W_EVERY", "50"))
KEYS_FROM = tonumber(env("W_KEYS_FROM", "400"))
LS     = env("W_LS", "0") == "1"
math.randomseed(tonumber(env("W_SEED", "1")))

NK  = manager.machine.natkeyboard; NK.in_use = true
CPU = manager.machine.devices[":maincpu"]
SCR = manager.machine.screens[":screen"]
IOS = CPU.spaces["io"]

LSOUT = {}
-- GRA TEST ABSOLUTE (&BBF0): the main loop calls TEST twice per step, so its
-- call times give the loop speed and its longest pauses (stalls)
MEM = CPU.spaces["program"]
NTEST, LASTT, GAPS, BIGS = 0, nil, {}, {}
TAPT = MEM:install_read_tap(0xBBF0, 0xBBF0, "test", function(offset, data, mask)
  if CPU.state["PC"].value == 0xBBF0 then
    local t = manager.machine.time:as_double()
    if LASTT then
      GAPS[#GAPS + 1] = t - LASTT
      if t - LASTT > 0.25 and t - LASTT < 3 then BIGS[#BIGS + 1] = string.format("%d %.2f %.3f", F, LASTT, t - LASTT) end
    end
    LASTT = t; NTEST = NTEST + 1
  end
  return data end)
if LS then
  TAPR = IOS:install_read_tap(0xFBEE, 0xFBEE, "lsr", function(offset, data, mask) return 32 end)
  TAPW = IOS:install_write_tap(0xFBEE, 0xFBEE, "lsw", function(offset, data, mask)
    LSOUT[#LSOUT + 1] = { manager.machine.time:as_double(), data & 0xFF }; return data end)
end

KEYFIELD = {}
for row = 0, 9 do
  local port = manager.machine.ioport.ports[string.format(":kbrow.%d", row)]
  if port then
    for name, f in pairs(port.fields) do
      if name ~= "Keyboard" then
        for bit = 0, 7 do if f.mask == (1 << bit) then KEYFIELD[row * 8 + bit] = f end end
      end
    end
  end
end

-- W_POKE="7804=3": write RAM at frame 1500 (e.g. the speed level of the Z80 game)
-- W_SMART="x2,y2,dir1" (hex addresses from build/wrathz80.sym): steer the player
--   away from visited cells in the Z80 game's map at #9000; W_SPACE=1: teleport
--   when boxed in
RAM = emu.item(manager.machine.devices[":ram"].items["0/m_pointer"])
POKES = {}
for a, v in env("W_POKE", ""):gmatch("(%x+)=(%d+)") do POKES[#POKES + 1] = { tonumber(a, 16), tonumber(v) } end
SMART = nil
local sx, sy, sd = env("W_SMART", ""):match("(%x+),(%x+),(%x+)")
if sx then SMART = { tonumber(sx, 16), tonumber(sy, 16), tonumber(sd, 16) } end
SPACE = env("W_SPACE", "0") == "1"
local function rw(a) return RAM:read(a) | (RAM:read(a + 1) << 8) end
local CDX, CDY = { [0] = 1, 0, -1, 0 }, { [0] = 0, -1, 0, 1 }
local function freerun(cx, cy, d)
  local n = 0
  for k = 1, 3 do
    local x, y = (cx + CDX[d] * k) % 40, (cy + CDY[d] * k) % 25
    if RAM:read(0x9000 + y * 40 + x) ~= 0 then break end
    n = n + 1
  end
  return n
end
LASTSTEER = 0
-- W_DUMPHEAD="addr,n,file": dump screen RAM when the byte at addr counts down
-- to n (the Z80 game's headleft: n head segments still to draw)
local dha, dhn, dhf = env("W_DUMPHEAD", ""):match("(%x+),(%d+),(.+)")
DHA = dha and tonumber(dha, 16); DHN = tonumber(dhn or "0"); DHF = dhf; DHPREV = 0

-- W_AYLOG=file: every AY register write as "seconds reg value" (PPI port A
-- holds the value, port C bits 7-6 = 11 selects the register, 10 writes)
AYLOG = env("W_AYLOG", "")
AYW = {}
if AYLOG ~= "" then
  local porta = 0
  AYTA = IOS:install_write_tap(0xF400, 0xF4FF, "ppia", function(o, d, m) porta = d & 0xFF; return d end)
  local reg = 0
  AYTC = IOS:install_write_tap(0xF600, 0xF6FF, "ppic", function(o, d, m)
    local v = d & 0xC0
    if v == 0xC0 then reg = porta
    elseif v == 0x80 then AYW[#AYW + 1] = string.format("%.3f %d %d", manager.machine.time:as_double(), reg, porta) end
    return d end)
end

-- W_SNDLOG=file: every SOUND QUEUE packet (&BCAA) as
-- "seconds channel ampenv toneenv period noise volume duration"
SNDLOG = env("W_SNDLOG", "")
SNDW = {}
if SNDLOG ~= "" then
  TAPS = MEM:install_read_tap(0xBCAA, 0xBCAA, "sndq", function(o, d, m)
    if CPU.state["PC"].value == 0xBCAA then
      local hl = CPU.state["HL"].value
      local b = {}
      for i = 0, 8 do b[i] = MEM:read_u8(hl + i) end
      SNDW[#SNDW + 1] = string.format("%.3f %d %d %d %d %d %d %d", manager.machine.time:as_double(),
        b[0], b[1], b[2], b[3] | (b[4] << 8), b[5], b[6], b[7] | (b[8] << 8))
    end
    return d end)
end

-- CPC key numbers
K_UP, K_RIGHT, K_DOWN, K_LEFT = 0, 1, 2, 8
K_Y = tonumber(env("W_YKEY", "43"))               -- the "any key" (Y; 57 = "3")
YSTOP = tonumber(env("W_YSTOP", "999999"))         -- no more "any key" after this frame
DIRS = { K_UP, K_RIGHT, K_DOWN, K_LEFT }
GKEY = { [0] = K_RIGHT, K_DOWN, K_LEFT, K_UP }      -- game direction -> cursor key

F, HELD, RELEASE_AT, NSHOT = 0, nil, 0, 0
function press(k, n)
  if HELD then KEYFIELD[HELD]:set_value(0) end
  HELD = k; KEYFIELD[k]:set_value(1); RELEASE_AT = F + n
end

FN = emu.add_machine_frame_notifier(function()
  F = F + 1
  if HELD and F >= RELEASE_AT then KEYFIELD[HELD]:set_value(0); HELD = nil end
  if F == 150 then NK:post_coded(' RUN"' .. PROG .. '{ENTER}') end
  if F == 1500 then for _, pk in ipairs(POKES) do RAM:write(pk[1], pk[2]) end end
  if DHA then
    local v = RAM:read(DHA)
    if v == DHN and DHPREV == DHN + 1 and DHF then
      local t = {}
      for a = 0xC000, 0xFFFF do t[#t + 1] = string.char(RAM:read(a)) end
      local o = io.open(DHF, "wb"); o:write(table.concat(t)); o:close(); DHF = nil
    end
    DHPREV = v
  end
  if F > KEYS_FROM then
    if F % 97 == 0 and F < YSTOP then press(K_Y, 3)          -- "any key" / play again
    elseif SMART then
      if F - LASTSTEER >= 4 and not HELD then
        local x2, y2, d = rw(SMART[1]), rw(SMART[2]), RAM:read(SMART[3])
        if x2 < 640 and y2 < 400 and d < 4 then
          local cx, cy = x2 // 16, y2 // 16
          if freerun(cx, cy, d) < 2 then
            local best, bestn = nil, freerun(cx, cy, d)
            for _, nd in ipairs({ (d + 1) % 4, (d + 3) % 4 }) do
              local n = freerun(cx, cy, nd)
              if n > bestn then best, bestn = nd, n end
            end
            if best then press(GKEY[best], 3); LASTSTEER = F
            elseif SPACE then press(47, 3); LASTSTEER = F end
          elseif F % 151 == 0 then press(GKEY[(d + (math.random(2) == 1 and 1 or 3)) % 4], 3); LASTSTEER = F
          end
        end
      end
    elseif F % 23 == 0 and math.random() < 0.5 then press(DIRS[math.random(4)], 3) end
  end
  if SHOTS ~= "" and F > 400 and F % EVERY == 0 then
    NSHOT = NSHOT + 1
    SCR:snapshot(string.format("%s/f%06d.png", SHOTS, F))
  end
  if F >= MAXF and SNDLOG ~= "" then
    local f = io.open(SNDLOG, "w"); f:write(table.concat(SNDW, "\n")); f:close()
  end
  if F >= MAXF and AYLOG ~= "" then
    local f = io.open(AYLOG, "w"); f:write(table.concat(AYW, "\n")); f:close()
  end
  if F >= MAXF then
    -- gaps < 3 s are inside a game; longer ones are between games
    local play, n, big, mx = 0, 0, 0, 0
    for _, g in ipairs(GAPS) do
      if g < 3 then play = play + g; n = n + 1; if g > 0.25 then big = big + 1 end; if g > mx then mx = g end end
    end
    local f = io.open((SHOTS ~= "" and SHOTS or ".") .. "/speed.txt", "w")
    for _, b in ipairs(BIGS) do f:write("gap frame/start/len " .. b .. "\n") end
    f:write(string.format("tests=%d play=%.1fs steps/s=%.2f stalls>0.25s=%d maxgap=%.3fs\n", n, play, n / 2 / math.max(play, 0.001), big, mx))
    f:close()
    if LS then
      local f = io.open((SHOTS ~= "" and SHOTS or ".") .. "/ls-out.txt", "w")
      -- one line per utterance: start time, send duration, text
      local t0, txt = nil, {}
      for _, e in ipairs(LSOUT) do
        local t, b = e[1], e[2]
        -- an utterance: optional &DF, the text, CR (8030/8028 send no &DF)
        if b == 0xDF then t0, txt = t, {}
        elseif b == 13 then
          if t0 and #txt > 0 then f:write(string.format("%8.2f %6.3f %s\n", t0, t - t0, table.concat(txt))) end
          t0, txt = nil, {}
        elseif b >= 32 and b < 127 then
          if not t0 then t0 = t end
          txt[#txt + 1] = string.char(b)
        end
      end
      f:close()
    end
    manager.machine:exit()
  end
end)
