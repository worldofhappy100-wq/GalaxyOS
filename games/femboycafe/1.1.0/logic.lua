local Cafe = {}
Cafe.pantry = { "tea", "beans", "milk", "flour", "sugar" }
Cafe.recipes = {
    { key="tea", drink=true, price=5, needs={{"tea",1}} },
    { key="coffee", drink=true, price=6, needs={{"beans",1},{"milk",1}} },
    { key="cookie", price=4, needs={{"flour",1},{"sugar",1}} },
    { key="cake", price=8, needs={{"flour",2},{"milk",1},{"sugar",1}} },
    { key="croissant", price=7, needs={{"flour",2},{"milk",1}} },
    { key="donut", price=7, needs={{"flour",1},{"sugar",2}} },
    { key="bubble", drink=true, price=9, needs={{"tea",1},{"milk",1},{"sugar",2}} },
    { key="icecream", price=8, needs={{"milk",2},{"sugar",1}} },
}
Cafe.furniture = { "chairs", "counter", "garland", "garden" }
Cafe.outfits = { "apron", "cardigan", "bow", "hoodie" }
Cafe.guests = { "Milo", "Ren", "Jules", "Ari" }
Cafe.staff = { "Nico", "Sora", "Lex" }

function Cafe.new()
    return {
        version=2, day=1, cash=20, stock={tea=6,beans=4,milk=4,flour=5,sugar=7},
        menu=3, orders={}, prepared=0, served=0, rep=0, revenue=0, spent=0,
        furniture=0, staff=0, wardrobe=1, outfit=1, visitors=0, paidToday=0, nextId=1,
        event="firstDay",
    }
end

local function count(value, fallback, min, max)
    if type(value) ~= "number" or value ~= value then return fallback end
    return math.min(max or 999999999, math.max(min or 0, math.floor(value)))
end

-- Accept both the original scalar pantry and saved tickets from the current model.
function Cafe.restore(source)
    if type(source) ~= "table" or type(source.day) ~= "number" or type(source.cash) ~= "number" then return end
    local state = Cafe.new()
    for _, key in ipairs({ "cash", "prepared", "served", "rep", "revenue", "spent", "visitors", "paidToday" }) do
        state[key] = count(source[key], state[key])
    end
    state.day = count(source.day, 1, 1)
    state.menu = count(source.menu, state.menu, 1, #Cafe.recipes)
    state.furniture = count(source.furniture, 0, 0, #Cafe.furniture)
    state.staff = count(source.staff, 0, 0, #Cafe.staff)
    state.wardrobe = count(source.wardrobe, 1, 1, #Cafe.outfits)
    state.outfit = count(source.outfit, 1, 1, state.wardrobe)
    local events = { firstDay=true, quiet=true, gift=true, tips=true, reviews=true }
    if events[source.event] then state.event=source.event elseif state.day>1 then state.event="quiet" end
    for _, ingredient in ipairs(Cafe.pantry) do
        local stock = type(source.stock) == "table" and source.stock[ingredient] or source.stock
        state.stock[ingredient] = count(stock, state.stock[ingredient], 0, 999)
    end
    local used = {}
    for _, order in ipairs(type(source.orders)=="table" and source.orders or {}) do
        if #state.orders >= 4 then break end
        if type(order) == "table" then
            local items = {}
            local old = Cafe.recipes[order.item]
            if old then
                items[1] = {recipe=order.item, done=order.ready==true}
            else
                for _, item in ipairs(type(order.items)=="table" and order.items or {}) do
                    if #items>=2 then break end
                    if type(item)=="table" and type(item.recipe)=="number" and Cafe.recipes[item.recipe] then
                        items[#items+1] = {recipe=item.recipe,done=item.done==true}
                    end
                end
            end
            if #items>0 then
                local id = count(order.id,state.nextId,1)
                while used[id] do id=id+1 end
                used[id]=true
                state.nextId=math.max(id+1,state.nextId)
                local ready=true
                for _,item in ipairs(items) do ready=ready and item.done end
                local stage = "waiting"
                if ready then stage=order.stage=="served" and "served" or "ready"
                elseif order.stage=="preparing" and items[order.cooking] and not items[order.cooking].done then
                    stage="preparing"
                elseif order.stage=="accepted" or order.stage=="ready" or order.stage=="preparing" then stage="accepted" end
                state.orders[#state.orders+1]={id=id,guest=count(order.guest,(id-1)%#Cafe.guests+1,1,#Cafe.guests),
                    items=items,stage=stage,cooking=stage=="preparing" and order.cooking or nil}
            end
        end
    end
    state.nextId=math.max(state.nextId,count(source.nextId,state.nextId,1))
    state.visitors=math.max(state.visitors,#state.orders,state.paidToday)
    return state
end

function Cafe.ticket(state, id)
    for index,order in ipairs(state.orders) do if order.id==id then return order,index end end
end

function Cafe.invite(state, lesson, rng)
    if #state.orders>=4 then return nil,"fullTables" end
    if state.visitors>=5+state.staff then return nil,"allGuests" end
    rng=rng or math.random
    local recipes
    if lesson then recipes={1,3}
    else
        local first=rng(state.menu)
        recipes={first}
        if state.menu>=3 and (state.visitors%3==0 or rng(3)==1) then
            -- A two-item ticket pairs a drink with a bakery item.
            local drink=Cafe.recipes[first].drink
            local other={}
            for index=1,state.menu do
                if not not Cafe.recipes[index].drink ~= not not drink then other[#other+1]=index end
            end
            if #other>0 then recipes[2]=other[rng(#other)] end
        end
    end
    local id = state.nextId
    local items={}
    for i,recipe in ipairs(recipes) do items[i]={recipe=recipe,done=false} end
    state.orders[#state.orders+1]={id=id,guest=(id-1)%#Cafe.guests+1,stage="waiting",items=items}
    state.nextId,state.visitors=id+1,state.visitors+1
    return id
end

function Cafe.accept(state,id)
    local order=Cafe.ticket(state,id)
    if not order or order.stage~="waiting" then return nil,"needWaiting" end
    order.stage="accepted"
    return true
end

function Cafe.hasIngredients(state,recipe)
    for _,need in ipairs(recipe.needs) do
        if state.stock[need[1]]<need[2] then return false,need[1] end
    end
    return true
end

function Cafe.prepare(state,id,index)
    local order=Cafe.ticket(state,id)
    if not order or order.stage=="waiting" then return nil,"needAccept" end
    if order.stage=="preparing" then return nil,"alreadyCooking" end
    local item=order.items[index]
    if order.stage~="accepted" or not item or item.done then return nil,"needUncooked" end
    local recipe=Cafe.recipes[item.recipe]
    local enough,missing=Cafe.hasIngredients(state,recipe)
    if not enough then return nil,"missing",missing end
    for _,need in ipairs(recipe.needs) do state.stock[need[1]]=state.stock[need[1]]-need[2] end
    order.stage,order.cooking="preparing",index
    return true
end

function Cafe.finish(state,id)
    local order=Cafe.ticket(state,id)
    if not order or order.stage~="preparing" then return nil,"noCooking" end
    order.items[order.cooking].done=true
    order.cooking=nil
    state.prepared=state.prepared+1
    order.stage="ready"
    for _,item in ipairs(order.items) do if not item.done then order.stage="accepted"; break end end
    return true
end

function Cafe.serve(state,id)
    local order=Cafe.ticket(state,id)
    if not order or order.stage~="ready" then return nil,"needReady" end
    order.stage="served"
    return true
end

function Cafe.pay(state,id)
    local order,index=Cafe.ticket(state,id)
    if not order or order.stage~="served" then return nil,"needServe" end
    local payment=state.furniture
    for _,item in ipairs(order.items) do payment=payment+Cafe.recipes[item.recipe].price end
    table.remove(state.orders,index)
    state.cash,state.revenue=state.cash+payment,state.revenue+payment
    state.served,state.paidToday=state.served+1,state.paidToday+1
    state.rep=state.rep+1+state.furniture
    return payment
end

function Cafe.offer(state,kind)
    if kind=="bundle" then return 7,3 end
    for _,name in ipairs(Cafe.pantry) do if name==kind then return 3,4 end end
    if kind=="menu" and state.menu<#Cafe.recipes then return 8+state.menu*2,1,Cafe.recipes[state.menu+1].key end
    if kind=="furniture" and state.furniture<#Cafe.furniture then return 12+state.furniture*5,1,Cafe.furniture[state.furniture+1] end
    if kind=="staff" and state.staff<#Cafe.staff then return 18+state.staff*8,1,Cafe.staff[state.staff+1] end
    if kind=="wardrobe" and state.wardrobe<#Cafe.outfits then return 9+state.wardrobe*3,1,Cafe.outfits[state.wardrobe+1] end
end

function Cafe.buy(state,kind)
    local price,quantity=Cafe.offer(state,kind)
    if not price then return nil,"soldOut" end
    if state.cash<price then return nil,"needCash" end
    if kind=="bundle" then
        local room=false
        for _,name in ipairs(Cafe.pantry) do room=room or state.stock[name]<999 end
        if not room then return nil,"pantryFull" end
        for _,name in ipairs(Cafe.pantry) do state.stock[name]=math.min(999,state.stock[name]+quantity) end
    elseif state.stock[kind] then
        if state.stock[kind]>=999 then return nil,"pantryFull" end
        state.stock[kind]=math.min(999,state.stock[kind]+quantity)
    else state[kind]=state[kind]+quantity end
    state.cash,state.spent=state.cash-price,state.spent+price
    return quantity
end

function Cafe.wear(state,index)
    if not Cafe.outfits[index] or index>state.wardrobe then return nil,"outfitLocked" end
    state.outfit=index
    return true
end

function Cafe.canEnd(state)
    if #state.orders>0 then return nil,"ordersPending" end
    if state.paidToday==0 then return nil,"serveToday" end
    return true
end

function Cafe.nextDay(state,rng)
    local allowed,why=Cafe.canEnd(state)
    if not allowed then return nil,why end
    local served=state.paidToday
    state.day,state.visitors,state.paidToday=state.day+1,0,0
    state.event="quiet"
    -- Gifts are earned once per completed day and only after two paid tickets.
    if served>=2 then
        local event=(rng or math.random)(4)
        if event==2 then state.stock.tea=math.min(999,state.stock.tea+3); state.event="gift"
        elseif event==3 then state.cash=state.cash+5; state.event="tips"
        elseif event==4 then state.rep=state.rep+2; state.event="reviews" end
    end
    return true
end

return Cafe
