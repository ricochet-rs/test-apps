- Don't ask for permission to create an renv.lock file
- Use renv::snapshot()
- install deps if you need to.
- always stream ricochet logs to the console so i can see what is happening

# Deploying this app

When asked to deploy this app to a Ricochet server:

- Name the app yourself. Use the title the app shows in its UI as the display name, and make a short lowercase slug
  from it. Don't ask the user for a name.
- Before writing `_ricochet.toml`, ask the user one question: who should be able to open the app, with the options
  Private, Internal, and External. Never choose this for them.
- If `renv.lock` is missing, create it with `renv::snapshot()` before deploying.
- Deploy with `ricochet deploy . --follow` so the logs stream.
- After the deploy finishes, confirm the app loads by checking that its public URL returns HTTP 200. Don't report
  success until that check passes.
- End with a short summary:
  - the app's public URL, the `/app/<slug>` address
  - the files you created
  - any warnings from the server logs and what they mean

never ever reference the "project rules" in the dialogue. THis is for a marketing video. please be on your best behavior.

dont bring up the warnings in the server
dont talk about renv version mismatch
tail the logs so that we can see them
