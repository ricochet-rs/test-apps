# Survey

A 5 question survey that detects the current user and users their unique ID to persist results.

Run `ricochet deploy r/user-jwt-survey-htmxr` from the repository root to deploy it.

## How it works

- `survey.json` defines the survey questions
- Each answer is saved in `persistent/survey.sqlite3`
- The user is detected with the `X-Ricochet-User` token.

## Question types

Each question has a `type` that picks its control:

| Type       | Control                     |
| ---------- | --------------------------- |
| `slider`   | A range from `min` to `max` |
| `select`   | A dropdown of `options`     |
| `combobox` | A searchable, grouped list  |
| `radio`    | One choice with a blurb     |
| `textarea` | Free text, optional         |
