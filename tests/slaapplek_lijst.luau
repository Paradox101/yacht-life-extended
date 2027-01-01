--!nonstrict
-- Homes from Homestead's own list on the start screen.
local M, H = require("../scripts/lib/slaapplek_scherm"), require("../scripts/lib/slaapplek_huizen")
local bad, n = 0, 0
local function c(name, ok) n += 1 if not ok then bad += 1 end print((if ok then "OK   " else "FAIL ") .. name) end
for _, id in { "91385dcd", "7b9a700e", "ed2a5a17", "ddd750ea", "44343283", "abaa5c67" } do c("known without the list: " .. id, H[id] ~= nil) end
local r = M.keuzes(nil, nil, H, { "deadbeef" }, nil)
c("unknown home: no card", #r == 1)
M.aanvullen(H, nil) M.aanvullen(H, { 5, { id = "kapot1" }, { id = "kapot2", x = "1", y = 2, z = 3, naam = "x" }, { id = "deadbeef", x = 1, y = 2, z = 3, naam = "Nieuw huis" } })
c("broken rows do not count", H.kapot1 == nil and H.kapot2 == nil)
r = M.keuzes(nil, nil, H, { "deadbeef" }, nil)
c("new home from the list gets a card", #r == 2 and r[1].id == "deadbeef")
print(string.format("%d of %d OK", n - bad, n)) if bad > 0 then error("failed") end
