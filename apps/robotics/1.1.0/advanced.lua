local A={}
local kinds={
    geoscanner={name="Geo Scanner",method="scan"},
    environmentdetector={name="Environment Detector",method="getDimension"},
    playerdetector={name="Player Detector"}, inventorymanager={name="Inventory Manager"},
    blockreader={name="Block Reader"}, mebridge={name="ME Bridge"}, rsbridge={name="RS Bridge"},
}
local function classify(kind)
    return type(kind)=="string" and kinds[kind:lower():gsub("_","")] or nil
end

function A.isDevice(kind) return classify(kind)~=nil end

function A.detect(enabled,api)
    local result={}
    if not enabled or not api then return result end
    for _,side in ipairs(api.getNames()) do
        local ok,kind=pcall(api.getType,side)
        local entry=ok and classify(kind)
        if entry then
            local wrapped,device=pcall(api.wrap,side)
            local state=not wrapped or not device and "Unavailable"
            if wrapped and device then
                state=entry.method and type(device[entry.method])=="function" and "Available" or "Unsupported version"
            end
            result[#result+1]={side=side,name=entry.name,method=entry.method,device=device,
                state=state==true and "Unavailable" or state}
        end
    end
    return result
end

function A.find(enabled,api,method)
    for _,item in ipairs(A.detect(enabled,api)) do
        if item.method==method and item.state=="Available" then return item.device end
    end
end

function A.scan(device,radius)
    if not device then return nil,"Geo Scanner unavailable" end
    radius=math.max(1,math.min(4,math.floor(radius or 3)))
    local ok,data,reason=pcall(device.scan,radius)
    if not ok or type(data)~="table" then return nil,tostring(reason or data or "Scan failed") end
    local result={}
    for _,cell in ipairs(data) do
        if #result>=729 then break end
        if type(cell)=="table" and type(cell.name)=="string" and #cell.name<=90 then
            local x,y,z=cell.x,cell.y,cell.z
            if type(x)=="number" and type(y)=="number" and type(z)=="number"
                and x%1==0 and y%1==0 and z%1==0
                and math.max(math.abs(x),math.abs(y),math.abs(z))<=radius then
                result[#result+1]={x,y,z,cell.name}
            end
        end
    end
    return result
end

return A
