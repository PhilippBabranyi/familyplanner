# Deploying the Edge Functions

After a change in `supabase/functions` is merged, the functions are published with one click instead of
copy and paste in the Supabase dashboard.

1. GitHub: **Actions** → **Deploy Edge Functions** → **Run workflow** (branch `main`) → pick `all` or one function.
2. Wait for the green check. The workflow only publishes functions; SQL migrations are still run by hand.

`verify_jwt` is taken from `supabase/config.toml` (off for `mail-intake` and `daily-digest`), so it does not have
to be switched off in the dashboard.

## One-time setup

1. Supabase dashboard → account menu → **Access Tokens** → generate a token (name: `github-deploy`). Copy it once.
2. GitHub repository → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:
   - `SUPABASE_ACCESS_TOKEN`: the token from step 1
   - `SUPABASE_PROJECT_REF`: the project reference (the id in the dashboard URL `…/project/<ref>`)

The token can manage the Supabase account, so it only ever lives in GitHub Secrets. Delete it in Supabase if it
is no longer needed. The function secrets (`ANTHROPIC_API_KEY`, `APNS_*`, `DIGEST_SECRET`) stay where they are.
