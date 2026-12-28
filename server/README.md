# The room server
Joins two homes with a six-digit code. `worker.js` runs on Cloudflare's free plan (a Worker and a Durable Object for each room), passes messages on and keeps nothing.

- Put it on Cloudflare: `npx wrangler deploy` in this folder (needs a Cloudflare account; settings are in `wrangler.toml`). The answer holds the address, `https://raanana-royale.<account>.workers.dev`.
- Tell the game: `RELAY` in `godot/scripts/net.gd` = the same address with `wss://`. Empty means that the game offers only one network.
- Test without Cloudflare: `node server/tests/local.mjs 24900 45 25` (port, delay one way, jitter; milliseconds), then `RR_RELAY=ws://127.0.0.1:24900 godot/tests/net.sh <folder> net|net2|netmatch|netpics`. `local.mjs` runs the real `worker.js` with a stand-in for Cloudflare's functions.
- Free plan (read 2026-12-28): 100,000 requests and 13,000 GB-s a day. The game sends at most 30 messages a second from each side; Cloudflare counts 20 messages as one request (not confirmed that this holds on the free plan too).
