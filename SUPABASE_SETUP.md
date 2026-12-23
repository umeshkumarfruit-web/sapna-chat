# Supabase setup

The app needs its own Supabase project. Until it has one, it opens a "Connect Supabase" screen.

## 1. Create the project

At [supabase.com/dashboard](https://supabase.com/dashboard), create a project. For users in India, pick the Mumbai region. Use a second project for production, so tests never touch real people.

## 2. Create the tables

With the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started), from this folder:

```sh
supabase login
supabase link --project-ref your-project-ref
supabase db push --dry-run   # lists 001 to 017, changes nothing
supabase db push
```

Without the CLI: open **SQL Editor** and run each file in `supabase/migrations` in order, 001 to 017. Pick one method. Files run by hand are not recorded, so a later `db push` would try to run them again.

Then open **Advisors > Security**. It should show no table without RLS. Warnings that signed-in users can run the `SECURITY DEFINER` functions are expected: [SECURITY.md](SECURITY.md) explains each one.

## 3. Turn on phone login

Follow [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md).

## 4. Close public Realtime channels

In **Realtime > Settings**, turn off **Allow public access**. The app uses private channels only.

## 5. Add the keys

Copy the Project URL and the **publishable** key from **Settings > API Keys** (or the **Connect** button).

```sh
cp .env.example .env.development
flutter pub get
flutter run --dart-define-from-file=.env.development
```

For release builds, fill `.env.production` with `APP_ENV=production` and the production keys:

```sh
flutter build appbundle --dart-define-from-file=.env.production
flutter build ipa --dart-define-from-file=.env.production
```

Both files are ignored by Git. Never put the secret or `service_role` key in them: everything in them ships inside the app.

## Local development

`supabase start` (needs Docker) runs everything on your computer, using `supabase/config.toml`, and prints the local URL and publishable key. `supabase db reset` rebuilds the database from the migrations. An Android emulator reaches your computer at `http://10.0.2.2:54321`.

## Check it

1. Create an account on a phone. A row appears in `profiles`, `user_settings` and `user_presence`.
2. `supabase test db --linked` runs the 167 security checks in a transaction that is rolled back. Run it on the development project.
3. Run the live test in [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md#run-the-live-test).

## If something fails

| You see | Cause |
|---|---|
| "Connect Supabase" screen | The app was started without `--dart-define-from-file` |
| "Sapna Chat cannot be reached right now" when sending a code | The SMS provider refused. See **Authentication > Logs** |
| "Your contacts could not be loaded" | Migrations 011 to 017 did not run |
| Requests appear only after a restart | Migration 017 did not run, or Realtime is off |
| "Reconnecting..." that stays | Realtime is off, or migration 010 did not run |
| Setup fails at the profile step | Migrations are missing or ran out of order |
