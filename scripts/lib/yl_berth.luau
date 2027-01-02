-- What we put aboard: diving gear, a double bed, a TV where there is none, and a radio. One at a time, only on a free
-- place, fastened to the hull. Things of the yard or of other mods are never taken over, at most hidden for a while.
local N=vise.native.call
local F=require("yl_fleet")
local I=require("yl_interior")
local K=require("yl_galley")
local B={}
local function model(name) return vise.mm3_64(name) end
local function log(s) vise.log("[Leonida Yachts] "..s) end
local QUARTER=math.pi/2
local stock=I.layout.dibnah
-- The same rooms with the bed in place of the short couch.
local bedroom=table.clone(stock)
bedroom.bed,bedroom.sofa,bedroom.second=true,{-.35,-2.81,2.025,math.pi},{-.35,-2.23,2.025,0}
bedroom.eye,bedroom.aim,bedroom.fov,bedroom.cabin={1.31,-4.66,2.81},{-.40,-2.52,2.2},54,{1.105,-2.16,2.45,QUARTER}
-- A smaller set for where a folded blanket lies on the cabinet.
local wideTv=stock.tv
local smallTv={model="prop_am_tv_02a",at={1.82,-3.55,2.291},eye={1.385,-3.55,2.58},aim={1.78,-3.55,2.58},fov=66}

local BED=model("prop_am_bed_double_02a")
-- {name (log), model, at, yaw, obj}
local gear={name="the diving gear",model=model("prop_am_equipment_diving_01a"),yaw=0}
local bed={name="the bed",model=BED,at={-1.531,-2.54,1.402},yaw=QUARTER}
local tv={name="the TV",yaw=-QUARTER}
local radio={name="the radio",yaw=-QUARTER,tries=0}
local double={name="the speaker's radio",yaw=-QUARTER,tries=0} -- stands there while the sound is elsewhere
local cot={name="the bed",tries=0,next=0}
-- A double bed where the yard has none. Yakuruna: in the saloon, feet to the TV. CB69: a wide day bed on the upper deck,
-- feet to the stern. That one has no pillows to lean on (plain), so the game's own bed scene does not fit it.
-- mattress: height, which end the head is, its middle and its width, as measured.
-- room: what it takes up, from and to. xs and ys: where a ray goes down on the floor. yard: what stands there may be hidden.
local COT={
    yakuruna={model=BED,mattress="0x6009582D101FA7F2,0.62,1,0.00,-1.16,1.76;",at={.96,-4.06,2.082},yaw=math.pi,room={.08,1.9,-4.2,-1.7,1.9,3.6},xs={.14,.6,1.2,1.75},ys={-3.95,-2.9,-1.9},yard=true},
    calder={model="0x1CA166A6E165C4BF",mattress="0x1CA166A6E165C4BF,0.35,1,0.00,0.00,2.04;",plain=true, -- vise-validate: model-hash
        at={.47,-6.22,2.732},yaw=0,room={-.56,1.5,-7.31,-5.13,2.5,4.4},xs={-.45,.1,.8,1.4},ys={-7.2,-6.2,-5.25}},
}
local ALL={gear,bed,tv,radio,double,cot}
local RADIOS={"0xCFB4AD68C80E22A4","0x36F08028CFC3CE3D","0x60EE0FF67CF9DD75"} -- vise-validate: model-hash
-- The first free one. Dibnah: left of the TV. CB69: on the galley counter, by the gangway. Yakuruna: on the counter to
-- starboard. A fourth number: it faces the other way.
local RADIO={
    dibnah={{1.82,-2.68,2.291},{1.82,-2.60,2.291},{1.82,-2.76,2.291},{1.82,-2.52,2.291},{1.82,-2.44,2.291}},
    calder={{-.70,-2.60,1.235,QUARTER},{-.70,-2.65,1.235,QUARTER},{-.70,-2.55,1.235,QUARTER}},
    yakuruna={{1.80,-1.28,2.982},{1.80,-1.34,2.982},{1.80,-1.22,2.982}},
}
B.double={at=bed.at,yaw=bed.yaw,mattress={.62,1,0,-1.16,1.76}}

local hull,nextLook=nil,0
local making=nil -- what is being made now
local away=nil -- where the sound of the radio is, when not beside the TV
local radioKnown=false
local function attached(o,h) return N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",o,h) end
local function visible(o) return N("ENTITY::IS_ENTITY_VISIBLE","h->b",o) end
local function ours(k) return F.matches(k.obj,k.model) and N("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",k.obj) end
local function discard(k)
    if k.obj and ours(k) then
        N("ENTITY::DETACH_ENTITY","h,b,b->",k.obj,false,false)
        N("OBJECT::DELETE_OBJECT","buf->",buffer.fromstring(k.obj))
    end
    k.obj=nil
end
local function fasten(k,at)
    N("ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",k.obj,hull,-1,at[1],at[2],at[3],0,0,k.yaw,false,false,false,false,2)
end
local function solid(k,on) N("ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED","h,b->",k.obj,on) end
local function show(k,on)
    N("ENTITY::SET_ENTITY_VISIBLE","h,b->",k.obj,on)
    solid(k,on)
end
local function update() N("ENTITY::PROCESS_ENTITY_ATTACHMENTS","h->",hull) end
local function setTv(s)
    tv.model,tv.at,tv.station=model(s.model),s.at,s
end
setTv(wideTv)
local function watchFrom(s) stock.tv,bedroom.tv=s,s end
-- Under way only with a captain at the helm (B.sailing).
local function calm(h) return F.speed(h)<=.85 or B.sailing end
function B.gear() return gear.obj~=nil end
function B.radio() if radio.obj then return radio.obj,radio.at end return end

-- What is hidden for the bed on the Yakuruna: the couch or chairs of the yard.
local YARD={model("prop_am_sofa_01a_3s"),"0xFE1720D0BE660CC7"} -- vise-validate: model-hash
local hidden={}
local function putBack()
    for o in hidden do K.unmask(o) end
    table.clear(hidden)
end
local function overCot(x,y,z,m)
    local r=cot.spot.room
    return x>r[1]-m and x<r[2]+m and y>r[3]-m and y<r[4]+m and z>r[5] and z<r[6]
end
local function people(h,p)
    local list={}
    for _,a in {p,N("PLAYER::_GET_PARTNER_PED","->h")} do if vise.native.handle_valid(a) then table.insert(list,a) end end
    return list
end
local function somebody(h,p,test)
    for _,a in people(h,p) do if F.aboard(h,a) and test(I.relative(h,a)) then return true end end
    return false
end
local function onCot(x,y,z) return overCot(x,y,z,.25) end
local function makeRoom(h,p)
    if somebody(h,p,onCot) then return false end
    if not cot.spot.yard then return true end
    local x,y,z=F.offset(h,1.4,-2.9,2.5)
    local list=F.things(x,y,z,2)
    if not list then return false end
    for _,o in list do
        for _,m in YARD do
            if not F.matches(o,m) or not attached(o,h) or not visible(o) then continue end
            local u,v,w=I.relative(h,o)
            if u>.9 and overCot(u,v,w,.1) then K.mask(o,m) hidden[o]=true end
        end
    end
    return true
end

-- Is its place free? xs and ys: where a ray goes down on it.
local function bare(h,p,xs,ys,z,high,ghosts)
    for _,x in xs do for _,y in ys do if not I.surface(h,p,x,y,z,high,ghosts) then return false end end end
    return true
end
local function around(y,...)
    local t={}
    for _,d in {...} do table.insert(t,y+d) end
    return t
end
local function free(h,k,p)
    if k.spec then return K.ready(h,k,p) end
    if k==double then return radio.obj~=nil end
    if k==bed then
        return bare(h,p,{-1.35,-.65,.02,.57},{-3.29,-2.54,-1.77},1.4,1.25)
            and not somebody(h,p,function(x,y,z) return z>1.3 and z<3.45 and x<1.01 and x> -1.85 and y> -3.72 and y< -1.35 end)
    elseif k==cot then return bare(h,p,cot.spot.xs,cot.spot.ys,cot.at[3]+.003,1.25) and not somebody(h,p,onCot)
    elseif k==radio then return bare(h,p,{k.at[1]-.1,k.at[1],k.at[1]+.08},around(k.at[2],-.15,0,.15),k.at[3],.42,true)
    elseif k==tv then
        local w=if k.station==smallTv then .394 else .509
        return bare(h,p,{1.76,1.82,1.89},around(k.at[2],-w,-w/2,0,w/2,w),2.29,.87,true)
    end
    local x,y,z=k.at[1],k.at[2],k.at[3]
    local c,s=math.cos(k.yaw),math.sin(k.yaw)
    for _,q in {{-.19,-.31},{.16,-.31},{-.19,.13},{.16,.13},{0,0}} do
        if not I.surface(h,p,x+q[1]*c-q[2]*s,y+q[1]*s+q[2]*c,z,.73) then return false end
    end
    for _,a in people(h,p) do
        local u,v,w=I.relative(h,a)
        if math.abs(w-z)<1.9 and F.distance(u,v,x,y)<.7 then return false end
    end
    return true
end

-- Making one: load the model, have it made high above the yacht, find it there, and fasten it in its place.
local function closest(x,y,z,r,m) return N("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE","v3,f32,u64,b,b->h",x,y,z,r,m,false,false) end
local function done()
    if making then N("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",making.model) end
    making=nil
end
-- Called off while it was being made: it can still turn up above the yacht. Looked for a while longer, and taken away.
local strays={}
local function sweep()
    for n=#strays,1,-1 do
        local s=strays[n]
        s.left-=1
        local k={model=s.model,obj=closest(s.at[1],s.at[2],s.at[3],3,s.model)}
        if ours(k) and not N("ENTITY::IS_ENTITY_ATTACHED","h->b",k.obj) then
            local x,y,z=F.at(k.obj)
            if F.distance(x,y,s.at[1],s.at[2])<=.14 and z<s.at[3]+.5 then discard(k) s.left=0 end -- higher up hangs what the interior editor makes
        end
        if s.left<=0 then table.remove(strays,n) end
    end
end
local function abandon()
    if making and making.made then table.insert(strays,{at=making.made,model=making.model,left=600}) end
    done()
    if #strays>0 then sweep() end
end
local function make(k,now)
    making,k.asked,k.made=k,now,nil
    N("STREAMING::REQUEST_MODEL","u64->",k.model)
end
local function fitted(k)
    if k.spec then return end
    if k==gear then log("Diving gear fitted")
    elseif k==cot then
        B.changed,B.mattress=true,cot.spot.mattress
        B.sleeper=if cot.spot.plain then cot.model else nil
        log("Double bed fitted")
    elseif k==double then
        show(k,false)
        pcall(N,"AUDIO::_TURN_ENTITY_RADIO_OFF","h,b->b",k.obj,true)
        log("Radio can reach the speakers")
    elseif k==radio then
        away=nil
        log(string.format("Radio fitted at %.2f",k.at[2]))
    elseif k==bed then
        I.layout.dibnah=bedroom
        log("Double bed fitted")
    else
        watchFrom(k.station)
        log("Salon TV fitted")
    end
end
local function continue_(h,k,p,now)
    if now-k.asked>5 then
        abandon()
        nextLook=now+3
        return
    end
    if not k.made then
        if not N("STREAMING::HAS_MODEL_LOADED","u64->b",k.model) then return end
        if not calm(h) or not free(h,k,p) then return done() end
        local x,y,z=F.offset(h,0,0,9)
        if vise.native.handle_valid(closest(x,y,z,3,k.model)) or N("VISE::_CREATE_OBJECT","u64,v3,b->i32",k.model,x,y,z,true)~=1 then return done() end
        k.made={x,y,z}
        return
    end
    local m=k.made
    local o=closest(m[1],m[2],m[3],3,k.model)
    if not ours({obj=o,model=k.model}) then return end
    local x,y,z=F.at(o)
    if F.distance(x,y,m[1],m[2])>.14 or math.abs(z-m[3])>2.45 then return end
    k.obj=o
    done()
    if not calm(h) or not free(h,k,p) then return discard(k) end
    fasten(k,k.at)
    solid(k,not k.parent)
    update()
    if not attached(o,h) then return discard(k) end
    nextLook=now
    fitted(k)
end

-- Where the sound comes from: {x,y,z} on the yacht, or nil for beside the TV. Only with something to stand there instead.
function B.place(at)
    if not radio.obj or not hull or (at and not double.obj) then return false end
    local same=if at and away then at[1]==away[1] and at[2]==away[2] and at[3]==away[3] else at==away
    if same then return true end
    away=if at then {at[1],at[2],at[3]} else nil
    fasten(radio,away or radio.at)
    show(radio,away==nil)
    if double.obj then show(double,away~=nil) end
    update()
    return true
end
function B.clear()
    I.layout.dibnah=stock
    stock.straight=nil
    putBack()
    if B.sleeper then B.changed,B.sleeper=true,nil end
    K.clear(discard)
    for _,k in ALL do discard(k) end
    cot.tries,cot.next,radio.tries,double.tries,away=0,0,0,0,nil
    watchFrom(wideTv)
    abandon()
    hull,nextLook=nil,0
    B.couch,B.screen=nil,nil
end

-- What the yard put in the saloon of this Dibnah; that differs.
local COUCH={["0xDE2797ECC253C2CC"]={"short",-.90,-4.58},["0xEA4DC5013CABA066"]={"long",-.528,-3.326},[model("prop_am_sofa_39a_4s")]={"straight",-.98,-3.64}} -- vise-validate: model-hash
local VEST=model("prop_am_lifevest_01a")
local function saloon(h)
    local x,y,z=F.offset(h,-.9,-4.58,1.39)
    local has={}
    local vest=nil
    for _,o in F.things(x,y,z,6) or {} do
        local m=N("ENTITY::GET_ENTITY_MODEL","h->u64",o)
        local u,v,w=I.relative(h,o)
        local function at(a,b,c,wide,high) return F.distance(u,v,a,b)<wide and math.abs(w-c)<high end
        if m==VEST and at(-.82,-3.99,1.81,.12,.06) and not N("OBJECT::_IS_WORLD_ITEM_CARRIED","h->b",o) then vest=o end
        if not visible(o) then continue end
        local c=COUCH[m]
        if c and attached(o,h) and at(c[2],c[3],1.39,.08,.05) then has[c[1]]=true end
        if m==BED and F.distance(u,v,bed.at[1],bed.at[2])<2 then has.bed=true end
        if math.abs(u-1.8)<.45 and math.abs(v+3.36)<.85 and math.abs(w-2.29)<.65
            and (m==model(wideTv.model) or m==model(smallTv.model) or N("GRAPHICS::_GET_RENDERTARGET_NUM_OF_MODEL","u64->u32",m)==1) then has.tv=true end
    end
    stock.straight=has.straight
    if has.straight and vest then K.mask(vest,VEST,not attached(vest,h)) end -- it lies where you sit
    return has
end
-- The game can lose a thing while its number is still good and it still counts as fastened: nothing stands there, or it
-- is far from its place. Only looked at from close by, for further off the game puts things away itself.
local function lost(k,h,p,now)
    if not k.at or now<(k.look or 0) or (k.again or 0)>=3 then return false end
    k.look=now+1
    local at=if k==radio and away then away else k.at
    local x,y,z=F.at(k.obj)
    local u,v,w=F.offset(h,at[1],at[2],at[3])
    local a,b=F.at(p)
    local fine=type(x)~="number" or type(u)~="number" or F.distance(a,b,u,v)>10 or (F.distance(x,y,u,v)<1.5 and math.abs((z or 0)-w)<1.5)
    k.lost=if fine then 0 else (k.lost or 0)+1
    if k.lost<4 then return false end
    k.lost,k.again=0,(k.again or 0)+1
    log(k.name.." is gone, although the game says it is there: placed again")
    if k==radio then radio.tries=0 end
    return true
end
local function check(h,p,now)
    for _,k in ALL do
        if not k.obj or (F.matches(k.obj,k.model) and attached(k.obj,h) and not lost(k,h,p,now)) then continue end
        discard(k)
        if k==cot then
            putBack()
            B.changed=true
        elseif k==radio then
            discard(double)
            double.tries,away=0,nil
        elseif k==double and away then
            away={0,0,-99} -- whatever it was, it changes
            B.place(nil)
        elseif k==bed then I.layout.dibnah=stock
        elseif k==tv then watchFrom(wideTv) end
    end
end

-- Each of these returns what is to be made now, if anything.
local function wantGear(h,id,p)
    gear.at=I.layout[id].dive
    gear.yaw=if id=="calder" then -QUARTER else math.pi
    if not gear.at or gear.obj then return nil end
    local x,y,z=F.offset(h,gear.at[1],gear.at[2],gear.at[3])
    if vise.native.handle_valid(closest(x,y,z,.8,gear.model)) then return nil end
    return if free(h,gear,p) then gear else nil
end
local function wantCot(h,p,now,id)
    if cot.spot~=COT[id] then
        cot.spot=COT[id]
        cot.at,cot.yaw,cot.model=cot.spot.at,cot.spot.yaw,cot.spot.model
    end
    if now<cot.next then return nil end
    if cot.obj then -- the game can put the couch back later
        cot.next=now+5
        makeRoom(h,p)
        return nil
    end
    if cot.tries>=8 then return nil end
    cot.next=now+3
    if not makeRoom(h,p) then return nil end
    cot.tries+=1
    if free(h,cot,p) then return cot end
    if cot.tries==8 then
        putBack()
        log("no room for the bed, the sofa stays")
    end
    return nil
end
local function wantRadio(h,p,id)
    if not radioKnown then -- only now: while loading, the game may not be asked anything
        radioKnown=true
        for _,m in RADIOS do if not radio.model and N("STREAMING::IS_MODEL_VALID","u64->b",m) then radio.model=m end end
        if not radio.model then log("no radio in this game") end
    end
    if radio.obj then
        if double.obj or double.tries>=5 then return nil end
        double.tries+=1
        double.model,double.at=radio.model,radio.at
        return double
    end
    if not radio.model or radio.tries>=20 or (id=="dibnah" and not B.screen) then return nil end -- the TV goes first
    radio.tries+=1
    for _,at in RADIO[id] do
        radio.at,radio.yaw,double.yaw=at,at[4] or -QUARTER,at[4] or -QUARTER
        if free(h,radio,p) then return radio end
    end
    if radio.tries==20 then log("no free place for the radio") end
    return nil
end
local function wantSaloon(h,p)
    local has=saloon(h)
    local couch=has.short or has.long or has.straight
    if not couch and bed.obj then -- taken away with the interior editor: then no bed over it either
        discard(bed)
        I.layout.dibnah=stock
    end
    B.couch,B.screen=couch==true,has.tv==true or tv.obj~=nil
    if has.short and not has.bed and not bed.obj and free(h,bed,p) then return bed end
    if not has.tv and not tv.obj then
        for _,s in {wideTv,smallTv} do
            setTv(s)
            if free(h,tv,p) then return tv end
        end
    end
    return wantRadio(h,p,"dibnah")
end
function B.tick(h,p,now,allow,id)
    if hull~=h then
        B.clear()
        hull=h
    end
    if #strays>0 then sweep() end
    if not h then return end
    check(h,p,now)
    if gear.obj or bed.obj or tv.obj or radio.obj or cot.obj then update() end
    if making then return continue_(h,making,p,now) end
    if not allow or now<nextLook or not calm(h) then return end
    nextLook=now+1.25
    local a,b=F.at(p)
    local x,y=F.at(h)
    if F.distance(a,b,x,y)>32 then return end
    local k=wantGear(h,id,p) or (COT[id] and (wantCot(h,p,now,id) or wantRadio(h,p,id))) or (id=="dibnah" and wantSaloon(h,p)) or K.next(h,id,p,now,discard)
    if k then make(k,now) end
end
return B
