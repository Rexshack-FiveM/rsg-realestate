# rsg-realestate

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

An estate agent job for the homes of rsg-housing. Agents show players round, agree a price and earn commission. When no player is looking for a home, AI clients want a viewing, so there is always work.

## For agents
1. Sign up at the **estate agency** in the Arcadius building. This makes estate agent your working job; switch between jobs with `/jobs`.
2. Choose **Go on duty**. A company car is waiting in the parking space.
3. **AI clients** come by themselves. Before you go in, look up the home on your tablet (**F7**): clients ask about the garage, the storage, the price and the rent. Meet the client at the door, go in together, answer three questions and ask for a price. Right answers make a yes more likely. A high price pays you more but is refused more often, and you have two tries.
4. **Players** who want a home appear on your tablet. Choose **Help**, meet them at the door, show them round, and make an offer between 90% and 110% of the normal price. The player has to say yes on their own screen.
5. You earn 5% of a sale and half of the first week's rent, straight to your bank.
6. Go off duty at the office, or anywhere with `/agentduty`. `/agentcancel` passes your client on.

Every client gives Citizen reputation.

## For players
Ask for an agent at the door of a home. If no agent helps within two minutes, you can buy or rent it at the door yourself. With no agent on duty you can always do that.

At the agency you can also look through all homes and collect belongings from homes you left.

## Install
1. Requires rsg-core 2.17.0 (adds the job and the Discord channel) and rsg-housing. Add `ensure rsg-realestate` to server.cfg after rsg-housing.
2. Used when they run: rsg-jobcentre 1.0.1, rsg-target, rsg-fuel, rsg-economy, rsg-reputation 1.2.17 (history text) and rsg-anticheat.
3. No database tables and no items.

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Discord log
Uses the shared webhook system of rsg-core, channel `realestate`. Set `set rsg_webhook_realestate "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: new agents (`Config.LogHire`), going off duty with clients and earnings (`Config.LogDuty`), homes sold and rented to players (`Config.LogDeals`) and, off by default, AI clients (`Config.LogViewings`).

## 1.2.1: clean-up
Unused code is gone. Nothing works differently.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
