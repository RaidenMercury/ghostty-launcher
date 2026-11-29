// GhosttyLauncher — Read-Only CurseForge Core API Proxy (Cloudflare Worker)
// Holds CURSEFORGE_API_KEY strictly server-side as an encrypted Worker Secret.
// Whitelists only the 4 Minecraft (gameId=432) endpoints required by GhosttyLauncher.

const UPSTREAM_BASE = "https://api.curseforge.com/v1";
const MINECRAFT_GAME_ID = "432";
const ALLOWED_SEARCH_PARAMS = new Set([
  "classId",
  "sortField",
  "sortOrder",
  "pageSize",
  "index",
  "searchFilter",
  "gameVersion",
  "modLoaderType",
]);
const ALLOWED_FILES_PARAMS = new Set([
  "pageSize",
  "index",
  "gameVersion",
  "modLoaderType",
]);
const NUMERIC_ID_RE = /^[1-9]\d{0,11}$/;
const RATE_LIMIT_MAX = 60;
const RATE_LIMIT_WINDOW_S = 60;
const SEARCH_CACHE_TTL_S = 180;
const FILES_CACHE_TTL_S = 180;

function jsonResponse(body, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "X-Content-Type-Options": "nosniff",
      ...extraHeaders,
    },
  });
}

async function checkRateLimit(request, ctx) {
  const ip = request.headers.get("cf-connecting-ip") || "unknown";
  const nowSec = Math.floor(Date.now() / 1000);
  const windowId = Math.floor(nowSec / RATE_LIMIT_WINDOW_S);
  const retryAfter = Math.max(1, (windowId + 1) * RATE_LIMIT_WINDOW_S - nowSec);
  const cache = caches.default;
  const cacheKey = new Request(
    `https://ratelimit.internal/ip/${encodeURIComponent(ip)}/${windowId}`,
    { method: "GET" }
  );

  const cached = await cache.match(cacheKey);
  const current = cached ? Number.parseInt(await cached.text(), 10) || 0 : 0;
  if (current >= RATE_LIMIT_MAX) {
    return jsonResponse(
      { error: "Rate limit exceeded" },
      429,
      {
        "Retry-After": String(retryAfter),
        "X-RateLimit-Limit": String(RATE_LIMIT_MAX),
        "X-RateLimit-Remaining": "0",
      }
    );
  }

  const next = current + 1;
  ctx.waitUntil(
    cache.put(
      cacheKey,
      new Response(String(next), {
        headers: {
          "Cache-Control": `public, max-age=${RATE_LIMIT_WINDOW_S}`,
        },
      })
    )
  );
  return null;
}

function clampInt(val, min, max, fallback) {
  const n = Number.parseInt(val ?? "", 10);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, n));
}

async function forwardGet(upstreamUrl, apiKey, ttlSeconds, ctx) {
  const cache = caches.default;
  const cacheKey = new Request(upstreamUrl, { method: "GET" });
  const cached = await cache.match(cacheKey);
  if (cached) {
    const hit = new Response(cached.body, cached);
    hit.headers.set("X-Ghostty-Cache", "HIT");
    return hit;
  }

  const upstream = await fetch(upstreamUrl, {
    method: "GET",
    headers: {
      "x-api-key": apiKey,
      Accept: "application/json",
      "User-Agent": "GhosttyLauncher-Proxy/1.0",
    },
  });

  const headers = new Headers();
  headers.set(
    "Content-Type",
    upstream.headers.get("Content-Type") || "application/json; charset=utf-8"
  );
  headers.set("X-Content-Type-Options", "nosniff");
  headers.set("X-Ghostty-Cache", "MISS");
  if (upstream.ok && ttlSeconds > 0) {
    headers.set("Cache-Control", `public, max-age=${ttlSeconds}`);
  } else {
    headers.set("Cache-Control", "no-store");
  }

  const res = new Response(upstream.body, {
    status: upstream.status,
    headers,
  });

  if (upstream.ok && ttlSeconds > 0) {
    ctx.waitUntil(cache.put(cacheKey, res.clone()));
  }
  return res;
}

export default {
  async fetch(request, env, ctx) {
    const apiKey = env.CURSEFORGE_API_KEY;
    if (!apiKey) {
      return jsonResponse({ error: "Proxy misconfigured" }, 503);
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "");

    if (request.method === "GET" && (path === "" || path === "/v1/health" || path === "/health")) {
      return jsonResponse({
        ok: true,
        service: "ghostty-curseforge-proxy",
        gameId: 432,
      });
    }

    const rateLimited = await checkRateLimit(request, ctx);
    if (rateLimited) {
      return rateLimited;
    }

    // 1. GET /v1/mods/search
    if (request.method === "GET" && path === "/v1/mods/search") {
      const out = new URLSearchParams();
      out.set("gameId", MINECRAFT_GAME_ID);
      for (const [k, v] of url.searchParams.entries()) {
        if (!ALLOWED_SEARCH_PARAMS.has(k)) continue;
        if (k === "pageSize") {
          out.set(k, String(clampInt(v, 1, 50, 36)));
        } else if (k === "index") {
          out.set(k, String(clampInt(v, 0, 9950, 0)));
        } else if (v.length <= 200) {
          out.set(k, v);
        }
      }
      const target = `${UPSTREAM_BASE}/mods/search?${out.toString()}`;
      return forwardGet(target, apiKey, SEARCH_CACHE_TTL_S, ctx);
    }

    // 2. GET /v1/mods/:modId/files
    const filesMatch = path.match(/^\/v1\/mods\/(\d+)\/files$/);
    if (request.method === "GET" && filesMatch) {
      const modId = filesMatch[1];
      if (!NUMERIC_ID_RE.test(modId)) {
        return jsonResponse({ error: "Invalid modId" }, 400);
      }
      const out = new URLSearchParams();
      for (const [k, v] of url.searchParams.entries()) {
        if (!ALLOWED_FILES_PARAMS.has(k)) continue;
        if (k === "pageSize") {
          out.set(k, String(clampInt(v, 1, 50, 30)));
        } else if (k === "index") {
          out.set(k, String(clampInt(v, 0, 9950, 0)));
        } else if (v.length <= 100) {
          out.set(k, v);
        }
      }
      const qs = out.toString();
      const target = `${UPSTREAM_BASE}/mods/${modId}/files${qs ? `?${qs}` : ""}`;
      return forwardGet(target, apiKey, FILES_CACHE_TTL_S, ctx);
    }

    // 3. GET /v1/mods/:modId/files/:fileId/download-url
    const dlMatch = path.match(/^\/v1\/mods\/(\d+)\/files\/(\d+)\/download-url$/);
    if (request.method === "GET" && dlMatch) {
      const [, modId, fileId] = dlMatch;
      if (!NUMERIC_ID_RE.test(modId) || !NUMERIC_ID_RE.test(fileId)) {
        return jsonResponse({ error: "Invalid modId or fileId" }, 400);
      }
      const target = `${UPSTREAM_BASE}/mods/${modId}/files/${fileId}/download-url`;
      return forwardGet(target, apiKey, 600, ctx);
    }

    // 4. POST /v1/mods/files (batch lookup for CurseForge modpacks)
    if (request.method === "POST" && path === "/v1/mods/files") {
      const contentLen = Number.parseInt(request.headers.get("Content-Length") || "0", 10);
      if (contentLen > 16384) {
        return jsonResponse({ error: "Payload too large" }, 413);
      }
      let body;
      try {
        body = await request.json();
      } catch {
        return jsonResponse({ error: "Invalid JSON body" }, 400);
      }
      const ids = Array.isArray(body?.fileIds) ? body.fileIds : null;
      if (
        !ids ||
        ids.length === 0 ||
        ids.length > 500 ||
        !ids.every((n) => Number.isInteger(n) && n > 0 && n < 1e12)
      ) {
        return jsonResponse({ error: "fileIds must be an array of 1..500 positive integers" }, 400);
      }

      const upstream = await fetch(`${UPSTREAM_BASE}/mods/files`, {
        method: "POST",
        headers: {
          "x-api-key": apiKey,
          Accept: "application/json",
          "Content-Type": "application/json",
          "User-Agent": "GhosttyLauncher-Proxy/1.0",
        },
        body: JSON.stringify({ fileIds: ids }),
      });

      const headers = new Headers();
      headers.set(
        "Content-Type",
        upstream.headers.get("Content-Type") || "application/json; charset=utf-8"
      );
      headers.set("X-Content-Type-Options", "nosniff");
      headers.set("Cache-Control", "no-store");
      return new Response(upstream.body, { status: upstream.status, headers });
    }

    return jsonResponse({ error: "Not found" }, 404);
  },
};
