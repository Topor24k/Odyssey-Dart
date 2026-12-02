# Deployable routing proxy

Deploy index.ts as a Supabase Edge Function named route on the host's auth project.
Apply supabase/migrations/20261202000000_map_route_quota.sql first. It provides an atomic 30 requests/minute/user quota.
The function fails closed when that quota RPC has not been installed.

Required server environment:
- ROUTING_BASE_URL=https://api.heigit.org/openrouteservice
- ROUTING_API_KEY=<your OpenRouteService key, NOT the MapTiler key>
- ALLOWED_ORIGINS=<comma-separated exact web origins, including localhost:52374
  with its http scheme for this device, and your production HTTPS origin>
- SUPABASE_URL and SUPABASE_ANON_KEY are platform-supplied.

The function validates Bearer tokens with auth.getUser(), coordinates, profiles,
request size, origin and quota before forwarding. It never accepts a client-sent
upstream URL/key. If deploying with gateway verify_jwt disabled for modern signing
keys, retain the in-function auth.getUser validation. No service-role key is used.
Use the current host; paths are /v2/directions/driving-car/geojson and
/v2/directions/foot-walking/geojson. Motorcycle approximates driving-car.

Set client ROUTING_PROXY_URL to the deployed /functions/v1/route URL. Leave the
client ROUTING_API_KEY empty. The package reads the host's current Supabase SDK
session, or accepts a custom ApiRoutingProvider(token: ...) implementation.
Do not publish routing secrets in Dart. A missing/expired login yields 401 and
a safe client fallback. Upstream 403/429 produces Directions limit reached.

The function and SQL are provided for the owner to deploy. They have not been
applied to a remote project by this task.
