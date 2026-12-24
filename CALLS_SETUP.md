# Relay for calls

Two devices first try to reach each other directly. Many networks do not allow that, above all mobile data. Sound and picture then need a relay (TURN server). Without one, the call rings and is answered, but never connects.

The code is finished. These steps connect a relay provider, once.

## 1. Get a relay

| Provider | Free, as of December 2026 | Good to know |
|---|---|---|
| [ExpressTURN](https://www.expressturn.com) | 1,000 GB a month | One fixed password |
| [Cloudflare](https://dash.cloudflare.com), **Realtime > TURN Server** | 1,000 GB a month | Needs a payment card and charges it above that. New password for every call |

Create an account and copy the server address, user name and password. For Cloudflare, create a TURN key and copy its ID and API token.

**These are secrets.** Never put it in this folder, in Git or in a chat.

## 2. Publish the function

In the Supabase dashboard:

1. **Edge Functions > Deploy a new function > Via Editor**. Name it `call-servers`, paste `supabase/functions/call-servers/index.ts` and deploy.
2. In the settings of the function, turn **Verify JWT** off. The function lets the database check the session instead.
3. **Edge Functions > Secrets**: add the values from step 1.
   - Any provider: `TURN_URLS`, `TURN_USERNAME` and `TURN_CREDENTIAL`. Give the address once for each way, separated by a comma: `turn:HOST:3478,turn:HOST:3478?transport=tcp`.
   - Cloudflare: `TURN_KEY_ID` and `TURN_KEY_API_TOKEN` instead.

## 3. Try it

Both people need the new version of the app. Put one phone on mobile data and the other on Wi-Fi, then call.

## If it still does not connect

Look at **Edge Functions > call-servers > Logs** right after a call.

| What you see | What it means |
|---|---|
| No request at all | One of the two still has the old app |
| `401` | Verify JWT is still on |
| `403` | The call was already over, or the session had expired |
| `No relay is set up` | A secret of step 2 is missing |
| `Cloudflare answered 401`, `403` or `404` | One of the two secrets is wrong |
