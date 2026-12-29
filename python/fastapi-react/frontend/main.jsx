import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";

function App() {
  const [session, setSession] = useState(null);
  const [error, setError] = useState("");

  useEffect(() => {
    fetch("api/todos")
      .then((res) => (res.ok ? res.json() : Promise.reject()))
      .then(setSession)
      .catch(() => setError("We couldn't load your todos. Refresh the page to try again."));
  }, []);

  async function save(changes) {
    const next = { ...session, ...changes };
    setSession(next);
    setError("");
    const res = await fetch("api/todos", {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(next),
    }).catch(() => null);
    if (res?.ok) return;
    setSession(session);
    setError(
      res?.status === 413
        ? (await res.json()).detail
        : "We couldn't save that change. Please try again.",
    );
  }

  if (!session) return <p role="status">{error || "Loading your todos…"}</p>;

  const { name, todos, signed_in } = session;

  return (
    <>
      <h1>{name ? `${name}'s todos` : "What's your name?"}</h1>
      <form
        key={name ? "todo" : "name"}
        onSubmit={(event) => {
          event.preventDefault();
          const text = new FormData(event.currentTarget).get("text").trim();
          if (!text) return;
          event.currentTarget.reset();
          save(name ? { todos: [...todos, { text, done: false }] } : { name: text });
        }}
      >
        <input
          name="text"
          aria-label={name ? "New todo" : "Your name"}
          placeholder={name ? "What needs to be done?" : "Your name"}
          maxLength={name ? 200 : 40}
          autoComplete="off"
          autoFocus
          required
        />
        <button className="primary">{name ? "Add todo" : "Continue"}</button>
      </form>
      {error && <p role="alert">{error}</p>}
      {name && (
        <>
          <ul>
            {todos.map((todo, i) => (
              <li key={i}>
                <label>
                  <input
                    type="checkbox"
                    checked={todo.done}
                    onChange={() =>
                      save({ todos: todos.with(i, { ...todo, done: !todo.done }) })
                    }
                  />
                  <span>{todo.text}</span>
                </label>
                <button
                  aria-label={`Remove ${todo.text}`}
                  onClick={() => save({ todos: todos.toSpliced(i, 1) })}
                >
                  Remove
                </button>
              </li>
            ))}
          </ul>
          <footer>
            <span>
              {todos.length
                ? `${todos.filter((todo) => todo.done).length} of ${todos.length} done`
                : "You don't have any todos yet."}
            </span>
            {!signed_in && <button onClick={() => save({ name: "" })}>Change name</button>}
          </footer>
        </>
      )}
    </>
  );
}

createRoot(document.getElementById("root")).render(
  <>
    <header>
      <i className="rabbit" />
      ricochet
    </header>
    <main>
      <App />
    </main>
  </>,
);
