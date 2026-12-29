local T = require("vise_test")
T.test("lead", function() T.fake("PLAYER::_GET_PLAYER_CHARACTER_HASH", "u32", 0xD058819F) end)

local function report(b: string, finished: boolean, good: boolean)
    vise.events.emit("gym_training.exercise", { finished = finished, gym = "8af1c0b8", exercise = b, score = 1, good = good })
end
local function saved()
    T.wait(1000)
    return (T.storage_read("gym_training"))
end
-- The hashes stood in the logs of real play sessions.
local SEEN = {
    ae295a5d = { thighs = 1, butt = 0.9, calves = 0.2, back = 0.3, abs = 0.3, obliques = 0.3 },
    ["51a13309"] = { thighs = 1, butt = 0.9, calves = 0.4 },
    ["83713c1a"] = { thighs = 0.7 },
    afc64135 = { thighs = 0.8, butt = 1, forearms = 0.5, back = 0.7, neck = 0.5, abs = 0.3, obliques = 0.4 },
    ["30b86c1c"] = { thighs = 0.5, butt = 0.7, shoulders = 0.1, forearms = 0.3, back = 0.4, abs = 0.5, obliques = 0.4 },
    f1e57a28 = { chest = 1, shoulders = 0.4, triceps = 0.6 },
    ["7fb3ca87"] = { chest = 0.8, shoulders = 0.3, biceps = 0.1 },
    ["376e79da"] = { chest = 0.1, shoulders = 1, triceps = 0.5, neck = 0.3, abs = 0.2, obliques = 0.2 },
    c7980f7c = { chest = 0.7, shoulders = 0.4, triceps = 1, back = 0.1 },
    ["5724d9d3"] = { biceps = 1, forearms = 0.5 },
    ["41206045"] = { shoulders = 0.2, biceps = 0.6, forearms = 0.3, back = 1, neck = 0.2 },
    e5998417 = { shoulders = 0.2, biceps = 0.6, forearms = 0.4, back = 1, neck = 0.2, abs = 0.3, obliques = 0.3 },
    e77840dc = { thighs = 0.3, butt = 0.1, calves = 0.2, abs = 0.2, obliques = 0.2, cardio = 1 },
    c98031bf = { thighs = 0.3, butt = 0.1, calves = 0.5, abs = 0.2, obliques = 0.2, cardio = 1 },
}
local GROUPS = { "thighs", "butt", "calves", "chest", "shoulders", "biceps", "triceps", "forearms", "back", "neck", "abs", "obliques", "cardio" }

T.test("starts from nothing, with a file vi_body can read", function()
    local s = saved()
    for _, lead in { "lucia", "jason" } do
        for _, g in GROUPS do T.equal(s[lead .. "_" .. g], 0) end
    end
    T.equal(s.on, true)
    T.equal(s.fade_days, 30)
end)

T.test("every exercise seen in the game trains its own groups", function()
    for hash, share in SEEN do
        T.wait(21000)
        local before = saved()
        report(hash, false, false)
        T.wait(100)
        T.equal(saved(), before)
        report(hash, true, true)
        local after = saved()
        for _, g in GROUPS do
            T.near(after["lucia_" .. g] - before["lucia_" .. g], (share[g] or 0) * 0.05, 1e-6)
            T.equal(after["jason_" .. g], 0)
        end
    end
end)

T.test("a bad, repeated or unknown one trains nothing", function()
    T.wait(21000)
    local before = saved()
    report("ae295a5d", true, false)
    report("deadbeef", true, true)
    T.equal(saved(), before)
    T.logged("exercise deadbeef")
    report("7fb3ca87", true, true)
    T.wait(5000)
    report("7fb3ca87", true, true)
    T.near(saved().lucia_chest - before.lucia_chest, 0.04, 1e-6)
end)

T.test("jason trains himself", function()
    T.fake("PLAYER::_GET_PLAYER_CHARACTER_HASH", "u32", 0x072B3FF4)
    T.wait(21000)
    local before = saved()
    report("e5998417", true, true)
    local after = saved()
    T.near(after.jason_back, 0.05, 1e-6)
    T.equal(after.lucia_back, before.lucia_back)
end)

T.test("a reload keeps the totals", function()
    local before = saved()
    T.reload("gym_training")
    T.wait(1000)
    T.equal(saved(), before)
end)

T.test("the first version's file goes on as it was", function()
    T.storage_seed("gym_training", { lucia_legs = 0.3, lucia_chest = 0.2, jason_waist = 0.1, on = true, fade_days = 60 })
    T.reload("gym_training")
    local s = saved()
    T.equal({ s.lucia_thighs, s.lucia_butt, s.lucia_calves, s.lucia_chest, s.lucia_shoulders, s.lucia_neck, s.jason_abs, s.jason_obliques, s.jason_neck }, { 0.3, 0.3, 0.3, 0.2, 0.2, 0, 0.1, 0.1, 0 })
end)

-- With RaceMenu's library in lib/ the page is there; the menu itself is played by the test.
local asked, page = {}, nil
vise.events.on("racemenu.page", function(p) if p.mod == "gym_training" then page = p end end)
vise.events.on("racemenu.set", function(p) if p.mod == "gym_training" then asked[p.row] = p end end)
local function changed(row: string, value: any)
    vise.events.emit("racemenu.changed", { mod = "gym_training", page = "main", row = row, value = value, how = "change", lead = "Lucia" })
end

T.test("the page shows where the muscles are and keeps its settings", function()
    if T.log_count("there is no menu page") > 0 then return end
    vise.events.emit("racemenu.ready", { api = 1, engine = "body", open = false })
    T.wait(200)
    T.truthy(page)
    T.equal(#page.rows, 14)
    vise.events.emit("racemenu.opened", { lead = "Lucia", engine = "body", outfits = true })
    vise.events.emit("gym_training.levels", { lead = "lucia", on = true, shown = { 0.2, 0.3, 0.4, 0.5, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.7 }, trained = { 0.35, 0.3, 0.4, 0.5, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.7 } })
    vise.events.emit("gym_training.levels", { lead = "jason", on = false })
    T.wait(200)
    T.equal(asked.thighs.text, "20 %, on the way to 35 %")
    T.equal(asked.obliques.text, "70 %")
    T.near(asked.obliques.value, 0.7)
    vise.events.emit("racemenu.opened", { lead = "Jason", engine = "body", outfits = true })
    T.wait(200)
    T.equal(asked.thighs.text, "-")
    changed("fade_days", 0)
    changed("on", false)
    local s = saved()
    T.equal(s.fade_days, 0)
    T.equal(s.on, false)
    T.equal(asked.fade_days.text, "Never")
    local before = s.jason_back
    T.wait(21000)
    report("e5998417", true, true)
    T.equal(saved().jason_back, before, "switched off")
    changed("on", true)
    changed("fade_days", 45)
    T.equal(saved().fade_days, 45)
end)

-- Tiny gains.
local ME, FOE = 1, 2
local MOST = { thighs = 0.1, butt = 0.08, calves = 0.1, chest = 0.05, shoulders = 0.1, biceps = 0.05, triceps = 0.08, forearms = 0.05, back = 0.08, abs = 0.05, obliques = 0.05 }
local function date(d: number)
    T.fake("CLOCK::GET_CLOCK_YEAR", "i32", 2019)
    T.fake("CLOCK::GET_CLOCK_MONTH", "i32", 3)
    T.fake("CLOCK::GET_CLOCK_DAY_OF_MONTH", "i32", d)
end
local function at(level: number, lead: string?)
    vise.events.emit("gym_training.levels", { lead = lead or "lucia", on = true, shown = table.create(12, level), trained = table.create(12, level) })
    T.wait(100)
end
local function skate(muscles: any, cardio: boolean?, who: string?)
    vise.events.emit("training.small", { source = "skate", who = who or "lucia", muscles = muscles, cardio = cardio == true })
end
local function gained(before: any, after: any, g: string): number
    return (after["lucia_" .. g] - before["lucia_" .. g]) / 0.05
end

T.test("tiny gains wait for a quarter of the day and stop at its most", function()
    T.fake("PLAYER::_GET_PLAYER_CHARACTER_HASH", "u32", 0xD058819F)
    date(1)
    at(0.42)
    local a = saved()
    skate({ thighs = 0.02 })
    T.near(gained(a, saved(), "thighs"), 0, 1e-9)
    skate({ thighs = 0.01 })
    T.near(gained(a, saved(), "thighs"), 0.03, 1e-6)
    for _ = 1, 50 do skate({ thighs = 0.03, neck = 1, toes = 1, abs = -1, back = "x" }) end
    local b = saved()
    -- What is left over at the end of the day waits for the next one.
    T.near(gained(a, b, "thighs") + b.lucia_bank_thighs, 0.1, 1e-6)
    T.near(gained(a, b, "neck") + gained(a, b, "abs") + gained(a, b, "back"), 0, 1e-9)
    date(2)
    for _ = 1, 50 do skate({ thighs = 0.03 }) end
    local c = saved()
    T.near(gained(a, c, "thighs") + c.lucia_bank_thighs, 0.2, 1e-6)
    date(1) -- an older save: no second helping
    for _ = 1, 50 do skate({ thighs = 0.03 }) end
    T.equal(saved(), c)
end)

T.test("the ceiling holds, the gym goes past it", function()
    date(10)
    at(0.45)
    local a = saved()
    skate({ thighs = 1, back = 1 })
    T.equal({ saved().lucia_thighs, saved().lucia_back }, { a.lucia_thighs, a.lucia_back })
    at(0.449)
    skate({ back = 1 })
    T.near((saved().lucia_back - a.lucia_back) * 0.6, 0.001, 1e-6)
    at(0.6)
    T.wait(21000)
    report("ae295a5d", true, true)
    T.near(gained(a, saved(), "thighs"), 1, 1e-6)
end)

T.test("a ride is cardio once a day, and jason's days are his own", function()
    date(12)
    at(0.42)
    at(0.42, "jason")
    local a = saved()
    skate({}, true) skate({}, true)
    T.near(saved().lucia_cardio - a.lucia_cardio, 0.05, 1e-6)
    skate({ calves = 0.1 }) skate({ calves = 0.1 }, false, "jason")
    local b = saved()
    T.near(gained(a, b, "calves"), 0.1, 1e-6)
    T.near((b.jason_calves - a.jason_calves) / 0.05, 0.1, 1e-6)
    vise.events.emit("training.small", { source = "x", who = "raul", muscles = { calves = 1 } })
    vise.events.emit("training.small", "x")
    T.equal(saved(), b)
end)

local function still()
    T.fake("PLAYER::PLAYER_PED_ID", "h", ME)
    T.fake("PED::_IS_PED_CLIMBING_LADDER", "b", false)
    T.fake("PED::IS_PED_CLIMBING", "b", false)
    T.fake("PED::IS_PED_VAULTING", "b", false)
    T.fake("PED::IS_PED_PERFORMING_MELEE_ACTION", "b", false)
    T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", false)
    T.fake("PED::GET_MELEE_TARGET_FOR_PED", "h", 0)
    T.fake("ENTITY::IS_ENTITY_DEAD", "b", false)
    T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", false)
end
local function up(kind: string, metres: number)
    T.fake(kind, "b", true)
    for i = 0, metres * 2 do
        T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 0, 0, i / 2)
        T.wait(120)
    end
    T.fake(kind, "b", false)
    T.wait(11000)
end

T.test("walls and ladders count by the metre, down does not", function()
    date(20)
    at(0.42)
    still()
    local a = saved()
    up("PED::IS_PED_CLIMBING", 30)
    local b = saved()
    T.near(gained(a, b, "back") + b.lucia_bank_back - (a.lucia_bank_back or 0), 0.04, 2e-3)
    T.near(b.lucia_today_biceps, 0.025, 1e-3)
    T.fake("PED::IS_PED_CLIMBING", "b", true)
    for i = 60, 0, -1 do
        T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 0, 0, i / 2)
        T.wait(120)
    end
    T.fake("PED::IS_PED_CLIMBING", "b", false)
    T.wait(11000)
    T.equal(saved().lucia_today_back, b.lucia_today_back)
    date(21)
    up("PED::_IS_PED_CLIMBING_LADDER", 60)
    T.near(saved().lucia_today_thighs, 0.025, 1e-3)
    T.near(saved().lucia_today_chest, 0, 1e-9)
end)

local function fight(blows: number)
    for i = blows, 0, -1 do
        T.fake("ENTITY::GET_ENTITY_HEALTH", "i32", 100000 + i * 20)
        T.wait(500)
    end
    T.wait(11000)
end
T.test("blows that land count, swings in the air and bullets do not", function()
    date(22)
    at(0.42)
    still()
    T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0)
    T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", true)
    T.fake("PED::IS_PED_PERFORMING_MELEE_ACTION", "b", true)
    T.fake("ENTITY::GET_ENTITY_HEALTH", "i32", 100900)
    T.wait(11000)
    skate({ thighs = 1e-9 })
    T.near(saved().lucia_today_shoulders, 0, 1e-9)
    T.fake("PED::GET_MELEE_TARGET_FOR_PED", "h", FOE)
    fight(30)
    local s = saved()
    T.near(s.lucia_today_shoulders, 0.025, 2e-3)
    T.near(s.lucia_today_obliques, 0.02, 2e-3)
    T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0x12345678)
    T.fake("WEAPON::IS_WEAPON_MELEE_WEAPON", "b", false)
    fight(30)
    T.equal(saved().lucia_today_shoulders, s.lucia_today_shoulders)
    T.fake("WEAPON::IS_WEAPON_MELEE_WEAPON", "b", true)
    T.fake("PED::IS_PED_PERFORMING_MELEE_ACTION", "b", false) -- somebody else hits them
    T.wait(1200)
    fight(30)
    T.equal(saved().lucia_today_shoulders, s.lucia_today_shoulders)
    T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", true)
    fight(200)
    T.near(saved().lucia_today_shoulders, 0.1, 1e-6)
    for g, most in MOST do T.truthy((saved()["lucia_today_" .. g] or 0) <= most + 1e-9, g) end
end)
