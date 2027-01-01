-- A camera of our own. It hangs on the yacht: moved by hand every frame it is one frame late under way, and shakes.
-- What belongs to it is kept with whoever asked for it: t.cam, t.shot (which view), t.tied (where on the yacht), t.look.
local N=vise.native.call
local V={}
local OUTSIDE={eye={-24,-23,10},fov=35}
local LOOK={vise.joaat("INPUT_LOOK_LR"),vise.joaat("INPUT_LOOK_UD")}
local function exists(id) return id~=nil and N("CAMERA::DOES_CAM_EXIST","i32->b",id) end
local function active(id) return exists(id) and N("CAMERA::IS_CAM_ACTIVE","i32->b",id) end
local function usable(v) return type(v)=="number" and v==v and math.abs(v)>=.01 end
local function stick(id)
    N("PAD::ENABLE_CONTROL_ACTION","i32,u32->",0,id)
    local v=N("PAD::GET_CONTROL_UNBOUND_NORMAL","i32,u32->f32",0,id)
    if not usable(v) then v=N("PAD::GET_CONTROL_NORMAL","i32,u32->f32",0,id) end
    return if usable(v) then math.clamp(v*1.4,-1,1) else 0
end
-- Looking around with the mouse or the right stick.
function V.look(t,now)
    local dt=math.clamp(now-(t.lookAt or now),0,.05)
    t.lookAt=now
    t.look=t.look or {0,0}
    t.look[1]=math.clamp(t.look[1]-stick(LOOK[1])*2.4*dt,-2.8,2.8)
    t.look[2]=math.clamp(t.look[2]-stick(LOOK[2])*1.8*dt,-1.1,1.1)
end
-- The same view again, for a yacht that moves.
function V.follow(t,h,F)
    if t.cam and t.shot~=nil and active(t.cam) then V.start(t,h,F,t.shot or nil) end
end
local function tie(t,h,eye)
    N("CAMERA::ATTACH_CAM_TO_ENTITY","i32,h,v3,b->",t.cam,h,eye[1],eye[2],eye[3],true)
    t.tied={eye[1],eye[2],eye[3],n=0}
end
-- room: {eye, aim, fov} seen from the yacht; without it the whole yacht from outside.
function V.start(t,h,F,room)
    local shot=room or false
    if t.shot~=shot then t.look=nil end
    t.shot=shot
    local eye=(room or OUTSIDE).eye
    local x,y,z=F.offset(h,eye[1],eye[2],eye[3])
    local a,b,c
    if room then a,b,c=F.offset(h,room.aim[1],room.aim[2],room.aim[3])
    else
        a,b,c=F.at(h)
        c+=2.7
    end
    local q=t.tied
    if q and exists(t.cam) then
        if q[1]~=eye[1] or q[2]~=eye[2] or q[3]~=eye[3] then tie(t,h,eye)
        else
            q.n+=1
            if q.n==20 then -- does it really hang there?
                local u,v,w=N("CAMERA::GET_CAM_COORD","i32->v3",t.cam)
                local off=if type(w)=="number" then math.sqrt((u-x)^2+(v-y)^2+(w-z)^2) else 0
                vise.log(string.format("[Leonida Yachts] camera on the yacht: %.2f m off at %.1f m/s",off,F.speed(h)))
                if off>1 then
                    N("CAMERA::DETACH_CAM","i32->",t.cam)
                    t.tied,t.untied=nil,true
                end
            end
        end
    end
    V.point(t,x,y,z,a,b,c,(room or OUTSIDE).fov)
    if t.cam and not t.tied and not t.untied then tie(t,h,eye) end
end
-- From x,y,z towards a,b,c.
function V.point(t,x,y,z,a,b,c,fov)
    local pitch=math.atan2(c-z,math.sqrt((a-x)^2+(b-y)^2))
    local yaw=math.atan2(x-a,b-y)
    local l=t.look
    if l then
        yaw+=l[1]
        local want=math.clamp(pitch+l[2],-1.35,1.35)
        l[2]=want-pitch -- not further than that, also not in secret
        pitch=want
    end
    -- One camera for all views in a row: after one stops, the game's own takes a frame to come back.
    if t.cam and active(t.cam) then
        if not t.tied then N("CAMERA::SET_CAM_COORD","i32,v3->",t.cam,x,y,z) end
        N("CAMERA::SET_CAM_ROT","i32,v3,i32->",t.cam,pitch,0,yaw,2)
        N("CAMERA::SET_CAM_FOV","i32,f32->",t.cam,fov)
        return
    end
    if not N("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b") then return end -- somebody else's is on
    local id=N("CAMERA::CREATE_CAMERA_WITH_PARAMS","u32,v3,v3,f32,b,i32->i32",vise.joaat("DEFAULT_SCRIPTED_CAMERA"),x,y,z,pitch,0,yaw,fov,false,2)
    if not id or id==0 or id==-1 or not exists(id) then return end
    t.cam=id
    N("CAMERA::SET_CAM_ACTIVE","i32,b->",id,true)
    N("CAMERA::RENDER_SCRIPT_CAMS","b,b,i32,b,b,i32->",true,false,0,true,false,0)
end
function V.stop(t)
    local id=t.cam
    t.cam,t.tied,t.untied=nil,nil,nil
    if not exists(id) then return end
    if active(id) then
        N("CAMERA::RENDER_SCRIPT_CAMS","b,b,i32,b,b,i32->",false,false,0,true,false,0)
        N("CAMERA::SET_CAM_ACTIVE","i32,b->",id,false)
    end
    N("CAMERA::DESTROY_CAM","i32,b->",id,false)
end
return V
