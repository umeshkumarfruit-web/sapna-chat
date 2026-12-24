// Sends the notifications for one message, or for a call that starts or stops
// ringing, through Firebase Cloud Messaging. Called by the database (migrations
// 024 and 029), never by the app.
//
// Secret: FIREBASE_SERVICE_ACCOUNT, the whole JSON file.
// Supabase adds SUPABASE_URL and the server keys by itself.

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

interface PushRow {
  token: string;
  platform: string;
  conversation_id: string;
  title: string;
  body: string;
  sent_at: string;
  reply_key: string;
}

interface CallRow {
  token: string;
  call_type: string;
  title: string;
  sent_at: string;
  is_ringing: boolean;
  call_key: string | null;
}

/** One notification for one device. */
interface Push {
  token: string;
  // Data only: the app draws the notification itself, because Firebase cannot
  // add a reply field or ring.
  data: Record<string, string>;
  /** How long Firebase keeps it for a phone without internet. */
  ttl?: string;
}

const messagePush = (row: PushRow): Push => ({
  token: row.token,
  data: {
    conversation_id: row.conversation_id,
    title: row.title,
    body: row.body,
    sent_at: String(Date.parse(row.sent_at)),
    reply_key: row.reply_key,
  },
});

const callPush = (callId: string, row: CallRow): Push => ({
  token: row.token,
  data: row.is_ringing
    ? {
      call_id: callId,
      call_type: row.call_type,
      title: row.title,
      sent_at: String(Date.parse(row.sent_at)),
      call_key: row.call_key ?? "",
    }
    : { call_id: callId, ended: "true" },
  // A call that is over must not ring later.
  ttl: "45s",
});

const env = (name: string) => Deno.env.get(name) ?? "";

/** The new secret key, or the older service_role key. */
function serverKey(): string {
  const keys = env("SUPABASE_SECRET_KEYS");
  return (keys && JSON.parse(keys)["default"]) || env("SUPABASE_SERVICE_ROLE_KEY");
}

async function database(path: string, init: RequestInit): Promise<Response> {
  const key = serverKey();
  const headers: Record<string, string> = {
    apikey: key,
    "Content-Type": "application/json",
  };
  // Only the older keys are tokens.
  if (!key.startsWith("sb_")) headers.Authorization = `Bearer ${key}`;
  const response = await fetch(`${env("SUPABASE_URL")}/rest/v1/${path}`, {
    ...init,
    headers,
  });
  if (!response.ok) throw new Error(`Database answered ${response.status}`);
  return response;
}

const base64Url = (data: Uint8Array) =>
  btoa(String.fromCharCode(...data))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");

let access: { token: string; expiresAt: number } | undefined;

/** Google's access token, kept for almost as long as it is valid. */
async function accessToken(account: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (access && access.expiresAt > now + 60) return access.token;

  const text = new TextEncoder();
  const part = (value: unknown) => base64Url(text.encode(JSON.stringify(value)));
  const unsigned = part({ alg: "RS256", typ: "JWT" }) + "." + part({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  });
  const pem = account.private_key.replace(/-----[^-]+-----|\s/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, text.encode(unsigned)),
  );
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${base64Url(signature)}`,
    }),
  });
  if (!response.ok) throw new Error(`Google sign-in answered ${response.status}`);
  const result = await response.json();
  access = { token: result.access_token, expiresAt: now + result.expires_in };
  return access.token;
}

async function send(push: Push, account: ServiceAccount): Promise<boolean> {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await accessToken(account)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          // The app registers its Firebase installation ID.
          fid: push.token,
          data: push.data,
          // High priority wakes a sleeping phone.
          android: { priority: "HIGH", ...(push.ttl && { ttl: push.ttl }) },
        },
      }),
    },
  );
  if (response.ok) return true;
  const answer = await response.text();
  // The app was removed from that device.
  if (response.status === 404 && answer.includes("UNREGISTERED")) {
    await database(`push_tokens?token=eq.${encodeURIComponent(push.token)}`, {
      method: "DELETE",
    });
  } else {
    console.error(`Firebase answered ${response.status}: ${answer}`);
  }
  return false;
}

/** The database holds the password that its own calls carry. */
async function isSecret(given: string | null): Promise<boolean> {
  if (!given) return false;
  const response = await database("rpc/is_push_secret", {
    method: "POST",
    body: JSON.stringify({ secret: given }),
  });
  return (await response.json()) === true;
}

Deno.serve(async (request: Request) => {
  try {
    if (!(await isSecret(request.headers.get("x-push-secret")))) {
      return new Response("Forbidden", { status: 403 });
    }
    const { message_id, call_id, user_id } = await request.json();
    const account: ServiceAccount = JSON.parse(env("FIREBASE_SERVICE_ACCOUNT"));
    const ask = async (name: string, params: unknown) => {
      const init = { method: "POST", body: JSON.stringify(params) };
      return (await database(`rpc/${name}`, init)).json();
    };
    const pushes: Push[] = call_id
      ? (await ask("get_call_pushes", { call_id, user_id }))
        .map((row: CallRow) => callPush(call_id, row))
      : (await ask("get_push_messages", { message_id })).map(messagePush);
    const results = await Promise.allSettled(pushes.map((p) => send(p, account)));
    for (const r of results) {
      if (r.status === "rejected") console.error(String(r.reason));
    }
    const sent = results.filter((r) => r.status === "fulfilled" && r.value);
    return Response.json({ devices: pushes.length, sent: sent.length });
  } catch (error) {
    console.error(String(error));
    return new Response("Not sent", { status: 500 });
  }
});
