-- Is there a camp of Immersive Camping around a point? Seen by its camper: one of these models, put there by a script.
local N=vise.native.call
local F=require("yl_fleet")
local C={}
local MODELS={}
for _,m in {
    "0x21D5061307A28EDC", -- Osprey Journey '78; vise-validate: model-hash
    "0x071F190F26C024CC", -- Willard Moocher '83; vise-validate: model-hash
    "0x2559BA9E0E35B891", -- Willard Trotter '95; vise-validate: model-hash
    "0x2D3AD15FD56BCBC0", -- Voyager, the caravan; vise-validate: model-hash
} do MODELS[if string.sub(m,1,2)=="0x" then m else vise.mm3_64(m)]=true end
function C.near(x,y,z)
    for h in F.vessels(x,y,z,35) or {} do
        if MODELS[N("ENTITY::GET_ENTITY_MODEL","h->u64",h)] and N("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h) then return true end
    end
    return false
end
return C
