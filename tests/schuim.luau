--!nonstrict
-- Thruster sound and foam: start, keep going, change side, and leave nothing behind.
local M = require("../scripts/lib/yl_wash")
local bad, n = 0, 0
local function c(name, ok) n += 1 if not ok then bad += 1 end print((if ok then "OK   " else "FAIL ") .. name) end
local id, on, fx, played, spots, broken = 0, {}, {}, {}, {}, false
local function count(t) local k = 0 for _ in t do k += 1 end return k end
local S = M.new({ play = function(f) table.insert(played, f) if broken then return nil end id += 1 if not f:find("_end") then on[id] = true end return id end,
	move = function() end, quiet = function(i) on[i] = nil end, ears = function() end,
	foam = function(_, _, x, y, _, t) if broken then return nil end id += 1 fx[id] = true table.insert(spots, { x, y, t }) return id end,
	alive = function(i) return fx[i] == true end, still = function(i) fx[i] = nil end, low = function() return -1 end, at = function() return 1, 2, 3 end, log = function() end })
local t = 0
local function run(s, side) for _ = 1, s * 30 do t += 1 / 30 S.step("h", side, { 3.6, 12.8 }, t) end end
run(3, 1) c("one sound, foam at bow and stern", #played == 1 and count(fx) == 2)
c("to starboard: foam to port", spots[1][1] < 0 and spots[2][1] < 0 and spots[1][3] > 1.5 and spots[1][2] > 0 and spots[2][2] < 0)
run(1, -1) c("other side: foam moves over", count(fx) == 2 and spots[3][1] > 0 and #played == 1)
run(10, -1) c("held long: the sound carries on", #played == 2)
for k in fx do fx[k] = nil break end run(1.5, -1) c("foam gone: comes back", count(fx) == 2)
S.stop() c("stop: foam gone, sound fades", count(fx) == 0 and played[#played]:find("_end") ~= nil)
local k = #played S.stop() c("stopping twice is quiet", #played == k)
broken = true run(5, 1) c("no sound device: tries only now and then", #played - k <= 3) S.stop() c("and stops without error", count(fx) == 0)
print(string.format("%d of %d OK", n - bad, n)) if bad > 0 then error("failed") end
