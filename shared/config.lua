Config = {}

Config.Job = 'realestate'  -- job name in rsg-core Config.Jobs
Config.Grade = 0           -- grade a new agent gets
Config.OpenHiring = true   -- anyone may sign up at the office; false: only staff can give the job

-- The agency is in the Arcadius building.
Config.Office = vector3(-119.81, -609.80, 36.28)
Config.Bay = vector4(-142.89, -581.45, 31.93, 340.20) -- the company car
Config.DoorDistance = 3.0  -- metres from the office door
Config.UseTarget = true    -- rsg-target; without it markers and the E key are used
Config.Blip = { sprite = 475, colour = 3, scale = 0.8 } -- office blip (false for none)
Config.DutyCommand = 'agentduty' -- goes on duty at the office, off duty anywhere (false for none)
Config.DropCommand = 'agentcancel' -- drops the current client (false for none)
Config.Tablet = { command = 'agenttab', key = 'F7' } -- key: players can rebind it

Config.Vehicle = { model = 'oracle2', plate = 'HOME', fuel = 100 } -- plate: up to 4 letters, a number is added
Config.VehicleCooldown = 60 -- seconds between two company cars for the same agent
Config.StartCooldown = 30  -- seconds between going on duty twice

-- Players who want a home.
Config.AnswerSeconds = 120 -- no agent took the request in this time: the player can buy from the sign
Config.HelpSeconds = 900   -- an agent has this long to help; then the player can buy from the sign as well
Config.RequestCooldown = 30 -- seconds between two requests of the same player
Config.PersonDistance = 8.0 -- metres between the agent and the player for a viewing or a deal
Config.ViewingMinutes = 10 -- how long a viewing can last
Config.AskSeconds = 45     -- a player has this long to answer a question of the agent
Config.PriceRange = { min = 90, max = 110 } -- percent of the normal price an agent can agree; a home sold by its owner has a fixed price

Config.Commission = {
    sale = 5,              -- percent of the price; for a home sold by its owner this comes out of the seller's money
    rent = 50,             -- percent of the first week
    max = 10000,           -- never more than this for one home, sold or rented (0 for no limit)
}
Config.PayTo = 'bank'      -- 'cash' or 'bank'

-- AI clients who want to see a home. They only come while there is no player to help, and never really take the home.
Config.Viewings = {
    Enabled = true,
    First = 20,            -- seconds after going on duty
    Next = { 30, 60 },     -- seconds between two of them
    Distance = { min = 150.0, max = 4500.0 },
    Timeout = 900,         -- seconds to get there
    Questions = 3,
    Tries = 2,             -- prices the agent can ask for
    Pay = { base = 40, perKm = 12 }, -- for every finished viewing; rsg-economy's fare multiplier is applied on top
    Bonus = { [100] = 100, [95] = 70, [90] = 45 }, -- the client takes the home at this percent of the price
    -- The chance that the client says yes: chance[percent] + right * every correct answer.
    Chance = { [100] = 15, [95] = 32, [90] = 50 },
    Right = 15,
    Models = {
        m = { 'a_m_y_business_01', 'a_m_y_business_02', 'a_m_m_business_01', 'a_m_y_bevhills_01', 'a_m_y_hipster_01', 'a_m_m_bevhills_02' },
        f = { 'a_f_y_business_01', 'a_f_y_business_02', 'a_f_m_business_02', 'a_f_y_bevhills_01', 'a_f_y_hipster_01', 'a_f_m_bevhills_01' },
    },
    Names = {
        m = { 'Adam', 'Brian', 'Carlos', 'Derek', 'Evan', 'Frank', 'George', 'Henry', 'Ivan', 'Jason', 'Kevin', 'Liam' },
        f = { 'Alice', 'Bella', 'Carla', 'Diana', 'Emma', 'Fiona', 'Grace', 'Hannah', 'Irene', 'Julia', 'Karen', 'Laura' },
        last = { 'Baker', 'Carter', 'Diaz', 'Ellis', 'Foster', 'Grant', 'Hughes', 'Jensen', 'Keller', 'Lopez', 'Morris', 'Novak', 'Price', 'Reed', 'Stone', 'Turner' },
    },
}
Config.CancelCooldown = 60 -- seconds without a new AI client after dropping one
Config.MaxSpeed = 75.0     -- m/s; anything faster over the whole trip is refused and reported to rsg-anticheat

-- Reputation for honest work (needs rsg-reputation; its daily limits apply). false for none.
Config.Reputation = { track = 'citizen', deal = 3, viewing = 1 }
Config.SameCustomerHours = 24 -- the same player gives reputation once in this time

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

-- Discord log (rsg-core webhook channel "realestate").
Config.LogHire = true
Config.LogDuty = true      -- one entry when an agent goes off duty: clients and earnings
Config.LogDeals = true     -- one entry for every home sold or rented to a player
Config.LogViewings = false -- one entry for every AI client
