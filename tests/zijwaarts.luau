--!nonstrict
-- Thrusters: keys 1 and 2 move the yacht sideways, and never through a quay or a boat.
local M = require("../scripts/lib/yl_thrust")
local bad, n = 0, 0
local function c(name, ok) n += 1 if not ok then bad += 1 end print((if ok then "OK   " else "FAIL ") .. name) end
local function world(hd, wall)
	local w = { x = 0, y = 0, vx = 0, vy = 0, now = 0, said = {}, fast = 0, pushes = 0 }
	local cs, sn = math.cos(hd), math.sin(hd)
	-- wall: distance to starboard (+) or port (-) of a long quay, seen from the start
	local function ray(ax, ay, az, bx, by, bz)
		if not wall then return nil end
		local a, b = ax * cs + ay * sn, bx * cs + by * sn
		if (wall > 0 and a <= wall and b >= wall) or (wall < 0 and a >= wall and b <= wall) then local t = (wall - a) / (b - a) return ax + (bx - ax) * t, ay + (by - ay) * t end
		return nil
	end
	w.S = M.new({ at = function() return w.x, w.y end, heading = function() return hd end, velocity = function() return w.vx, w.vy end,
		push = function(_, x, y, t) w.vx, w.vy, w.turn = x, y, t w.pushes += 1 hd += t / 30 end, steer = function() return w.wheel or 0 end, room = function(_, side, half, long) return M.feel(ray, w.x, w.y, 0, hd, side, half, long) end,
		say = function(s) table.insert(w.said, s) end, log = function() end })
	function w.run(s, want, allow) for _ = 1, s * 30 do w.now += 1 / 30 w.S.step("h", "dibnah", allow ~= false, want, w.now, 1 / 30) w.fast = math.max(w.fast, math.sqrt(w.vx ^ 2 + w.vy ^ 2)) w.x += w.vx / 30 w.y += w.vy / 30 end end
	function w.side() return w.x * cs + w.y * sn end
	function w.ahead() return -w.x * sn + w.y * cs end
	return w
end
for _, hd in { 0, 1.2, 4 } do
	local w = world(hd) w.run(5, 1) c("2: to starboard, heading " .. hd, w.side() > 2 and math.abs(w.ahead()) < 0.01) c("not faster than 1 m/s", w.fast <= 1.001)
	local at = w.side() w.run(3, 0) c("let go: comes to rest", w.side() - at < 1 and math.abs(w.vx) + math.abs(w.vy) < 0.001 and not w.S.active)
	w.run(5, -1) c("1: to port", w.side() < at - 1)
end
for _, wall in { 7, -7, 4.1 } do
	local w = world(0.7, wall) w.run(40, if wall > 0 then 1 else -1)
	local left = math.abs(wall) - 3.6 - math.abs(w.side()) c(string.format("quay at %.1f m: stops, %.2f m left", wall, left), left > 0.3 and left < 0.6 and w.said[#w.said] == "No more room on that side.")
	local at = w.side() w.run(4, if wall > 0 then -1 else 1) c("and can leave again", math.abs(w.side() - at) > 1)
end
local w = world(0, 3.7) w.run(3, 1) c("already against it: does not push", math.abs(w.side()) < 0.001)
w = world(0) w.vy = 4 w.run(1, 1) c("under way: does nothing", w.pushes == 0 and w.x == 0)
w = world(0) w.run(2, 1, false) c("not at the helm: does nothing", w.pushes == 0)
w = world(0) w.run(2, 1) w.run(0.2, 1, false) local p = w.pushes w.run(1, 1, false) c("interrupted: lets go at once", w.pushes == p and not w.S.active)
w = world(0) w.run(3, 1) w.run(0.5, -1) c("other key: slows down first", w.vx > -0.2 and w.vx < 0.9) w.run(4, -1) c("then the other way", w.vx < -0.5)
w = world(0) w.run(10, 0) c("no key: hands off the yacht, one hint", w.pushes == 0 and #w.said == 1)
w = world(0) w.wheel = -1 w.run(5, 1) c("steering left while going to starboard", w.turn > 0.13 and w.S.active and w.fast > 0.9) w.wheel = 1 w.run(5, 1) c("steering right", w.turn < -0.13)
w.wheel = 0 w.run(3, 1) c("wheel straight: stops turning", math.abs(w.turn) < 0.001)
w = world(0) w.vy = 1 w.run(3, 2 - 1) c("speed ahead is kept", math.abs(w.vy - 1) < 0.01 and w.vx > 0.9)
print(string.format("%d of %d OK", n - bad, n)) if bad > 0 then error("failed") end
