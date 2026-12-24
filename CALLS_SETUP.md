# Relay for calls

Two devices first try to reach each other directly. Many networks do not allow that, above all mobile data. Sound and picture then need a relay (TURN server). Without one, the call rings and is answered, but never connects.

The code is finished. These steps connect your own Cloudflare account, once. Check the current free allowance and prices on [Cloudflare's TURN page](https://developers.cloudflare.com/realtime/turn/) first.

## 1. Create the relay key

In the [Cloudflare dashboard](https://dash.cloudflare.com), open **Realtime > TURN Server** and create a TURN key. Copy the **Turn Token ID** and the **API token**.

**The API token is a secret.** Never put it in this folder, in Git or in a chat.

## 2. Publish the function

In the Supabase dashboard:

1. **Edge Functions > Deploy a new function > Via Editor**. Name it `call-servers`, paste `supabase/functions/call-servers/index.ts` and deploy.
2. In the settings of the function, turn **Verify JWT** off. The function lets the database check the session instead.
3. **Edge Functions > Secrets**: add `TURN_KEY_ID` and `TURN_KEY_API_TOKEN` with the two values from step 1.

## 3. Try it

Both people need the new version of the app. Put one phone on mobile data and the other on Wi-Fi, then call.

## If it still does not connect

Look at **Edge Functions > call-servers > Logs** right after a call.

| What you see | What it means |
|---|---|
| No request at all | One of the two still has the old app |
| `401` | Verify JWT is still on |
| `403` | The call was already over, or the session had expired |
| `Cloudflare answered 401`, `403` or `404` | One of the two secrets is wrong |
