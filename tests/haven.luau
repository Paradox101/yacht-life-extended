-- A full harbour: the game's list holds no more than `MAX` things, so a big search misses the pump.
-- Usage: luau.exe tests/haven.luau
local K = require("../scripts/lib/jacht_tanken_kern")
local good, total = 0, 0
local function c(name, ok) total += 1 if ok then good += 1 end print((if ok then "OK   " else "FAIL ") .. name) end
local things, list, MAX = {}, {}, 80
for i = 1, 600 do things[i] = { x = (i * 7.3) % 90 - 45, y = (i * 3.1) % 90 - 45, m = "junk" } end
local function pump(x, y) table.insert(things, { x = x, y = y, m = "pump" }) end
local calls = 0
local fake = {
	["ITEMSETS::CREATE_ITEMSET"] = function() list = {} return 1 end,
	["ITEMSETS::IS_ITEMSET_VALID"] = function() return true end,
	["ENTITY::_GET_ENTITIES_NEAR_POINT"] = function(x, y, _, r) calls += 1 for _, t in things do if #list < MAX and math.sqrt((t.x - x) ^ 2 + (t.y - y) ^ 2) < r then table.insert(list, t) end end end,
	["ITEMSETS::GET_ITEMSET_SIZE"] = function() return #list end,
	["ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET"] = function(i) return i end,
	["MISC::_GET_OBJECT_FROM_INDEXED_ITEM"] = function(i) return list[i + 1] end,
	["ENTITY::GET_ENTITY_MODEL"] = function(o) return o.m end,
	["ENTITY::GET_ENTITY_COORDS"] = function(o) return o.x, o.y, 1.5 end,
	["ITEMSETS::DESTROY_ITEMSET"] = function() end,
}
local E = { N = function(n, _, ...) return fake[n](...) end, valid = function(o) return o ~= nil end }
local models = { pump = true }
pump(4, -9)
c("one big search misses it", K.find(E, 0, 0, 0, 35, models) == nil)
local q, from, goes = nil, 0, 0
while not q and goes < 6 do goes += 1 q, from = K.sweep(E, 0, 0, 0, 35, models, from, 10) end
c("small searches find it", q ~= nil and q.x == 4 and q.y == -9 and goes <= 2)
things[#things] = nil
for _, p in { { 24, 23 }, { -34, 3 }, { 0, 34 }, { 17, -28 }, { -20, -20 } } do
	pump(p[1], p[2])
	q, from, goes = nil, 0, 0
	while not q and goes < 6 do goes += 1 q, from = K.sweep(E, 0, 0, 0, 35, models, from, 10) end
	c(string.format("found at %d %d", p[1], p[2]), q ~= nil and q.x == p[1])
	things[#things] = nil
end
pump(0, 40) calls = 0 q, from = nil, 0
for _ = 1, 8 do local a a, from = K.sweep(E, 0, 0, 0, 35, models, from, 10) q = q or a end
c("too far: not found, ten searches a go", q == nil and calls == 80)
things[#things] = nil
local stations = { { x = 33, y = -30 } }
pump(33, -30) pump(3, 2)
q, from, goes = nil, 0, 0
while not q and goes < 6 do goes += 1 q, from = K.sweep(E, 0, 0, 0, 60, models, from, 20, function(a, b) return K.nearest(stations, a, b) < 20 end) end
c("a known one does not hide a new one", q ~= nil and q.x == 3)
c("two docks in one harbour: both on the map", K.add(stations, q, 20) and #stations == 2 and not K.add(stations, { x = 5, y = 3 }, 20))
local function sea(x) return if x > 20 then 0 else nil end
c("by the water", K.shore(sea, function() return -5 end, 0, 0))
c("far from the water", not K.shore(sea, function() return -5 end, -30, 0))
c("water reported under dry land does not count", not K.shore(function() return 0 end, function() return 4 end, 0, 0))
print(string.format("%d of %d OK", good, total))
if good < total then error("tests failed", 0) end
