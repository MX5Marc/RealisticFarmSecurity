local function inspect()
    for _,kind in ipairs({"lamp","drill","ladder","meter","camera","alarm","padlock","remote"}) do
        local file=loadI3DFile(TOOLS.."models/"..kind..".i3d",false,false,false)
        assert(file and file~=0 and getNumOfChildren(file)==1,kind)
        link(getRootNode(),file)
        local root=getChildAt(file,0)
        for i,name in ipairs({"graphics","handNode","firstPersonNode"}) do assert(getName(getChildAt(root,i-1))==name,name) end
        local g=getChildAt(root,0)
        local lo,hi={99,99,99},{-99,-99,-99}
        local count=0
        for i=0,getNumOfChildren(g)-1 do
            local o=getChildAt(g,i)
            if getHasClassId(o,ClassIds.SHAPE) then
                local n,v=getShapeVertexPositions(o)
                assert(n>0 and getShapeVertexTexCoords(o,0)==n)
                count=count+n
                for j=1,#v do
                    local k=(j-1)%3+1
                    lo[k]=math.min(lo[k],v[j])
                    hi[k]=math.max(hi[k],v[j])
                end
            end
        end
        local size={hi[1]-lo[1],hi[2]-lo[2],hi[3]-lo[3]}
        if kind=="alarm" then
            assert(size[2]>.26 and not getVisibility(getChild(g,"ledOn")))
        elseif kind=="camera" then
            assert(size[3]>.25 and math.abs(lo[3])<.001)
        elseif kind=="remote" or kind=="padlock" then
            assert(size[1]>.07 and size[2]>.14 and size[2]<.20)
        elseif kind=="lamp" then
            assert(math.abs(size[1]-.272)<.003 and math.abs(lo[3])<.001)
            assert(not getVisibility(getChild(g,"beam")) and not getVisibility(getChild(g,"ledOn")))
            local _,dy,dz=localDirectionToWorld(getChild(g,"beam"),0,0,-1)
            assert(dy<-.2 and dz>.8,"beam must point out and down")
            local function checkBeam(graphics,key)
                local lamp=getChild(graphics,"beam")
                local shadow,res=getLightCastingShadowMap(lamp)
                local _,y,z=localDirectionToWorld(lamp,0,0,-1)
                setXMLString(report,"audit."..key.."#shadow",tostring(shadow))
                setXMLString(report,"audit."..key.."#resolution",tostring(res))
                setXMLString(report,"audit."..key.."#directionYZ",string.format("%.5f %.5f",y,z))
                assert(shadow and res==512 and y<-.2 and z>.8,"bad shadow or aim on "..key)
            end
            checkBeam(g,'source')
            local inst=clone(g,false,false,false)
            link(getRootNode(),inst)
            setDirection(inst,0,0,1,0,1,0)
            setVisibility(inst,true)
            setVisibility(getChild(inst,'beam'),true)
            checkBeam(inst,'installedClone')
            delete(inst)
        elseif kind=="meter" then
            assert(math.abs(size[1]-.227)<.004 and math.abs(size[2]-.3335)<.005 and math.abs(lo[3])<.002,"meter envelope")
            for i=1,7 do
                for j=1,7 do
                    local segment=getChild(g,"seg"..i..j)
                    assert(segment and segment~=0 and not getVisibility(segment),"LCD segment")
                end
            end
        elseif kind=="ladder" then assert(math.abs(size[2]-3.4)<.005 and math.abs(lo[2])<.001)
        else assert(math.abs(size[3]-.26)<.005) end
        setXMLString(report,"audit."..kind.."#measured",string.format("%.4f %.4f %.4f m, %d vertices",size[1],size[2],size[3],count))
        delete(file)
    end
end
report=createXMLFile("rfsMeasurements",OUT.."measurements.xml","audit")
local ok,msg=pcall(inspect)
setXMLString(report,"audit#result",ok and "PASS" or tostring(msg))
saveXMLFile(report)
delete(report)

