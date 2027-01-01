-- The yachts there are, and what is kept of yours between sessions. Only plain values go in there, never a handle.
local H={}
H.wakes={7,12,18,23}
H.protagonists={[0x072B3FF4]="Jason",[0xD058819F]="Lucia"}
H.order={"dibnah","calder","yakuruna"}
-- x,y,hd: where a new one is waiting. You have one at a time, so two can share a place.
H.models={
    dibnah={title="Dibnah",price=425000,x=447,y=925,hd=.32},
    calder={title="CB69",price=285000,x=402,y=925,hd=.32},
    yakuruna={title="Yakuruna",price=360000,x=447,y=925,hd=.32},
}
function H.new(id)
    local m=H.models[id]
    return {id=id,x=m.x,y=m.y,hd=m.hd,wreck=false,docked=false}
end
local function within(v,most) return type(v)=="number" and math.abs(v)<=most end
local function placed(q) return within(q.x,9000) and within(q.y,10000) and within(q.hd,6.284) end
local function boat(id,q)
    local b=H.new(id)
    if placed(q) then b.x,b.y,b.hd,b.docked=q.x,q.y,q.hd,q.docked==true end
    b.wreck=q.wreck==true
    return b
end
-- Reads what was saved, also by older versions. The second value is money owed: version 2 let you have several yachts,
-- and the ones you lose are paid back. Once it is saved as version 3 that is done, so never again after that.
function H.decode(raw)
    local s={v=3,active="",boats={},home=false}
    if type(raw)~="table" then return s,0 end
    if raw.v==1 then
        if raw.owned==true then s.active,s.boats.dibnah,s.home="dibnah",boat("dibnah",raw),raw.home==true and placed(raw) end
        return s,0
    end
    if (raw.v~=2 and raw.v~=3) or type(raw.boats)~="table" then return s,0 end
    local owed=0
    for _,id in H.order do
        if type(raw.boats[id])=="table" then
            if s.active=="" or raw.active==id then s.active=id end
            owed+=H.models[id].price
        end
    end
    local id=s.active
    if id=="" then return s,0 end
    s.boats[id]=boat(id,raw.boats[id])
    s.home=raw.home==true
    if raw.v==3 then return s,0 end
    if type(raw.homes)=="table" then for _,name in H.protagonists do s.home=s.home or raw.homes[name]==id end end
    return s,owed-H.models[id].price
end
-- What you get for it: four fifths of the price.
function H.worth(id) return math.floor(H.models[id].price*.8) end
-- Minutes until that hour; the same time means a whole day.
function H.untilWake(hour,minute,wake)
    local left=(wake*60-hour*60-minute)%1440
    return if left==0 then 1440 else left
end
return H
