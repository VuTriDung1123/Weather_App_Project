/**
 * Cloudflare Worker Proxy for Weather Forecast App (Security Level 2)
 *
 * Keeps WEATHER_API_KEY strictly on the server side, validates coordinates and
 * query parameters, caches responses at Cloudflare Edge, and supports optional
 * X-Proxy-Token validation.
 *
 * Routes:
 *   GET /weather?lat=..&lon=..&lang=vi|en
 *   GET /forecast?lat=..&lon=..&lang=vi|en
 *   GET /air_pollution?lat=..&lon=..
 *   GET /geo?q=Hanoi&limit=5
 */

const ALLOWED_LANGS = new Set(['vi', 'en']);
const CACHE_TTL_SECONDS = {
  weather: 300,       // 5 minutes
  forecast: 900,      // 15 minutes
  air_pollution: 600, // 10 minutes
  geo: 86400,         // 24 hours
};

function jsonResponse(body, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, X-Proxy-Token',
      ...extraHeaders,
    },
  });
}

function parseCoordinate(value, min, max) {
  if (value === null || value === '') return null;
  const num = Number(value);
  if (!Number.isFinite(num) || num < min || num > max) return null;
  // Round to 3 decimal places (~110m) to improve cache hit ratio and reduce PII precision
  return Number(num.toFixed(3));
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') {
      return new Response(null, {
        status: 204,
        headers: {
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Methods': 'GET, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type, X-Proxy-Token',
        },
      });
    }

    if (request.method !== 'GET') {
      return jsonResponse({ error: 'Method Not Allowed' }, 405);
    }

    if (!env.WEATHER_API_KEY) {
      return jsonResponse({ error: 'Server missing WEATHER_API_KEY secret' }, 500);
    }

    // Optional token check (set via `wrangler secret put WEATHER_PROXY_TOKEN`)
    if (env.WEATHER_PROXY_TOKEN) {
      const provided = request.headers.get('X-Proxy-Token') || '';
      if (provided !== env.WEATHER_PROXY_TOKEN) {
        return jsonResponse({ error: 'Unauthorized' }, 401);
      }
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '');
    const route = path.startsWith('/') ? path.slice(1) : path;

    let upstreamUrl;
    let cacheTtl = 300;

    if (route === 'weather' || route === 'forecast' || route === 'air_pollution') {
      const lat = parseCoordinate(url.searchParams.get('lat'), -90, 90);
      const lon = parseCoordinate(url.searchParams.get('lon'), -180, 180);
      if (lat === null || lon === null) {
        return jsonResponse({ error: 'Invalid lat or lon coordinates' }, 400);
      }

      const rawLang = (url.searchParams.get('lang') || 'vi').toLowerCase();
      const lang = ALLOWED_LANGS.has(rawLang) ? rawLang : 'vi';

      const upstream = new URL(`https://api.openweathermap.org/data/2.5/${route}`);
      upstream.searchParams.set('lat', String(lat));
      upstream.searchParams.set('lon', String(lon));
      upstream.searchParams.set('appid', env.WEATHER_API_KEY);
      if (route !== 'air_pollution') {
        upstream.searchParams.set('units', 'metric');
        upstream.searchParams.set('lang', lang);
      }
      upstreamUrl = upstream;
      cacheTtl = CACHE_TTL_SECONDS[route];
    } else if (route === 'geo') {
      const q = (url.searchParams.get('q') || '').trim();
      if (q.length < 2 || q.length > 100) {
        return jsonResponse({ error: 'Query q must be 2..100 characters' }, 400);
      }
      const rawLimit = Number(url.searchParams.get('limit') || '5');
      const limit = Number.isInteger(rawLimit) && rawLimit >= 1 && rawLimit <= 10 ? rawLimit : 5;

      const upstream = new URL('https://api.openweathermap.org/geo/1.0/direct');
      upstream.searchParams.set('q', q);
      upstream.searchParams.set('limit', String(limit));
      upstream.searchParams.set('appid', env.WEATHER_API_KEY);
      upstreamUrl = upstream;
      cacheTtl = CACHE_TTL_SECONDS.geo;
    } else {
      return jsonResponse(
        {
          error: 'Not Found',
          routes: ['/weather', '/forecast', '/air_pollution', '/geo'],
        },
        404
      );
    }

    // Check Cloudflare edge cache (keyed without API key or token)
    const cache = caches.default;
    const cacheKey = new Request(url.toString(), { method: 'GET' });
    const cached = await cache.match(cacheKey);
    if (cached) {
      return cached;
    }

    try {
      const upstreamResp = await fetch(upstreamUrl.toString(), {
        cf: { cacheTtl, cacheEverything: true },
      });

      const bodyText = await upstreamResp.text();
      const response = new Response(bodyText, {
        status: upstreamResp.status,
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': upstreamResp.ok ? `public, max-age=${cacheTtl}` : 'no-store',
          'X-Content-Type-Options': 'nosniff',
          'Access-Control-Allow-Origin': '*',
        },
      });

      if (upstreamResp.ok) {
        ctx.waitUntil(cache.put(cacheKey, response.clone()));
      }
      return response;
    } catch {
      return jsonResponse({ error: 'Upstream weather service unavailable' }, 502);
    }
  },
};
