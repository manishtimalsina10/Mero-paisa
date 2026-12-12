# Deploying the backend for free (Render + Neon)

This gets the backend running on the internet with no monthly cost, so friends
can test the app without your Mac needing to stay on. Render's free web
service "spins down" after ~15 minutes idle, so the first request after a
quiet period takes 30-60 seconds to wake up -- fine for casual testing.

Everything below that involves creating an account or entering a password is
something only you can do (I can't sign up for third-party services or
handle credentials on your behalf). Steps 1-4 are quick; come back here for
step 5 once you've got the pieces in place.

## 1. Create a GitHub repo and push this code

If you don't already have a GitHub account, create one at github.com (free).
Then, from the "Mero Paisa" folder:

```bash
git add -A
git commit -m "Initial commit"
```

Create a new empty repo on github.com (no README/license), then:

```bash
git remote add origin <the repo URL GitHub gives you>
git push -u origin main
```

## 2. Create a free Postgres database on Neon

1. Sign up at neon.tech (free, no credit card).
2. Create a new project (any region close to you).
3. Copy the connection string it gives you. It looks like:
   `postgresql://user:password@ep-xxxx.neon.tech/dbname?sslmode=require`
4. Change the prefix from `postgresql://` to `postgresql+psycopg://` (SQLAlchemy
   needs the driver name in there) -- keep everything else, including
   `?sslmode=require`, exactly as Neon gave it to you. Save this full string;
   you'll paste it into Render in step 3.

## 3. Deploy the backend on Render

1. Sign up at render.com (free) -- easiest is "Sign up with GitHub" so it can
   see your repo.
2. New -> Blueprint -> pick your repo. Render will read `backend/render.yaml`
   automatically and propose one web service called `mero-paisa-backend`.
3. Before it deploys, it'll ask for the `DATABASE_URL` env var (marked
   `sync: false` in the blueprint, so it prompts you) -- paste the connection
   string from step 2.
4. Deploy. First deploy takes a few minutes (installs dependencies, runs
   migrations, seeds default categories).
5. Once live, Render shows you the service's URL -- something like
   `https://mero-paisa-backend.onrender.com`. That's your new API base URL.

## 4. Verify it's actually up

```bash
curl https://mero-paisa-backend.onrender.com/health
```

Should return `{"status":"ok"}` (give it a minute if it just deployed).

## 5. Tell me the URL

Paste the `https://....onrender.com` URL back to me and I'll rebuild the
Android APK pointed at it and send you the new file to share with friends --
no more dependency on your Mac staying on or the tunnel URL changing.

## Known limitations of this free setup

- **Cold starts**: ~30-60s wake-up after 15 minutes of no traffic.
- **Attachments don't persist across redeploys**: receipt photo uploads are
  stored on Render's local disk, which resets each time the service
  redeploys. Fine for testing the rest of the app; not fine for real data.
- **Shared test database**: everyone's test accounts live in the same Neon
  database -- not private, not meant to be permanent.
