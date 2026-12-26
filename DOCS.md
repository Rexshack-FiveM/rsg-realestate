# rsg-realestate documentation

## The job
Job `realestate` in rsg-core `Config.Jobs`: Junior Agent, Agent, Senior Agent. With rsg-jobcentre running, signing up sends an application, and finished work counts for the weekly report. `Config.OpenHiring = false` leaves hiring to staff.

Duty ends when the agent logs out, is down or switches jobs. The company car is removed then.

## Players
1. rsg-housing sends a request. All agents on duty are told. It is open for `Config.AnswerSeconds`; after that the player can buy at the door.
2. An agent takes it on the tablet and has `Config.HelpSeconds`. An agent who drops it hands it back to the others.
3. **Show round**: the agent and the player are both at the door, the player agrees, and both go in for `Config.ViewingMinutes`.
4. **Offer**: sale or rent, `Config.PriceRange` percent of the normal price. The player has `Config.AskSeconds` to answer. An offer also works without a request, for any player within `Config.PersonDistance`.
   For a home of the agency the buyer can also answer with a mortgage (rsg-housing 1.1.0), when the bank gives one. The agent's commission is the same.
5. A home offered by its owner has a fixed price. The commission is then taken from the seller's money.

Commission (`Config.Commission`): 5% of a sale, 50% of the first week's rent, and never more than $10,000 for one home (`max`, 0 for no limit). It is always lower than what selling a home back costs, so two friends cannot earn money with each other.

## AI clients
They come while the agent has no other client, for homes that are free and `Config.Viewings.Distance` metres away. The home is not really sold.

Pay: `Pay.base` + `Pay.perKm` for every finished viewing (fare multiplier of rsg-economy), plus `Bonus` when the client takes the home. The chance for a yes is `Chance[percent] + Right * right answers`: with three right answers 60% at the full price, 77% at 95% and 95% at 90%; with none 15%, 32% and 50%. The client's limit is fixed at the start, so asking twice for the same price does not help.

Leaving the home before the end loses the client. The client only exists in the agent's own game; other players do not see them.

## Commands
| Command | What it does |
|---|---|
| `/agenttab` (F7) | The tablet, on duty |
| `/agentduty` | On duty at the office, off duty anywhere |
| `/agentcancel` | Passes the current client on |

## Exports
Server: `IsOnDuty(src)`, `AgentCount(except)`, `Request(src, home)` (used by rsg-housing). Client: `IsOnDuty()`.

## Money reasons
`job:realestate` for viewings and commission from the agency, `transfer:commission` for commission from a seller.

## Reputation
`Config.Reputation`: 3 points for a deal, also with an AI client, and 1 for another viewing. The same player counts once in `Config.SameCustomerHours`.

## Security
The server owns every client, question, price and timer. The right answers and the client's limit are never sent to the game of the agent. It checks distances, routing bucket, speed of travel (reported to rsg-anticheat) and that both people are still there when an offer is accepted.

## Check in game
The office door and the parking space of the company car, where AI clients stand at the doors, and whether they follow inside.

## Discord log
Channel `realestate`: `set rsg_webhook_realestate "..."`. Switches: `Config.LogHire`, `Config.LogDuty`, `Config.LogDeals`, `Config.LogViewings`.

## 1.1.2: mansions
The mansions of rsg-housing 1.3.0 are shown and sold like every other home.

## 1.2.0: commission limit
An agent earns at most `Config.Commission.max` ($10,000) for one home, sold or rented. A sale reaches it from a price of $200,000. When the home is sold by its owner, the seller keeps the rest.

## 1.2.1: clean-up
Unused code is gone. Nothing works differently.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
