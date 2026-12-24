// Gives the two people of a live call short-lived access to a relay (TURN).
// Without a relay, calls fail between networks that allow no direct connection,
// such as most mobile data. Called by the app: see CALLS_SETUP.md.
//
// Secrets, from any relay provider: TURN_URLS (separated by commas),
// TURN_USERNAME and TURN_CREDENTIAL. Or, from Cloudflare, TURN_KEY_ID and
// TURN_KEY_API_TOKEN, which make a new password for every call.
// Supabase adds SUPABASE_URL and the keys by itself.

interface IceServer {
  urls: string | string[];
  username?: string;
  credential?: string;
}

const env = (name: string) => Deno.env.get(name) ?? "";

/** Longer than most calls. Afterwards a running call goes on. */
const LIFETIME_SECONDS = 4 * 60 * 60;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "*, authorization",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (status: number, body: unknown) =>
  Response.json(body, { status, headers: cors });

/** Asks as the person who called, so the database decides what they may see. */
async function isInLiveCall(request: Request, callId: string): Promise<boolean> {
  const response = await fetch(`${env("SUPABASE_URL")}/rest/v1/rpc/get_call`, {
    method: "POST",
    headers: {
      apikey: request.headers.get("apikey") ?? env("SUPABASE_ANON_KEY"),
      Authorization: request.headers.get("Authorization") ?? "",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ call_id: callId }),
  });
  if (!response.ok) return false;
  const call = await response.json();
  return call?.status === "ringing" || call?.status === "active";
}

function relays(): Promise<IceServer[]> {
  if (env("TURN_KEY_ID")) return cloudflareRelays();
  const urls = env("TURN_URLS").split(",").map((url) => url.trim()).filter(Boolean);
  const username = env("TURN_USERNAME");
  const credential = env("TURN_CREDENTIAL");
  if (!urls.length || !username || !credential) throw new Error("No relay is set up");
  return Promise.resolve([{ urls, username, credential }]);
}

async function cloudflareRelays(): Promise<IceServer[]> {
  const response = await fetch(
    `https://rtc.live.cloudflare.com/v1/turn/keys/${env("TURN_KEY_ID")}` +
      "/credentials/generate-ice-servers",
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env("TURN_KEY_API_TOKEN")}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ ttl: LIFETIME_SECONDS }),
    },
  );
  if (!response.ok) throw new Error(`Cloudflare answered ${response.status}`);
  const { iceServers } = await response.json();
  const servers: IceServer[] = [iceServers].flat();
  // Browsers block port 53, and waiting for it slows the call down.
  return servers
    .map((server) => ({
      ...server,
      urls: [server.urls].flat().filter((url) => !/:53(\?|$)/.test(url)),
    }))
    .filter((server) => server.urls.length > 0);
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: cors });
  try {
    const { call_id } = await request.json();
    if (typeof call_id !== "string" || !(await isInLiveCall(request, call_id))) {
      return reply(403, { error: "No such call" });
    }
    return reply(200, { iceServers: await relays() });
  } catch (error) {
    console.error(String(error));
    return reply(500, { error: "No relay" });
  }
});
