-- SP only. Change deltas solely on the mounted player's mover. GIANTS still
-- applies every delta with the normal PlayerCCT collision mask in PlayerMover:update.
RFS_Climb={}
local C=RFS_Climb
C.standoff=.48

local function relative(a,p)
    local x,y,z=p:getPosition()
    local dx,dz=x-a.x,z-a.z
    return dx*a.nx+dz*a.nz,dx*a.nz-dz*a.nx,y-a.y
end

-- The invisible rail envelope is 480 mm wide by 70 mm deep. Check the
-- signed distances of both capsule ends before introducing a body.
function C.clearOf(a,p)
    local front,side,h=relative(a,p)
    local capsule=p.capsuleController
    local r=capsule:getRadius()
    local padding=r+capsule:getSkinWidth()
    if math.abs(side)>.24+padding or h>3.5+padding or h+capsule:getTotalHeight()<-.1 then return true end
    local sin=math.sin(a.lean)
    local distance=front*math.cos(a.lean)+h*sin
    return distance+r*sin>.035+padding or distance+(capsule:getTotalHeight()-r)*sin<-(.035+padding)
end

function C.resetApproach()
    C.approach,C.held=nil,0
end

-- PlayerOnFootStateMachine resets live axes after mover:update. Use only
-- signed values and the matching world direction from the completed frame.
function C.approachLadder(p,ladders,dt)
    local input=p.inputComponent
    if C.active or not next(ladders) or not input or input.locked or not p.mover or not p.mover.isGrounded
        or not p:getIsControlled() or p:getIsInVehicle() or g_gui:getIsGuiVisible()
        or g_currentMission.isPlayerFrozen or g_savegameController:getIsSaving()
        or (input.lastMoveForward or 0)<.35 or math.abs(input.lastMoveRight or 0)>.2
        or (input.lastJumpPower or 0)>0 then
        C.resetApproach()
        return
    end
    for tool in pairs(ladders) do
        local a=tool.rfs.anchor
        local front,side,h=relative(a,p)
        if front>=.24 and front<=.49 and math.abs(side)<=.19 and math.abs(h)<=.18
            and (input.lastWorldDirectionX or 0)*a.nx+(input.lastWorldDirectionZ or 0)*a.nz<-.92
            and RFS.carried(tool,p) then
            if C.approach~=tool then C.approach,C.held=tool,0 end
            C.held=C.held+math.min(dt,50)
            if C.held>=150 then
                C.resetApproach()
                if C.start(tool,p) then return true end
            end
            return
        end
    end
    C.resetApproach()
end

local function release(state)
    for _,slot in ipairs(state.methods) do
        if rawget(slot.object,slot.name)==slot.replacement then slot.object[slot.name]=slot.old end
    end
    C.active=nil
end
function C.leave(tool)
    if not tool or C.approach==tool then C.resetApproach() end
    if C.active and (not tool or C.active.tool==tool) then release(C.active) end
end
function C.action(p)
    local _,_,_,_,dy=p:getLookRay()
    if C.active then return dy and dy<-.6 and "leave" or "descend" end
    return dy and dy<-.6 and "take" or "climb"
end
local function supported(state)
    local p,o=state.player,state.tool
    return p==g_localPlayer and not p.isDeleted and p:getIsControlled() and not p:getIsInVehicle()
        and o.rfs.anchor==state.anchor and o:getHolder()==p and p:getFarmId()==state.anchor.farmId
        and p.mover==state.mover and p.mover:getIsPhysicsEnabled() and not p.mover.isFlightActive
        and not p.mover.isOnLadder and not p.mover.isSwimming
end
function C.check()
    if C.active and not supported(C.active) then release(C.active) end
end
local function replace(state,object,name,replacement)
    state.methods[#state.methods+1]={object=object,name=name,old=rawget(object,name),replacement=replacement}
    object[name]=replacement
end
local function clamp(n,lo,hi) return math.min(hi,math.max(lo,n)) end
function C.start(o,p)
    local a=o.rfs.anchor
    if C.active or not a or not p.inputComponent or not p.mover or type(p.mover.updateDeltas)~="function" then return false end
    if not o.rfs.body or not entityExists(o.rfs.body) or not getIsAddedToPhysics(o.rfs.body) then return false end
    local state={mover=p.mover,tool=o,player=p,anchor=a,methods={}}
    if not supported(state) then return false end
    local front,side,h=relative(a,p)
    local footX,footZ=a.x+C.standoff*a.nx,a.z+C.standoff*a.nz
    if front<.22 or (front-C.standoff)^2+side^2>.45^2 or math.abs(h)>.20 then return false end
    C.resetApproach()
    local normal=p.mover.updateDeltas
    local slope=math.tan(a.lean)
    local function deltas(mover,dt)
        if C.active~=state then return normal(mover,dt) end
        if not supported(state) then release(state); return normal(mover,dt) end
        local px,py,pz=mover:getPosition()
        local height=py-a.y
        local lineX,lineZ=footX-a.nx*height*slope,footZ-a.nz*height*slope
        local drift=(lineX-px)^2+(lineZ-pz)^2
        if height<-.25 or height>2.48 or drift>.52^2 then
            release(state)
            return normal(mover,dt)
        end
        mover.currentForceX,mover.currentForceY,mover.currentForceZ=0,0,0
        mover.currentSpeed,mover.currentVelocityX,mover.currentVelocityY,mover.currentVelocityZ=0,0,0,0
        if g_gui:getIsGuiVisible() or g_currentMission.isPlayerFrozen then return 0,0,0 end
        local elapsed=math.min(dt,60)
        local step=elapsed*.00078
        local axis=clamp(p.inputComponent.moveForward,-1,1)
        if axis<-.1 and height<.075 then release(state); return 0,0,0 end
        -- A solid object may block a rung or the bottom of the ladder.
        -- Return to ordinary capsule movement when sustained descent stalls.
        if axis<-.1 then
            if not state.checkHeight or height<state.checkHeight-.015 then
                state.checkHeight,state.stalled=height,0
            end
            state.stalled=state.stalled+math.min(dt,100)
            if state.stalled>950 then release(state); return 0,0,0 end
        else state.checkHeight=nil end
        -- The capsule transform can lag behind the last move. Never chase
        -- that residual error while standing still, including at the top.
        if math.abs(axis)<=.1 or (axis>0 and height>=2.238) then return 0,0,0 end
        -- Keep the rail slope as feed-forward motion. Ease only the lateral
        -- error and the final approach to the top, without reversing input.
        local gain=math.min(.25,elapsed/120)
        local dy=axis*step
        if dy>0 then dy=math.min(dy,(2.24-height)*gain) end
        if drift>.10^2 then dy=0 end
        if drift<.002^2 then gain=0 end
        local dx,dz=(lineX-px)*gain-a.nx*dy*slope,(lineZ-pz)*gain-a.nz*dy*slope
        return clamp(dx,-step,step),dy,clamp(dz,-step,step)
    end
    C.active=state
    replace(state,p.mover,"updateDeltas",deltas)
    for _,name in ipairs({"requestToEnterVehicle","requestToEnterVehicleAsPassenger"}) do
        local original=p[name]
        replace(state,p,name,function(...)
            if C.active==state then return false end
            if original then return original(...) end
        end)
    end
    return true
end
