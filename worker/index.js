/**
 * WatchLog API Proxy - Cloudflare Worker
 *
 * Routes all TMDB/OMDB API calls through a single endpoint.
 * Set TMDB_API_KEY and OMDB_API_KEY as Worker secrets.
 *
 * Flutter app sets API_BASE_URL=https://your-worker.workers.dev
 * in .env and all requests are proxied here.
 */

// Projects notes / 1. watchlog / 3. worker - index.js

const TMDB_BASE = 'https://api.themoviedb.org/3';
const OMDB_BASE = 'https://www.omdbapi.com';

function buildTmdbUrl(path, params, apiKey) {
  const normalized = path.replace(/^\/3\/?/, '/');
  const url = `${TMDB_BASE}${normalized}`;
  params.set('api_key', apiKey);
  params.set('language', params.get('language') || 'en-US');
  return `${url}?${params.toString()}`;
}

function buildOmdbUrl(params, apiKey) {
  params.set('apikey', apiKey);
  return `${OMDB_BASE}?${params.toString()}`;
}

function corsHeaders() {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
  };
}

async function proxyTmdb(path, params, apiKey) {
  const url = buildTmdbUrl(path, params, apiKey);
  const response = await fetch(url, { headers: { Accept: 'application/json' } });
  const data = await response.json();
  return new Response(JSON.stringify(data), {
    status: response.status,
    headers: { 'Content-Type': 'application/json', ...corsHeaders() },
  });
}

async function proxyOmdb(params, apiKey) {
  const url = buildOmdbUrl(params, apiKey);
  const response = await fetch(url, { headers: { Accept: 'application/json' } });
  const data = await response.json();
  return new Response(JSON.stringify(data), {
    status: response.status,
    headers: { 'Content-Type': 'application/json', ...corsHeaders() },
  });
}

function routeTmdb(path) {
  // TMDB routes: strip /3 prefix, forward as-is
  // e.g. /3/search/multi -> search/multi
  //      /3/movie/123 -> movie/123
  //      /3/trending/all/week -> trending/all/week
  if (path.startsWith('/3')) {
    return path.replace(/^\/3/, '');
  }
  // Also handle /search, /movie/, /tv/, /trending/, /discover/ directly
  const validPrefixes = ['/search', '/movie/', '/tv/', '/trending/', '/discover/', '/season/'];
  for (const prefix of validPrefixes) {
    if (path.startsWith(prefix)) {
      return path;
    }
  }
  return null;
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { headers: corsHeaders() });
    }

    const url = new URL(request.url);
    const path = url.pathname;
    const params = url.searchParams;

    // OMDB proxy
    if (path === '/omdb') {
      if (!env.OMDB_API_KEY) {
        return new Response('OMDB API key not configured', { status: 500 });
      }
      return proxyOmdb(params, env.OMDB_API_KEY);
    }

    // TMDB proxy
    if (!env.TMDB_API_KEY) {
      return new Response('TMDB API key not configured', { status: 500 });
    }

    const tmdbPath = routeTmdb(path);
    if (!tmdbPath) {
      return new Response('Not found', { status: 404 });
    }

    return proxyTmdb(tmdbPath, params, env.TMDB_API_KEY);
  },
};





