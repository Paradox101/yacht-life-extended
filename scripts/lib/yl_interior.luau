-- The rooms of each yacht, as measured aboard: where you stand, sit and look, and what there is to do where.
-- All seen from the middle of the hull: to starboard, to the bow, up; then a direction.
local F=require("yl_fleet")
local N=vise.native.call
local I={}
local QUARTER=math.pi/2
-- Floor: of the room you live in. Cabin, guest, deck, landing, ride: where somebody is put down (a metre above the floor).
-- Sofa, second: lying places, on top of the cushion. Eye, aim, fov: the camera there. Dive: the diving gear.
I.layout={
    dibnah={floor=1.39,deck={0,-7.2,2.65},cabin={1.105,-2.16,2.45,QUARTER},guest={1.10,-8.2,2.55,.65},dive={-1.10,-8.32,1.396},
        closet={1.09,-4.61,2.4,1.10},jasonAngle=.88, -- the camera of his wardrobe stands on the other side
        sofa={-.97,-3.73,1.832,-QUARTER},second={-.59,-1.845,1.832,math.pi},eye={1.56,-3.86,3.04},aim={-.91,-3.21,2.10},fov=83,
        tv={model="prop_am_tv_03a",at={1.82,-3.36,2.291},eye={1.28,-3.36,2.64},aim={1.78,-3.36,2.64},fov=67}},
    calder={floor=.33,deck={0,-5.7,1.58},cabin={.42,2.77,1.61,0},guest={1.1,-5.95,1.54,.65},dive={3.65,-6.51,.332},closet={.04,.27,1.42,math.pi},
        bath={2.86,-.75,-.38,QUARTER},landing={2.85,.66,-.36,QUARTER},ride={0,-2.25,1.48,0},
        sofa={.09,4,1.013,math.pi},second={-1.95,2.58,1.013,-QUARTER},eye={.63,1.35,2.24},aim={-.67,3.8,1.19},fov=80,
        tv={model="prop_am_tv_03b",at={-1.232,-3,2.131},eye={-1.23,-2.42,2.13},aim={-1.23,-2.96,2.13},fov=75},
        upper={model="prop_am_tv_03a",at={-1.973,-1.898,3.608},eye={-1.44,-1.9,3.96},aim={-1.94,-1.9,3.96},fov=67}},
    -- Saloon, aft deck and swim platform. The TV is the yacht's own, in the front wall; the bed is fitted by yl_berth.
    yakuruna={floor=2.08,cabin={.6,-7.6,3.14,0},guest={-.9,-7.6,3.24,.65},dive={1.35,-7.45,2.086},closet={-.6,-1.2,3.09,math.pi+.12},
        tv={model="prop_am_tv_04b",at={0,.62,3.45},reach=4.3}},
}
-- What there is to do where you stand: {what, x from, to, y from, to, z from, to}. The first that fits counts; false is
-- "nothing here". bed: only with (true) or without (false) the double bed on the Dibnah.
local FAR=99
local ZONES={
    dibnah={
        {"locker",.78,1.46,-5.23,-4.31,2.16,2.64}, -- by the hat at the aft end of the TV cabinet
        {"ski",0,FAR,-12.4,-10.8,.94,1.89},{"rinse",-FAR,0,-12.4,-10.8,.94,1.89},
        {"sleep",.72,1.61,-2.72,-1.48,2.12,2.8,bed=true},
        {"sleep",-1.68,.24,-5.36,-1.28,1.97,3.35,bed=false},
        {"tv",.24,1.76,-4.28,-2.44,1.97,3.35},{"sleep",.24,1.76,-2.46,-1.27,1.97,3.35},
    },
    calder={
        {"ski",-FAR,-1.67,-8.6,-6,.88,1.78},{"locker",-.31,.45,-.21,.7,1.08,1.72},{"upper",-2.35,-.22,-2.6,-1.2,3.18,4.64},
        {"rinse",1.96,3.72,-1.96,-.17,-.9,0},{"bathroom",1.96,3.72,-.17,.92,-.9,0},
        {false,.72,1.6,2.32,3.36,.97,2.42},{"sleep",-2.54,1.38,1.56,4.6,.97,2.42},
        {"tv",-2.14,.46,-3.2,-1.86,.97,2.42},{"tv",-.24,.46,-1.86,-1.49,.97,2.42}, -- the edge of the galley stays free for the game
    },
    yakuruna={
        {"ski",0,2.6,-14,-12.1,.95,2},{"rinse",-2.6,0,-14,-12.1,.95,2},{"locker",-1.15,.05,-1.75,-.45,2.63,3.53},
    },
}
function I.relative(h,p) return N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",h,F.at(p)) end
function I.near(h,id,p)
    local x,y,z=I.relative(h,p)
    local bed=I.layout.dibnah.bed==true
    for _,q in ZONES[id] or {} do
        if x>=q[2] and x<q[3] and y>q[4] and y<q[5] and z>q[6] and z<q[7] and (q.bed==nil or q.bed==bed) then return q[1] or nil end
    end
    return nil
end
function I.place(h,id,p,where)
    local q=I.layout[id][where]
    local x,y,z=F.offset(h,q[1],q[2],q[3])
    F.move(p,x,y,z,F.heading(h)+(q[4] or 0))
end
-- The first thing straight below a point of the yacht, from up above it to down below. Returns how high above the lower
-- end that is, and what it is; nil when there is nothing.
local hit,point,normal,entity=buffer.create(32),buffer.create(32),buffer.create(32),buffer.create(32)
local function below(h,p,x,y,z,up,down)
    local a,b,c=F.offset(h,x,y,z+up)
    local u,v,w=F.offset(h,x,y,z-down)
    local ray=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",a,b,c,u,v,w,-1,p,4)
    if N("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",ray,hit,point,normal,entity,false)~=2 or buffer.readi32(hit,0)==0 then return nil end
    return buffer.readf32(point,8)-w,buffer.readstring(entity,0,16)
end
-- Is that floor bare, with height of free room above it? ghosts: what you bump into while the game says it is gone does
-- not count. That cannot be cleared away, but something else can be put there.
function I.surface(h,p,x,y,z,height,ghosts)
    local up,what=below(h,p,x,y,z,height,.18)
    if not up then return false end
    if ghosts and vise.native.handle_valid(what) and not N("ENTITY::DOES_ENTITY_EXIST","h->b",what) then return true end
    return math.abs(up-.18)<.055
end
-- Is there a cushion under head, middle and feet? Not every version of a yacht has the same furniture.
function I.supports(h,p,q)
    local stock=I.layout.dibnah
    local last=if q==stock.second and not stock.bed then .15 else .48 -- a loose pillow lies at the head there
    for _,d in {-.48,0,last} do
        local up=below(h,p,q[1]+d*math.cos(q[4]),q[2]+d*math.sin(q[4]),q[3],.62,.24)
        if not up or math.abs(up-.24)>.105 then return false end
    end
    return true
end
return I
