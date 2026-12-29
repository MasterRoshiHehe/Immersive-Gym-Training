-- Gym training: every exercise only trains its own muscles.
--
-- plugins\gym_training.asi hears of each exercise the game's gyms report. This script knows which muscles an
-- exercise trains and adds up what each got. vi_body.asi reads those totals from scripts\.data\gym_training.json, lets
-- the groups grow and fade with the game's days, and shapes the body. gym_training.asi also tells this script where they are.
-- Climbing and fighting are watched here too and add a tiny bit, together with what other mods send as "training.small".
-- GPL-3.0.

-- What one good set adds to a muscle with a share of 1. vi_body.asi turns that into muscle: up to the game's level 4 (in
-- shape, 40 % of the way) each workout goes mostly to what was trained since the last one, and past it 20 sets with a
-- share of 1 take a muscle from in shape to full.
local SET = 0.05
local REST = 20.0 -- seconds before the next exercise counts
local FADE_DAYS = 30 -- game days from full back to in shape for a muscle nobody trains
-- In the order vi_body has them. WAS: the group of version 0.3 a muscle was part of, it starts from that one's total.
local GROUPS = { "thighs", "butt", "calves", "chest", "shoulders", "biceps", "triceps", "forearms", "back", "neck", "abs", "obliques" }
local WAS = { "legs", "legs", "legs", "chest", "chest", "arms", "arms", "arms", "back", "back", "waist", "waist" }
local WHO = { [0x072B3FF4] = "jason", [0xD058819F] = "lucia" }

-- Share of each muscle, from the studies in muscle-research.md. The first name is the game's own; the ones marked * and the
-- other names are guesses at how it would spell them, a wrong one never comes in and does no harm.
-- Cardio also takes off weight that came on past the game's own levels.
local EXERCISES: { any } = {
    { "Squat", { "squat", "squats", "squatrack" }, { thighs = 1, butt = 0.9, calves = 0.2, back = 0.3, abs = 0.3, obliques = 0.3 } },
    { "Leg Press", { "legpress" }, { thighs = 1, butt = 0.9, calves = 0.4 } },
    { "Leg Extension", { "legextension" }, { thighs = 0.7 } },
    { "Deadlift", { "deadlift", "deadlifts" }, { thighs = 0.8, butt = 1, forearms = 0.5, back = 0.7, neck = 0.5, abs = 0.3, obliques = 0.4 } },
    { "Kettlebell", { "kettlebell", "kettlebells", "kettlebellswing" }, { thighs = 0.5, butt = 0.7, shoulders = 0.1, forearms = 0.3, back = 0.4, abs = 0.5, obliques = 0.4 } },
    { "Bench Press", { "benchpress", "bench", "chestpress" }, { chest = 1, shoulders = 0.4, triceps = 0.6 } },
    { "Chest Fly", { "chestfly" }, { chest = 0.8, shoulders = 0.3, biceps = 0.1 } },
    { "Shoulder Press", { "dumbbellshoulderpress", "shoulderpress" }, { chest = 0.1, shoulders = 1, triceps = 0.5, neck = 0.3, abs = 0.2, obliques = 0.2 } },
    { "Dips", { "dips", "dip" }, { chest = 0.7, shoulders = 0.4, triceps = 1, back = 0.1 } },
    { "Curls", { "dumbbellcurls", "bicepcurl", "curl", "curls" }, { biceps = 1, forearms = 0.5 } },
    { "Lat Pulldown", { "latpulldown" }, { shoulders = 0.2, biceps = 0.6, forearms = 0.3, back = 1, neck = 0.2 } },
    { "Pull-Up", { "pullup", "pullups", "chinup" }, { shoulders = 0.2, biceps = 0.6, forearms = 0.4, back = 1, neck = 0.2, abs = 0.3, obliques = 0.3 } },
    { "Bike", { "bike", "exercisebike", "stationarybike", "cycle", "spinbike" }, { thighs = 0.3, butt = 0.1, calves = 0.2, abs = 0.2, obliques = 0.2 }, cardio = true },
    { "Treadmill", { "treadmill" }, { thighs = 0.3, butt = 0.1, calves = 0.5, abs = 0.2, obliques = 0.2 }, cardio = true },
    { "Sit-Ups", { "situp", "situps", "crunch", "crunches" }, { thighs = 0.1, abs = 1, obliques = 0.4 }, guess = true }, -- *
    { "Tyre Flip", { "tireflip", "tyreflip" }, { thighs = 0.8, butt = 0.8, calves = 0.2, chest = 0.2, shoulders = 0.3, biceps = 0.3, forearms = 0.4, back = 0.7, neck = 0.3, abs = 0.4, obliques = 0.5 }, guess = true }, -- *
    { "Punching Bag", { "punchingbag", "punchbag", "heavybag", "speedbag", "boxing" }, { calves = 0.1, shoulders = 0.3, triceps = 0.2, back = 0.1, abs = 0.2, obliques = 0.4 }, guess = true }, -- *
}

-- Tiny gains, in shares of one gym set. MOST_A_DAY is for everything outside the gym together, per game day and lead: doing
-- more kinds of it does not add up to more. Past CEILING only the gym adds, and what the gym built past it fades as usual.
local MOST_A_DAY = { thighs = 0.1, butt = 0.08, calves = 0.1, chest = 0.05, shoulders = 0.1, biceps = 0.05, triceps = 0.08, forearms = 0.05, back = 0.08, abs = 0.05, obliques = 0.05 }
local CEILING = 0.45
local IN_SHAPE = 0.4 -- vi_body's own: past it a gain of 1 is worth 1 - IN_SHAPE
local PART = 0.25 -- of the day's most: less than that waits, so one jump over a fence does not stop a muscle from fading
-- What `per` of it is worth: metres up a wall or fence, metres up a ladder, blows that hurt somebody.
local SMALL = {
    wall = { per = 60, share = { thighs = 0.02, chest = 0.02, shoulders = 0.04, biceps = 0.05, triceps = 0.03, forearms = 0.05, back = 0.08, abs = 0.03, obliques = 0.02 } },
    ladder = { per = 120, share = { thighs = 0.05, butt = 0.03, calves = 0.03, biceps = 0.02, forearms = 0.04, back = 0.03 } },
    blow = { per = 60, share = { thighs = 0.02, calves = 0.02, chest = 0.03, shoulders = 0.05, biceps = 0.03, triceps = 0.04, forearms = 0.02, back = 0.02, abs = 0.03, obliques = 0.04 } },
}

local function log(text: string)
    vise.log("gym training: " .. text)
end

local function joaat(text: string): number
    local h = 0
    for i = 1, #text do
        h = bit32.band(h + string.byte(text, i), 0xFFFFFFFF)
        h = bit32.band(h + bit32.lshift(h, 10), 0xFFFFFFFF)
        h = bit32.bxor(h, bit32.rshift(h, 6))
    end
    h = bit32.band(h + bit32.lshift(h, 3), 0xFFFFFFFF)
    h = bit32.bxor(h, bit32.rshift(h, 11))
    return bit32.band(h + bit32.lshift(h, 15), 0xFFFFFFFF)
end

local known = {}
for _, e in EXERCISES do
    for _, name in e[2] do
        known[string.format("%08x", joaat(name))] = { name = name, share = e[3], cardio = e.cardio }
    end
end

local function stored(key: string, default: number): number
    local ok, v = pcall(vise.storage.get, key)
    return if ok and type(v) == "number" and v >= 0 and v < math.huge then v else default
end
local function store(key: string, value: any)
    local ok, why = pcall(vise.storage.set, key, value)
    if not ok then
        log("not saved: " .. tostring(why))
    end
end

local totals = {}
for _, lead in WHO do
    local start = {}
    for i, group in GROUPS do
        start[lead .. "_" .. group] = stored(lead .. "_" .. group, stored(lead .. "_" .. WAS[i], 0))
    end
    start[lead .. "_cardio"] = stored(lead .. "_cardio", 0)
    for key, total in start do
        totals[key] = total
        store(key, total) -- vi_body starts from these
    end
end
store("fade_days", stored("fade_days", FADE_DAYS))
if vise.storage.get("on") == nil then
    store("on", true)
end

local clock, last = 0.0, -math.huge
local who: string? = nil

local function add(key: string, amount: number)
    totals[key] += amount
    store(key, totals[key])
end

vise.events.on("gym_training.exercise", function(w)
    if type(w) ~= "table" then
        return
    end
    local e = known[tostring(w.exercise)]
    if not w.finished then
        log(string.format("started %s (gym %s)", if e then e.name else tostring(w.exercise), tostring(w.gym)))
        return
    end
    if not e then
        -- vi_body gives a workout it cannot place to all groups.
        log(string.format("exercise %s (gym %s) is not known yet", tostring(w.exercise), tostring(w.gym)))
        return
    end
    if not w.good or not who or clock - last < REST or vise.storage.get("on") == false then
        log(string.format("%s does not count (%s)", e.name, if not w.good then "not done well enough" else "too soon, switched off or nobody to train"))
        return
    end
    last = clock
    local trained = {}
    for _, group in GROUPS do
        local share = e.share[group]
        if share then
            add(who .. "_" .. group, share * SET)
            table.insert(trained, string.format("%s %.1f", group, share))
        end
    end
    if e.cardio then
        add(who .. "_cardio", SET)
    end
    log(string.format("%s: %s trains %s", who, e.name, table.concat(trained, ", ")))
end)

-- Where the groups of each lead are: { on, shown = {12}, trained = {12} }, in the order of GROUPS, 0 to 1. For the menu page.
local levels = {}

local function call(name: string, sig: string, ...: any): any
    local ok, v = pcall(vise.native.call, name, sig, ...)
    return if ok then v else nil
end

-- The game's day as a running number, nil while there is no clock.
local function today(): number?
    local y, m, d = call("CLOCK::GET_CLOCK_YEAR", "->i32"), call("CLOCK::GET_CLOCK_MONTH", "->i32"), call("CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32")
    if type(y) ~= "number" or type(m) ~= "number" or type(d) ~= "number" or y < 1970 or m < 0 or m > 11 or d < 1 or d > 31 then
        return nil
    end
    return (y * 12 + m) * 31 + d
end

-- A new game day, or another game. An older save of the last days keeps what was used up.
local function is_new(day: number, before: number): boolean
    return day > before or day < before - 7
end

-- Tiny gains of a lead: up to the day's most, banked until they make a part of it, and never past the ceiling.
local function small(lead: string, source: string, muscles: { [string]: any })
    local day = today()
    if not day or vise.storage.get("on") == false then
        return
    end
    if is_new(day, stored(lead .. "_day", 0)) then
        store(lead .. "_day", day)
        for group in MOST_A_DAY do
            store(lead .. "_today_" .. group, 0)
        end
    end
    local l = levels[lead]
    local known_levels = l and l.on and type(l.trained) == "table" and #l.trained == #GROUPS
    local paid = {}
    for i, group in GROUPS do
        local most, amount = MOST_A_DAY[group], muscles[group]
        if most and type(amount) == "number" and amount > 0 and amount < math.huge then
            local used, bank = stored(lead .. "_today_" .. group, 0), stored(lead .. "_bank_" .. group, 0)
            local got = math.min(amount, most - used)
            local room = if known_levels then CEILING - l.trained[i] else 1
            if got > 0 and room > 0.0005 then
                store(lead .. "_today_" .. group, used + got)
                bank = math.min(bank + got, most)
                if known_levels and bank >= most * PART - 1e-9 then
                    -- Below in shape a gain only says where the next workout goes.
                    add(lead .. "_" .. group, if l.trained[i] < IN_SHAPE then bank * SET else math.min(bank * SET, room / (1 - IN_SHAPE)))
                    table.insert(paid, string.format("%s %.3f", group, bank))
                    bank = 0
                end
                store(lead .. "_bank_" .. group, bank)
            end
        end
    end
    if #paid > 0 then
        log(string.format("%s: a little from %s: %s", lead, source, table.concat(paid, ", ")))
    end
end

-- Other mods: { source = "skate", who = "lucia", muscles = { thighs = 0.0024, ... }, cardio = false }, in shares of one gym set.
-- cardio: a whole cardio workout, once a day at most.
vise.events.on("training.small", function(w)
    if type(w) ~= "table" or (w.who ~= "lucia" and w.who ~= "jason") then
        return
    end
    if type(w.muscles) == "table" then
        small(w.who, tostring(w.source), w.muscles)
    end
    local day = today()
    if w.cardio == true and day and vise.storage.get("on") ~= false and is_new(day, stored(w.who .. "_cardio_day", 0)) then
        store(w.who .. "_cardio_day", day)
        add(w.who .. "_cardio", SET)
        log(string.format("%s: %s counts as cardio", w.who, tostring(w.source)))
    end
end)

-- Climbing and fighting, looked at ten times a second. What was done goes on every ten seconds.
local LOOK, SEND = 0.1, 10.0
local UNARMED = { [0] = true, [0x5595784F] = true, [0xA2719263] = true }
local did = { wall = 0, ladder = 0, blow = 0 }
local lines = 0 -- in the log, for the first ones of a session
local next_look, next_send = 0.0, SEND
local climb: { kind: string, from: number, top: number }? = nil
local foe: { h: string, health: number, seen: number }? = nil
local struck, blow_at = -math.huge, -math.huge

local function note(text: string)
    if lines < 30 then
        lines += 1
        log(text)
    end
end

local function send()
    for kind, amount in did do
        if amount > 0 and who then
            local muscles = {}
            for group, share in SMALL[kind].share do
                muscles[group] = share * amount / SMALL[kind].per
            end
            small(who, if kind == "blow" then "fighting" else "climbing", muscles)
        end
        did[kind] = 0
    end
end

local function look_climb(me: string)
    local kind = if call("PED::_IS_PED_CLIMBING_LADDER", "h->b", me) == true then "ladder"
        elseif call("PED::IS_PED_CLIMBING", "h->b", me) == true or call("PED::IS_PED_VAULTING", "h->b", me) == true then "wall"
        else nil
    local c = climb
    if c and c.kind ~= kind then
        note(string.format("climbed %.1f m (%s)", c.top - c.from, c.kind))
        climb, c = nil, nil
    end
    if not kind then
        return
    end
    local ok, _, _, z = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", me, true)
    if not ok or type(z) ~= "number" then
        return
    end
    if not c then
        climb = { kind = kind, from = z, top = z }
    elseif z > c.top then
        -- Only new height counts. More than this at once is no climbing.
        if z - c.top < 2 then
            did[kind] += z - c.top
        else
            c.from += z - c.top
        end
        c.top = z
    end
end

local function look_fight(me: string)
    -- The numbers ask for any kind of move; both spellings are in use by mods that work.
    local move = call("PED::IS_PED_PERFORMING_MELEE_ACTION", "h,i32,u32->b", me, 0, 0) == true
        or call("PED::IS_PED_PERFORMING_MELEE_ACTION", "h,i32,u32->b", me, -1, 0) == true
    if move then
        struck = clock
    end
    if not move and call("PED::IS_PED_IN_MELEE_COMBAT", "h->b", me) ~= true and clock - struck > 1 then
        foe = nil
        return
    end
    local h = call("PED::GET_MELEE_TARGET_FOR_PED", "h->h", me)
    if type(h) == "string" and vise.native.handle_valid(h) and not (foe and foe.h == h) then
        local health = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", h)
        foe = if type(health) == "number" and call("ENTITY::IS_ENTITY_DEAD", "h->b", h) ~= true then { h = h, health = health, seen = clock } else nil
        return
    end
    local f = foe
    if not f then
        return
    end
    -- The one who falls is no target any more, the last blow still counts.
    if h == f.h then
        f.seen = clock
    end
    local health = if vise.native.handle_valid(f.h) then call("ENTITY::GET_ENTITY_HEALTH", "h->i32", f.h) else nil
    if type(health) ~= "number" or clock - f.seen > 1 then
        foe = nil
        return
    end
    if health < f.health and clock - blow_at >= 0.35 then
        local weapon = call("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", me)
        local hers = clock - struck < 1 or call("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", f.h, me, true, true) == true
        if hers and type(weapon) == "number" and (UNARMED[weapon] or call("WEAPON::IS_WEAPON_MELEE_WEAPON", "u32->b", weapon) == true) then
            blow_at = clock
            did.blow += 1
            note(string.format("blow landed: %d -> %d, weapon %08x, move seen %s", f.health, health, weapon, tostring(clock - struck < 1)))
        end
    end
    f.health = health
    if call("ENTITY::IS_ENTITY_DEAD", "h->b", f.h) == true then
        foe = nil
    end
end

local function look()
    if clock < next_look or not who then
        return
    end
    next_look = clock + LOOK
    local me = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(me) ~= "string" or not vise.native.handle_valid(me) then
        climb, foe = nil, nil
        return
    end
    look_climb(me)
    look_fight(me)
    if clock >= next_send then
        next_send = clock + SEND
        send()
    end
end

-- The page in RaceMenu. Without RaceMenu (or an older one without add-on pages) everything else works all the same.
local NAMES = { neck = "Neck and Traps" }
-- "Most: Squat, Leg Press. Also: Deadlift.", the best first, without the ones the game has not shown yet.
local function hint(group: string): string
    local best = {}
    for i, e in EXERCISES do
        if e[3][group] and not e.guess then
            table.insert(best, { name = e[1], share = e[3][group], i = i })
        end
    end
    table.sort(best, function(a, b)
        return if a.share == b.share then a.i < b.i else a.share > b.share
    end)
    local most, also = {}, {}
    for _, e in best do
        table.insert(if e.share == best[1].share then most else also, e.name)
    end
    return "Most: " .. table.concat(most, ", ") .. "." .. (if #also > 0 then " Also: " .. table.concat(also, ", ") .. "." else "")
end
local has_menu, RaceMenu = pcall(function(): any
    return require("racemenu")
end)
has_menu = has_menu and type(RaceMenu) == "table" and type(RaceMenu.page) == "function"
local bars = {}
local shown_lead = "lucia"

local function draw()
    local l = levels[shown_lead]
    for i, group in GROUPS do
        local bar = bars[group]
        if bar then
            if l and l.on and type(l.shown) == "table" and type(l.trained) == "table" and #l.shown == #GROUPS and #l.trained == #GROUPS then
                local now, trained = l.shown[i], l.trained[i]
                local text = string.format("%.0f %%", now * 100)
                if math.abs(trained - now) >= 0.01 then
                    text ..= string.format(", on the way to %.0f %%", trained * 100)
                end
                bar:set(now, text)
            else
                bar:set(0, "-")
            end
        end
    end
end

local function fade_text(days: number): string?
    return if days == 0 then "Never" else nil
end

local function build()
    local page = RaceMenu.page({
        mod = "gym_training", page = "main", title = "Gym Training", into = "Workout",
        note = "40 % is in shape, the most the game's own levels give. At level 4 of 4 each exercise sculpts its own muscles. Treadmill and bike also take off extra weight. The body follows over days, mostly after sleep. Climbing, fighting and skating add a tiny bit, up to 45 %.",
    })
    page:group("Trained in the gym")
    for _, group in GROUPS do
        bars[group] = page:bar(group, { name = NAMES[group] or string.upper(group:sub(1, 1)) .. group:sub(2), hint = hint(group), min = 0, max = 1, value = 0, text = "-" })
    end
    page:group("Gym training")
    page:switch("on", {
        name = "Train Muscles Separately", base = true, value = vise.storage.get("on") ~= false,
        hint = "Off: the whole body follows the strength level, up to in shape. What was trained is kept.",
    }, function(value)
        store("on", value == true)
    end)
    local days = stored("fade_days", FADE_DAYS)
    local row: any
    row = page:slider("fade_days", {
        name = "Untrained Muscles Fade in", min = 0, max = 120, step = 5, base = FADE_DAYS, value = days, text = fade_text(days),
        decimals = 0, unit = " days", hint = "Game days from full back to in shape, after 3 days of rest. 0: they never fade.",
    }, function(value)
        local v = math.clamp(math.round(value), 0, 120)
        store("fade_days", v)
        if v == 0 then
            row:set(0, fade_text(0))
        end
    end)
    page:show()
    RaceMenu.on("opened", function(menu)
        shown_lead = string.lower(tostring(menu.lead))
        draw()
        vise.events.emit("gym_training.ask")
    end)
end
if has_menu then
    local ok, why = pcall(build)
    if not ok then
        log("no page in RaceMenu: " .. tostring(why))
    end
else
    log("RaceMenu with add-on pages is not here, so there is no menu page")
end

vise.events.on("gym_training.levels", function(l)
    if type(l) == "table" and type(l.lead) == "string" then
        levels[l.lead] = l
        draw()
    end
end)
vise.events.emit("gym_training.ask")

vise.on_tick(function(dt)
    clock += dt
    if vise.native.available() then
        local ok, hash = pcall(vise.native.call, "PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
        local now = ok and WHO[hash] or nil
        if now ~= who then
            send() -- still for the one who did it
            who, climb, foe = now, nil, nil
        end
        look()
    end
end)
log("ready")
