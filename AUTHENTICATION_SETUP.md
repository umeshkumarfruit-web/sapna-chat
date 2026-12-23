# Authentication setup

People sign in with Google: see [DEPLOYMENT.md](DEPLOYMENT.md#2-google-sign-in). This page is about the second way, which is off unless the app is built with `--dart-define=PHONE_LOGIN=true`.

It uses the mobile number and a one-time code from Supabase Auth. There are no passwords. Codes are created, stored as hashes and checked by Supabase Auth, never by the app or the app's own tables.

## 1. Choose an SMS provider

Supabase needs an account with a provider that sends the SMS. Each message costs money.

**Built in:** Twilio, Twilio Verify, MessageBird, Vonage, Textlocal. Open **Authentication > Sign In / Providers > Phone**, turn it on, pick the provider and paste its credentials there. They belong only in the dashboard.

**Any other provider**, such as MSG91: use a [Send SMS hook](https://supabase.com/docs/guides/auth/auth-hooks/send-sms-hook), an Edge Function that receives the code and passes it to the provider.

**India:** TRAI requires sender and template registration on a DLT platform before you send SMS to Indian numbers. The registered text must match the template exactly. Start early, because approval takes time.

## 2. Settings that must match the app

In the Phone provider settings:

| Setting | Value | App setting in `lib/config/app_config.dart` |
|---|---|---|
| OTP length | 6 | `otpLength` |
| OTP expiry | 300 seconds (the default is an hour) | `otpLifetime` |
| Phone confirmations | On | none |

The time between two codes defaults to 60 seconds, like `otpResendSeconds`.

SMS template:

```
{{ .Code }} is your Sapna Chat code. Do not share it with anyone.
```

Turn the Email provider off if you do not plan to use it.

## 3. Protect your SMS bill

Bots send codes to numbers that earn them money. Before launch:

- Set limits in **Authentication > Rate Limits**.
- Allow only the countries you serve in your provider's settings.
- Set a spending alert at the provider.
- Consider CAPTCHA in **Authentication > Attack Protection**. The app does not send CAPTCHA tokens yet, so turning it on now would block every login.

## 4. Test without SMS

In the development project, the Phone settings accept test numbers with fixed codes, such as `915550100011=123456`. The provider must be on, but placeholder credentials are enough. Remove test numbers from the production project: anyone who knows one can log in with it.

## How the app behaves

| Situation | What happens |
|---|---|
| Log in with an unknown number | "No account uses this number", no SMS is sent |
| Create an account with a known number | Logs in to that account |
| Wrong code | Error, boxes cleared and ready |
| Code older than 5 minutes | Says it expired and offers a new one |
| Restart or refresh | The session is restored |
| Session ended by the server | Back to login with "Your session ended" |
| Log out | Offline first, then this device's session ends. Other devices stay signed in |

The router decides every page from the real session: signed out goes to login, unfinished profile goes to setup, everyone else to chats.

## Run the live test

It signs in two test people and tries to read, change and delete each other's data. Use a **development** project with two test numbers.

```sh
flutter test test/backend/live_backend_test.dart \
  --dart-define-from-file=.env.development \
  --dart-define=TEST_PHONE_A=+915550100011 \
  --dart-define=TEST_PHONE_B=+915550100012 \
  --dart-define=TEST_OTP=123456
```

Then run `test/backend/live_connections_test.dart` with the same values: search, requests, friends, blocks and Realtime. Run the two one after the other, because they share the accounts.

Without these values both are skipped.
