-- Cooking in the galley or at a grill, and a drink at the bar. Poses of the game itself, held on the hull,
-- so it also works under way.
local C={}
-- Where the hob is (hull coordinates): stand here, facing this way.
C.HOB={
    dibnah={x=-1.28,y=1.72,w=.62,d=.5,z0=2.2,z1=3.4,hd=0},
    calder={x=-1.5,y=-1.6,w=.34,d=.36,z0=.9,z1=1.9,hd=math.pi/2}, -- the plates on the counter to port
    yakuruna={x=.82,y=-.72,w=.38,d=.34,z0=2.6,z1=3.5,hd=-math.pi/2}, -- at the counter to starboard
}
C.MEALS={
    {name="Steak and vegetables",steps={{0x16A3A5B3,9},{0x53DFBB0E,12},{0xA399EA23,10}}}, -- chop, bake, eat
    {name="Vegetable stir-fry",steps={{0x16A3A5B3,11},{0x871DAEFC,12},{0xA399EA23,10}}},
}
C.GRILL={name="Burgers",steps={{0xAC030B3E,15},{0xA399EA23,10}}}
C.DRINK={name="Drink",steps={{0x68AA60CB,16}}}
-- E: Seats, relative(ship,p) -> x,y,z, heading(ship,p) -> relative to the hull, heal(amount), log
function C.new(E)
    local S={}
    local t
    local meal=0
    function S.busy() return t~=nil end
    -- What can be made where you stand: "cook", "grill" or "drink".
    function S.near(ship,id,p,items)
        local x,y,z=E.relative(ship,p)
        local q=C.HOB[id]
        if q and math.abs(x-q.x)<q.w and math.abs(y-q.y)<q.d and z>q.z0 and z<q.z1 and math.cos(E.heading(ship,p)-q.hd)>.5 then return "cook",q.hd end
        for _,i in items do
            if (i.k=="G" or i.k=="B") and math.abs(z-.95-i.z)<1.2 then
                local dx,dy=i.x-x,i.y-y
                if dx*dx+dy*dy<1.45^2 then
                    local hd=math.atan2(-dx,dy)
                    if math.cos(E.heading(ship,p)-hd)>.3 then return if i.k=="G" then "grill" else "drink",hd end
                end
            end
        end
        return
    end
    local function step(now)
        local q=t.what.steps[t.n]
        if E.Seats.busy(t.p) then E.Seats.rise(t.p) end
        t.at,t.till=now,now+q[2]
        t.held=E.Seats.deck(t.ship,t.p,{q[1]},now,nil,t.hd)
    end
    function S.start(kind,ship,p,hd,now)
        if t then return end
        local what=if kind=="grill" then C.GRILL elseif kind=="drink" then C.DRINK else nil
        if not what then meal=meal%#C.MEALS+1 what=C.MEALS[meal] end
        t={kind=kind,what=what,ship=ship,p=p,hd=hd,n=1}
        E.log("galley: "..what.name)
        step(now)
        return
    end
    -- Returns a message to show, if any.
    function S.tick(ship,p,now)
        if not t then return end
        -- Walked off, or something else got in the way: no meal.
        if ship~=t.ship or p~=t.p or (not E.Seats.busy(p) and now-t.at>.5) then
            E.log(string.format("galley: stopped at step %d",t.n))
            t=nil
            return
        end
        if now<t.till then return end
        if t.n<#t.what.steps then t.n+=1 step(now) return end
        local kind=t.kind
        E.Seats.rise(p)
        t=nil
        E.heal(if kind=="drink" then 25 else 10000)
        return if kind=="drink" then nil else "That was a good meal. You feel fit again."
    end
    function S.stop() if t then local p=t.p t=nil E.Seats.rise(p) end end
    return S
end
return C
