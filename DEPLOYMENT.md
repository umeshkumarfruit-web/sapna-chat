# Put Sapna Chat online for free

The web app runs on GitHub Pages, the backend on Supabase's free plan, and people sign in with Google.

Free Supabase projects are paused after about a week without use. Open the dashboard to wake one up.

## 1. Supabase

Create a project and run the migrations: [SUPABASE_SETUP.md](SUPABASE_SETUP.md), steps 1, 2 and 4.

## 2. Google sign-in

1. In [Google Cloud](https://console.cloud.google.com/auth/overview), create a project and fill in the consent screen as an **External** app.
2. Under **Clients**, create a **Web application** client. Its authorized redirect URI is `https://your-project-ref.supabase.co/auth/v1/callback`.
3. Under **Branding**, add the home page, `privacy.html` and `terms.html` of your site. Change their text in `web/` and `AppConfig.website` if you run your own copy.
4. Under **Audience**, choose **Publish app**. Until then only listed test users can sign in.
5. In Supabase, open **Authentication > Sign In / Providers > Google**, turn it on and paste the client ID and the client secret. The secret belongs only there.
6. In **Authentication > URL Configuration**, set the site URL to `https://your-name.github.io/sapna-chat/` and add these redirect URLs:
   - `https://your-name.github.io/sapna-chat/`
   - `com.sapnachat.app://login-callback`

## 3. GitHub

1. In **Settings > Secrets and variables > Actions > Variables**, add `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. Both are public by design. Never add the secret or `service_role` key.
2. In **Settings > Pages**, set the source to **GitHub Actions**.
3. Push to `main`, or run the **Deploy** workflow by hand. It analyzes, tests, builds and publishes.

## Codes by SMS

Phone login still exists, but every SMS costs money. After [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md), build with `--dart-define=PHONE_LOGIN=true` to show it beside Google.
