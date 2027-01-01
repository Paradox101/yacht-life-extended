--!nonstrict
local K, D = require("../scripts/lib/jacht_modshop_kern"), require("../scripts/lib/jacht_modshop_data")
local fails, n = 0, 0
local function c(name, ok) n += 1 if not ok then fails += 1 end print((if ok then "OK   " else "FAIL ") .. name) end
local slotOf = {}
for _, k in D.categories do for _, i in k.items do if i[3] then for n_, x in i[3] do slotOf[x] = k.slots[n_] end elseif i[1] ~= 0 then slotOf[i[1]] = k.slot end end end
local HULL, WRAP = D.categories[1], D.categories[4]
local bundles = {}
for _, k in D.categories do for _, i in k.items do if i[3] then bundles[i[1]] = i[3] end end end
local INT, TINT = D.categories[5], D.categories[7]
local function world(o)
	local w = { hulls = { h1 = {} }, refuse = {}, needsEmpty = {}, cash = 10000, calls = 0, max = 0, lag = {}, saves = 0, now = 0 }
	for k, v in o or {} do w[k] = v end
	w.E = { valid = function(h) return w.hulls[h] ~= nil end, log = function(s) w.log = s end, save = function() w.saves += 1 end,
		bank = function(d) if w.broken and d ~= 0 then return nil end w.cash += d return w.cash end,
		N = function(name, _, h, a)
			w.calls += 1
			if bundles[a] and string.find(name, "ADD_MOD") then
				local st = w.hulls[h]
				if not w.refuse[a] then table.insert(w.lag, function() for _, x in bundles[a] do st[slotOf[x]] = x end end) end
				return
			end
			local s = w.hulls[h]
			if string.find(name, "GET_CURRENT") then return s[a] or 0
			elseif string.find(name, "ADD_MOD") then
				local sl = slotOf[a] or w.extra[a]
				if w.refuse[a] or (w.needsEmpty[a] and s[sl]) then return end
				table.insert(w.lag, function() s[sl] = a end)
			else for k, v in s do if v == a then s[k] = nil end end end
		end }
	w.extra = w.extra or {}
	return w
end
local function run(w, s, f) for _ = 1, s * 20 do w.now += 0.05 for _, g in w.lag do g() end w.lag = {} w.calls = 0 f(w.now) w.max = math.max(w.max, w.calls) end end
local A, B, C3 = HULL.items[1][1], HULL.items[2][1], HULL.items[3][1]
do
	local w = world() w.hulls.h1[HULL.slot] = C3
	local rows = K.fitting(w.E, "h1", D.categories, { [WRAP.slot] = true })
	c("another yacht: only rows it has something in, and the wrap", #rows == 2 and rows[1] == HULL and rows[2] == WRAP)
	w.hulls.h1 = {} c("nothing known yet: every row", K.fitting(w.E, "h1", D.categories, {}) == D.categories)
end
do
	local w = world() w.hulls.h1[HULL.slot] = C3
	local S = K.shop(w.E, "h1", D.categories) local r, wr = S.rows[1], S.rows[4]
	S.pick(r, 1, w.now) run(w, 1, S.tick) c("preview", w.hulls.h1[HULL.slot] == A and S.name(r) == "Phantom")
	c("price", S.total() == HULL.price)
	S.pick(wr, 2, w.now) run(w, 1, S.tick) c("two parts", S.total() == HULL.price + WRAP.price and w.hulls.h1[WRAP.slot] == WRAP.items[2][1])
	local ok, p = S.buy(w.now) c("paid", ok and p == 7500 and w.cash == 2500)
	S.close(w.now) run(w, 2, S.tick) c("kept after paying", S.done and w.hulls.h1[HULL.slot] == A and w.hulls.h1[WRAP.slot] == WRAP.items[2][1])
end
do
	local w = world() w.hulls.h1[HULL.slot] = C3
	local S = K.shop(w.E, "h1", D.categories) local r = S.rows[1]
	S.pick(r, 1, w.now) S.pick(S.rows[4], 2, w.now) run(w, 1, S.tick) S.close(w.now) run(w, 2, S.tick)
	c("leaving restores, free", S.done and w.hulls.h1[HULL.slot] == C3 and w.hulls.h1[WRAP.slot] == nil and w.cash == 10000)
	S = K.shop(w.E, "h1", D.categories) S.pick(S.rows[1], 1, w.now) run(w, 1, S.tick) S.abort() run(w, 0.2, function() end) c("unload restores", w.hulls.h1[HULL.slot] == C3)
	S = K.shop(w.E, "h1", D.categories) S.pick(S.rows[1], -1, w.now) c("wraps around", S.rows[1].index == #HULL.items)
	c("not before it is fitted", S.buy(w.now) == false and w.cash == 10000)
	w.hulls.h1 = nil S.tick(w.now) c("yacht gone: closes", S.done)
end
do
	local w = world({ refuse = { [A] = true }, needsEmpty = { [B] = true } }) w.hulls.h1[HULL.slot] = C3
	local S = K.shop(w.E, "h1", D.categories) local r = S.rows[1]
	S.pick(r, 1, w.now) run(w, 3, S.tick) c("refused: old part back, free", w.hulls.h1[HULL.slot] == C3 and S.total() == 0 and r.note ~= nil and r.state == "ok")
	S.pick(r, 2, w.now) run(w, 3, S.tick) c("fits after clearing the slot", w.hulls.h1[HULL.slot] == B)
	w.cash = 100 c("too poor", S.buy(w.now) == false and w.cash == 100)
	w.cash, w.broken = 9000, true c("payment fails", S.buy(w.now) == false) run(w, 3, S.tick) c("payment fails: look back", w.hulls.h1[HULL.slot] == C3 and w.cash == 9000)
end
do
	local w, sv = world(), {} w.hulls.h1[HULL.slot] = A
	local vis = { [WRAP.slot] = true }
	local L = K.look(w.E, D.look, vis, sv) local ship, pause = "h1", false
	local f = function(t) L.tick(ship, t, pause) end
	local key = string.format("%08X", HULL.slot)
	run(w, 8, f) c("first look saved", sv[key] == A and L.ready) c("few calls per tick", w.max <= 4)
	w.hulls.h1[HULL.slot] = B run(w, 30, f) c("Kerosene change saved", sv[key] == B)
	pause = true w.hulls.h1[HULL.slot] = C3 run(w, 30, f) c("preview is not saved", sv[key] == B)
	w.hulls.h1[HULL.slot] = B pause = false run(w, 30, f) c("still the same", sv[key] == B)
	w.hulls.h1[HULL.slot] = C3 L.bought() run(w, 6, f) c("purchase saved quickly", sv[key] == C3)
	w.hulls = { h2 = { [HULL.slot] = A, [WRAP.slot] = WRAP.items[2][1] } } run(w, 1, f) ship = "h2" run(w, 12, f)
	c("new hull gets the look", w.hulls.h2[HULL.slot] == C3 and w.hulls.h2[WRAP.slot] == nil and L.ready) c("restore did not overwrite the memory", sv[key] == C3)
	w.refuse[C3] = true w.hulls = { h3 = { [HULL.slot] = A } } ship = "h3" run(w, 40, f) c("refused part: memory kept", sv[key] == C3 and w.hulls.h3[HULL.slot] == A)
	w.hulls.h3[HULL.slot] = B run(w, 30, f) c("and a later change counts", sv[key] == B)
	c("few calls per tick, always", w.max <= 6)
	w.hulls = { h4 = {} } ship = "h4" run(w, 20, f) c("unloaded hull: nothing saved", sv[key] == B)
end
do
	local bad = 0
	for _, k in D.categories do for _, i in k.items do if type(i[1]) ~= "number" or i[2] == "" then bad += 1 end end end
	c("data", #D.categories == 8 and bad == 0 and table.find(D.look, HULL.slot) ~= nil and table.find(D.look, WRAP.slot) ~= nil and WRAP.items[1][1] == 0)
end
do -- the name on the stern stays the same on a new hull, also for who saved a look before names were part of it
	local NAME, now, seen = nil, 0, 0
	for _, k in D.categories do if k.title == "Yacht name" then NAME = k end end
	c("62 names, part of the look", #NAME.items == 62 and table.find(D.look, NAME.slot) ~= nil)
	local w = world() local A, B = HULL.items[1][1], NAME.items
	w.hulls.h1 = { [HULL.slot] = A, [NAME.slot] = B[47][1] }
	local old = { [string.format("%08X", HULL.slot)] = A }
	local L, ship = K.look(w.E, D.look, {}, old), "h1"
	local function go(s) for _ = 1, s * 10 do now += 0.1 L.tick(ship, now, false) for _, f in w.lag do f() end w.lag = {} end end
	go(40) c("name joins an older saved look", old[string.format("%08X", NAME.slot)] == B[47][1])
	w.hulls = { h2 = { [HULL.slot] = A, [NAME.slot] = B[3][1] } } ship = "h2" go(40)
	c("new hull gets the same name", w.hulls.h2[NAME.slot] == B[47][1] and L.ready)
end
do
	local w = world() local st = w.hulls.h1
	for i, x in INT.items[3][3] do st[INT.slots[i]] = x end
	local S = K.shop(w.E, "h1", D.categories) local r, t = S.rows[5], S.rows[7]
	local function is(k, item) for i, s in k.slots do if (st[s] or 0) ~= (if item[3] then item[3][i] else 0) then return false end end return true end
	c("current interior is named", S.name(r) == "Current: " .. INT.items[3][2] and S.name(t) == "Current: None")
	S.pick(r, 1, w.now) S.pick(t, 3, w.now) run(w, 2, S.tick)
	c("bundles fitted and priced", is(INT, INT.items[1]) and is(TINT, TINT.items[3]) and S.total() == INT.price + TINT.price and not r.note)
	S.close(w.now) run(w, 3, S.tick) c("bundles go back, free", S.done and is(INT, INT.items[3]) and is(TINT, { 0 }) and w.cash == 10000)
	S = K.shop(w.E, "h1", D.categories) r = S.rows[5] S.pick(r, 1, w.now) run(w, 2, S.tick)
	c("bundle paid once", S.buy(w.now) and w.cash == 10000 - INT.price and S.buy(w.now) == false) S.pick(r, 1, w.now) run(w, 2, S.tick) c("own choice again is free", S.total() == 0)
	S.close(w.now) run(w, 3, S.tick) c("bundle kept", is(INT, INT.items[1]))
	w.refuse[INT.items[2][1]] = true S = K.shop(w.E, "h1", D.categories) S.pick(S.rows[5], 2, w.now) run(w, 3, S.tick) c("bundle refused: loose parts work", is(INT, INT.items[2]))
	S.abort() run(w, 0.2, function() end) c("bundle: unload restores", is(INT, INT.items[1]))
	w.refuse[INT.items[2][3][1]] = true S = K.shop(w.E, "h1", D.categories) S.pick(S.rows[5], 2, w.now) run(w, 5, S.tick)
	c("half a bundle is undone, free", is(INT, INT.items[1]) and S.total() == 0 and S.rows[5].note ~= nil)
end
print(string.format("%d of %d OK", n - fails, n))
