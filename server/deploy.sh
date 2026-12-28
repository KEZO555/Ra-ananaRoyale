#!/bin/bash
# server/deploy.sh <account id>: puts worker.js on Cloudflare and opens its workers.dev address.
# The key: CLOUDFLARE_API_TOKEN, or nothing where a proxy adds it (cloud session).
# "first" as second argument the first time: makes the rooms (Durable Object class).
set -e; cd "$(dirname "$0")"; A=https://api.cloudflare.com/client/v4/accounts/$1; N=raanana-royale; H=(); [ -n "$CLOUDFLARE_API_TOKEN" ] && H=(-H "Authorization: Bearer $CLOUDFLARE_API_TOKEN")
M=""; [ "$2" = first ] && M=',"migrations":{"new_tag":"v1","new_sqlite_classes":["Room"]}'
curl -sS "${H[@]}" -X PUT "$A/workers/scripts/$N" -F "metadata={\"main_module\":\"worker.js\",\"compatibility_date\":\"2026-12-01\",\"bindings\":[{\"type\":\"durable_object_namespace\",\"name\":\"ROOMS\",\"class_name\":\"Room\"}]$M};type=application/json" -F "worker.js=@worker.js;type=application/javascript+module" | head -c 700; echo
curl -sS "${H[@]}" -X POST "$A/workers/scripts/$N/subdomain" -H "Content-Type: application/json" -d '{"enabled":true,"previews_enabled":false}'; echo
curl -sS "${H[@]}" "$A/workers/subdomain"; echo
