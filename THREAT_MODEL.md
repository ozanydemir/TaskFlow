# TaskFlow threat model

Written from the source on 2026-12-22 (`task_manager.py`, `taskflow_agent.py`, `task_sync.py`, `cloud_sync.py`, `supabase_sync.py`, `supabase/taskflow_schema.sql`, `installer.py`, `autostart.py`, `main.py`, the CI workflow). Update it when an entry point or a trust boundary changes.

## Assets

- The task store `data.sqlite3` (titles, notes, results, history). It is not encrypted; Windows file permissions protect it.
- Local bindings: repository and OZI Brain paths of this computer. They never sync.
- The cloud session (refresh token) in Windows Credential Manager. The project URL, the publishable key and the email are in the local settings table.
- Active claim tokens, which decide whose result is accepted.
- The managed blocks in `TODO.md` and `TASKFLOW_HISTORY.md`, and the user's own notes around them.
- The public repository and its release files (unsigned executables).

## Actors

- The user, through the desktop window.
- Local agents that call `TaskFlowAgent.exe` on the user's request: coding agents (claim, report) and a personal assistant (board, add, done).
- Any other process of the same Windows user. It can already read and write the store; the bridge does not defend against it.
- Other computers of the same user, through cloud sync.
- Whoever wrote text that ends up in a title or note (pasted mail, web text). That text is untrusted.
- Anyone who reads the public repository.

## Entry points

- Desktop input, and the one-time import of a legacy `data.json`.
- Bridge command line. `--db` accepts any existing file path.
- Cloud data received by `taskflow_pull`.
- `127.0.0.1:47615/taskflow-auth`, open only while a sign-in is waiting.
- Local single-instance socket (`QLocalServer`): it only raises the window.
- Existing `TODO.md` / `TASKFLOW_HISTORY.md` content in a bound OZI Brain folder.
- Installer payload, and the per-user startup entry in the registry.
- The GitHub Actions workflow (manual or on a `v*` tag), with `contents: write`.

## Trust boundaries

- Task text to agent: a title or note reaches an agent as data. This is the main prompt-injection path.
- Bridge to store: revision, claim token and repository path are checked inside one write transaction.
- Computer to Supabase: HTTPS only. Row-level security and `security definer` functions limit each row to the signed-in user; clients have no direct write access to the tables.
- Browser to sign-in receiver: the returned code is useless without the PKCE verifier of the process that started the sign-in.
- Store to OZI Brain files: only the text between this project's markers is replaced.

## Rules that must hold

1. The bridge never runs code, starts an agent, publishes or deletes. It uses the network only for the user's own sync.
2. Titles and notes are content. They never give permission for commands, other projects, secrets or publication.
3. `claim_token` is returned only by `claim`; lists never contain it. `board`, `add` and `done` return an allowlist of fields without owner or local paths.
4. Every change to an existing task by an agent checks the current revision in the same transaction. A stale write is refused, never forced.
5. A coding agent closes a task only with claim and report, with evidence. `needs_review` waits for the user. `done` ticks a task on the user's direct word only, never reopens one and never takes a task from a running agent. The bridge cannot check who calls it.
6. A failed sync never blocks or loses local work; it is reported as a warning.
7. Bindings and settings never leave the computer. The refresh token is never written to the store, a file or a log.
8. Only the Supabase publishable key is used; an `sb_secret_` key is refused.
9. Schema changes stay additive, and old data files and backups are never overwritten.
10. Tests use temporary stores. No personal data, path or credential enters this public repository.

## Known open points

- The executables are not signed; Windows may warn, and a user can only compare the published SHA256.
- CI installs PyInstaller, PyQt5 and pywin32 without pinned versions and uses actions by tag, not by commit.
- An application installed as a Windows package may see a redirected copy of `%APPDATA%`. A bridge started from such an application can then read or write another store than the desktop app.
