import { createClient } from 'npm:@supabase/supabase-js@2.120.0';

interface RouteRequest { coordinates: [number, number][]; profile: string }
const profiles = new Set(['driving-car', 'foot-walking']);
const allowedOrigins = (Deno.env.get('ALLOWED_ORIGINS') ?? '').split(',').filter(Boolean);
function valid(value: unknown): value is RouteRequest {
  if (typeof value !== 'object' || value === null) return false;
  const r = value as Record<string, unknown>;
  return typeof r.profile === 'string' && profiles.has(r.profile) &&
    Array.isArray(r.coordinates) && r.coordinates.length === 2 && r.coordinates.every(
      (p: unknown) => Array.isArray(p) && p.length === 2 &&
        p.every((v: unknown) => typeof v === 'number' && Number.isFinite(v)) &&
        p[0] >= 92 && p[0] <= 141 && p[1] >= -11 && p[1] <= 29,
    );
}

Deno.serve(async (req: Request): Promise<Response> => {
  const origin = req.headers.get('Origin') ?? '';
  const headers = {
    'Content-Type': 'application/json', 'Vary': 'Origin',
    'Access-Control-Allow-Origin': allowedOrigins.includes(origin) ? origin : 'null',
    'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
  };
  const reply = (status: number, message: string): Response =>
    new Response(JSON.stringify({ error: { message } }), { status, headers });
  if (origin && !allowedOrigins.includes(origin)) return reply(403, 'Origin not allowed');
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers });
  if (req.method !== 'POST') return reply(405, 'POST required');
  const base = Deno.env.get('ROUTING_BASE_URL');
  const key = Deno.env.get('ROUTING_API_KEY');
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const supabaseKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!base || !key || !supabaseUrl || !supabaseKey) return reply(503, 'Routing not configured');
  let upstream: URL;
  try { upstream = new URL(base); } catch { return reply(503, 'Invalid routing configuration'); }
  if (upstream.protocol !== 'https:' || upstream.hostname !== 'api.heigit.org') return reply(503, 'Unsupported routing host');
  const authorization = req.headers.get('Authorization') ?? '';
  if (!authorization.startsWith('Bearer ')) return reply(401, 'Sign in required');
  const supabase = createClient(supabaseUrl, supabaseKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  try {
    const { data: { user }, error } = await supabase.auth.getUser();
    if (error || !user) return reply(401, 'Sign in required');
    const text = await req.text();
    if (text.length > 4096) return reply(413, 'Request too large');
    const body: unknown = JSON.parse(text);
    if (!valid(body)) return reply(400, 'Two Southeast Asia coordinates and a supported profile are required');
    const quota = await supabase.rpc('consume_map_route_request');
    if (quota.error) return reply(503, 'Routing quota storage unavailable');
    if (quota.data !== true) return reply(429, 'Directions limit reached');
    const normalizedBase = base.replace(/\/+$/, '');
    const upstreamBase = upstream.pathname === '/' || upstream.pathname === ''
      ? `${normalizedBase}/openrouteservice`
      : normalizedBase;
    const url = `${upstreamBase}/v2/directions/${body.profile}/geojson`;
    const response = await fetch(url, {
      method: 'POST', headers: { Authorization: key, 'Content-Type': 'application/json' },
      body: JSON.stringify({ coordinates: body.coordinates, instructions: true }),
      signal: AbortSignal.timeout(10000),
    });
    if ([403, 429].includes(response.status)) return reply(response.status, 'Directions limit reached');
    if (!response.ok) {
      // Preserve only a known no-route code, never upstream credentials or logs.
      const failure = await response.json().catch(() => ({})) as { error?: { code?: number } };
      if (failure.error?.code === 2009) return new Response(JSON.stringify({ error: { code: 2009 } }), { status: 404, headers });
      return reply(502, 'Road directions unavailable');
    }
    return new Response(await response.text(), { status: 200, headers });
  } catch { return reply(502, 'Road directions unavailable'); }
});
