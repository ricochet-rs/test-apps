import json
import os

import jwt
from fastapi import FastAPI, HTTPException, Request
from pydantic import BaseModel
from starlette.middleware.sessions import SessionMiddleware

content_id = os.getenv("RICOCHET_CONTENT_ID")
ricochet_url = os.getenv("RICOCHET_URL", "http://localhost:6188").rstrip("/")
jwks_client = jwt.PyJWKClient(f"{ricochet_url}/.well-known/jwks.json")

app = FastAPI(root_path=f"/app/{content_id}" if content_id else "")
app.add_middleware(
    SessionMiddleware,
    secret_key=os.environ["SESSION_SECRET"],
    session_cookie="fastapi_react_session",
    max_age=None,
)


class Todo(BaseModel):
    text: str
    done: bool = False


class Todos(BaseModel):
    name: str = ""
    todos: list[Todo] = []
    signed_in: bool = False


@app.get("/api/todos")
def read_todos(request: Request) -> Todos:
    todos = Todos(**request.session)
    if token := request.headers.get("X-Ricochet-User"):
        try:
            key = jwks_client.get_signing_key_from_jwt(token)
            user = jwt.decode(token, key, algorithms=["RS256"], audience=content_id)
        except jwt.PyJWTError:
            raise HTTPException(401, "We couldn't verify your sign-in.")
        if name := user.get("name") or user.get("email"):
            todos.name = name
            todos.signed_in = True
    return todos


@app.put("/api/todos")
def save_todos(todos: Todos, request: Request) -> Todos:
    session = todos.model_dump(exclude={"signed_in"})
    # Browsers drop cookies over 4 KB, and base64 adds a third to the JSON.
    if len(json.dumps(session)) > 2900:
        raise HTTPException(413, "Your list is full. Remove a todo to make room.")
    request.session.update(session)
    return todos


app.frontend("/", directory="dist")
