-- The pages of the phone app: four tabs (the trip, places, aboard, the yacht itself) with a few pages below them.
-- A row is {name, value, explanation, action, number}. What the app cannot do itself it gives back as an action.
local Home=require("yl_home")
local Places=require("yl_places")
local M={}
M.TABS={{"trip","Trip"},{"places","Places"},{"aboard","Aboard"},{"yacht","Yacht"}}
M.PARTIES={{"luxury","Luxury party","Gowns and suits, as at a gala."},{"swim","Swimwear party","Bikinis and swim shorts."},{"wild","Wild & Free","Club outfits, wild dancing and party lights."}}
local ABOVE={swim="places",place="places",music="aboard",party="aboard",shop="yacht",buy="shop",sell="yacht",restore="trip"}
local CREW={captain_stay=true,captain_new=true} -- about the captain himself, not about the trip
local OPENS={swim="swim",extra_music="music",party="party",shop="shop",sell_ask="sell",restore_ask="restore"}

local function money(n)
    local s=string.format("%d",math.floor(n))
    repeat local k s,k=string.gsub(s,"^(%d+)(%d%d%d)","%1,%2") until k==0
    return "$"..s
end
local function far(m) return if m<1000 then string.format("%d m",math.floor(m+.5)) else string.format("%.1f km",m/1000) end
local function tabOf(page)
    while ABOVE[page] do page=ABOVE[page] end
    return page
end
-- back: to the row you came from.
function M.page(v,page,back)
    v.at=v.at or {}
    if v.page then v.at[v.page]=v.focus end
    v.page,v.focus,v.notice=page,if back then v.at[page] or 1 else 1,nil
end
function M.home(v,state)
    v.at={}
    v.id=state.active
    M.page(v,if state.active=="" then "shop" else "trip")
    return v
end
function M.open(state) return M.home({},state) end

local PAGE={}
function PAGE.trip(v,add,boat)
    if boat.wreck then return add("Restore yacht",money(Home.models[boat.id or v.id].price/10),"A new one, ready at the yacht icon on the map.","restore_ask") end
    for _,r in v.captain or {} do if not CREW[r[4]] then add(table.unpack(r)) end end
    if v.bring then add("Bring yacht here",">","The captain sails it to the water nearest to you.","bring") end
    if v.anchor=="down" then add("Weigh anchor","Down","Let the yacht go again.","anchor")
    elseif v.anchor then add("Drop anchor","Up","It stays exactly here while you swim or ride.","anchor") end
    if v.places then
        if v.home then add("Take us home",far(v.home.far),"To your own berth, straight along the quay.","captain_home") end
        if v.pump then
            add("Refuel",if v.pump[2] then string.format("%d%%",math.floor(v.pump[2]*100+.5)) else ">","He sails to the pump. You pay from your bank account.","captain_fuel")
            add("Nearest marina",far(v.pump[1]),"The captain finds a free berth there.","captain_dock")
        end
        add("Sightseeing tour",if v.touring then "Stop" else "Start","Three views and back again.","captain_tour")
    end
end
function PAGE.places(v,add)
    if not v.places then return end
    for n,q in v.places do add(Places.name(q),">","Sail here, rename or remove.","place",n) end
    if v.swims then add("Swim and dive",">","Anchor off a beach, with the SeaShark in the water.","swim") end
    add("Save this place","+","Remember where the yacht lies now.","place_add")
    add(if v.home then "Move home here" else "Make this home","+","This place, and how it lies now, becomes your berth.","place_home")
end
function PAGE.aboard(v,add)
    if not v.extra then return end
    for _,r in v.extra do add(table.unpack(r)) end
    if v.party~=nil then add("Throw a party",if v.party then "On" else ">","Dancing guests on every deck. Choose the dress code.","party") end
    if v.decor then add("Edit interior",">","Furnish your yacht from above.","decor") end
end
function PAGE.yacht(v,add,boat)
    if not boat.wreck then for _,r in v.captain or {} do if CREW[r[4]] then add(table.unpack(r)) end end end
    if v.start~=nil then add("Start screen",if v.start then "On" else "Off","Choose where you begin when the game has loaded.","start_screen") end
    add("Other yachts",">","Look at the others and their prices.","shop")
    add("Sell yacht",money(Home.worth(v.id)),"From shore, for 80% of the price.","sell_ask")
end
function PAGE.swim(v,add) for n,q in v.swims or {} do add(q.name,far(q.far),"Anchor in clear water, with the SeaShark ready.","captain_swim",n) end end
function PAGE.place(v,add)
    local q=v.places and v.places[v.place]
    if not q then return end
    add("Sail here",">","The captain takes you there.","place_go")
    add("Name",Places.name(q),"Choose another name.","place_name")
    add("Remove","","Forget this place.","place_drop")
end
function PAGE.music(v,add) for _,r in v.stations or {} do add(table.unpack(r)) end end
function PAGE.party(v,add)
    if v.party==nil then return end
    for _,q in M.PARTIES do add(q[2],if v.party==q[1] then "On" else "",q[3],if v.party==q[1] then "none" else "party_start",q[1]) end
    if v.party then add("End the party","","Everybody goes home.","party_stop") end
end
function PAGE.shop(_,add,boat,state)
    for _,id in Home.order do
        local d=Home.models[id]
        if id==state.active then add(d.title,if boat.wreck then "Lost" else "Yours","This is your yacht.","mine",id)
        else add(d.title,money(d.price),if boat then "You own one at a time: sell yours first." else "Collect it at the yacht icon on the map.","choose",id) end
    end
end
local function sure(v,add,label,cost,why,action)
    add("Cancel","","Keep things as they are.","back")
    add(label,money(cost),why,action)
end
function PAGE.buy(v,add) sure(v,add,"Buy yacht",Home.models[v.pick].price,"Collect it at the yacht icon on the map.","buy") end
function PAGE.sell(v,add) sure(v,add,"Sell yacht",Home.worth(v.id),"It is no longer yours after this.","sell") end
function PAGE.restore(v,add) sure(v,add,"Restore yacht",Home.models[v.id].price/10,"Collect it at the yacht icon on the map.","restore") end
-- Never an empty page.
local EMPTY={trip={"On its way","","The captain is bringing the yacht to you."},place={"Gone","","This place is no longer there."},
    music={"No music","","No radio stations found."},swim={"Nothing near","","No beach with good water around here."}}

function M.rows(v,state)
    local boat=state.boats[state.active]
    local rows={}
    local function add(...) table.insert(rows,{...}) end
    PAGE[v.page](v,add,boat,state)
    if #rows==0 then
        local e=EMPTY[v.page]
        if boat and boat.wreck then e={"Yacht lost","","Restore it under Trip first."} elseif not e then e={"Yacht away","","Bring it to you under Trip first."} end
        add(e[1],e[2],e[3],"none")
    end
    v.tabs=if boat then M.TABS else nil
    v.tab=tabOf(v.page)
    v.top=boat~=nil and v.tab==v.page
    local place=v.page=="place" and v.places and v.places[v.place]
    v.title=if v.top then Home.models[state.active].title elseif place then Places.name(place)
        elseif v.page=="buy" then Home.models[v.pick].title
        else ({shop=if boat then "Other yachts" else "Choose a yacht",swim="Swim and dive",music="Music",party="Throw a party",sell="Sell "..(if boat then Home.models[v.id].title else ""),restore="Restore"})[v.page] or "Leonida Yachts"
    return rows
end
-- One press. Returns "close", an action for outside, or nil.
function M.step(v,key,state)
    local row=v.rows[v.focus]
    local action=row[4]
    if key=="DPAD_UP" then v.focus=(v.focus-2)%#v.rows+1 v.notice=nil
    elseif key=="DPAD_DOWN" then v.focus=v.focus%#v.rows+1 v.notice=nil
    elseif key=="B" or (key=="A" and action=="back") or (key=="DPAD_LEFT" and not v.top) then
        local up=if v.page=="shop" and state.active=="" then nil else ABOVE[v.page]
        if up then M.page(v,up,true) elseif key=="B" then return "close" end
    elseif (key=="DPAD_LEFT" or key=="DPAD_RIGHT") and v.top then
        for n,q in M.TABS do
            if q[1]==v.page then M.page(v,M.TABS[(n-1+(if key=="DPAD_LEFT" then -1 else 1))%#M.TABS+1][1],true) break end
        end
    elseif key=="A" then
        if action=="none" then return
        elseif action=="mine" then M.page(v,"yacht",true)
        elseif action=="choose" then
            if state.active~="" then v.notice="Sell your current yacht first." else v.pick=row[5] M.page(v,"buy") end
        elseif action=="place" then v.place=row[5] M.page(v,"place")
        elseif OPENS[action] then
            M.page(v,OPENS[action])
            if action=="extra_music" then for n,q in v.stations or {} do if q[2]=="On" then v.focus=n end end end
        else
            if row[5]~=nil then v.pick=row[5] end
            return action
        end
    end
end
return M
