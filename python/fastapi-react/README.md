# FastAPI React

Save a todo list in a session cookie.

Scope: ASGI; compiled React front end; signed session cookie; optional user JWT; proxy root path.

If you're signed in to Ricochet, the app reads your name from the verified `X-Ricochet-User` token.
Otherwise, it asks for your name.
Your todos stay in your browser's session cookie either way.

## Build the front end

Rebuild `dist/` after every change in `frontend/`, because only the compiled files are deployed.

```sh
cd frontend
bun install
bun run build
```

## Run locally

```sh
SESSION_SECRET=dev uv run uvicorn app:app --reload
```

## Deploy

Set `SESSION_SECRET` on the first deployment.

```sh
ricochet deploy -e SESSION_SECRET="$(openssl rand -hex 32)"
```

Later deployments reuse the secret, and `-e` no longer works.

```sh
ricochet deploy
```

See the [app catalog](../../README.md#app-catalog) for the other examples.
