# TaskFlow — Current handoff

## 2026-10-05: local project-scoped agent bridge

TaskFlow now supports user-initiated project batches through a local command bridge. Adding a task never launches an agent. The current implementation does not include an MCP server, network service, or paid API.

### Current behavior

- Local SQLite is the shared task store. Legacy JSON is imported once, preserving original bytes and a pre-sqlite backup. Legacy IDs, notes, dates, preferences and extra fields remain. Invalid input is rejected without replacing the source with empty data.
- Per-task transactions, revision checks and exclusive claims preserve simultaneous desktop/agent edits. Stale settings saves merge only changed fields. User edits, manual completion and requeue invalidate older claims.
- Project menus configure private local repo / optional OZI project-directory bindings and copy a scoped agent prompt. Bindings stay in the local database.
- TaskFlowAgent.exe lists, claims and reports tasks; checks project/repo/revision/token; and never executes commands or launches agents. A completed report requires evidence text. Explicit review-required tasks become needs_review. Evidence is the agent's report; the bridge does not independently rerun tests.
- Compact card metadata shows in-progress, review and blocked states. Task menus display results, require human review and requeue interrupted tasks. External changes refresh every 1.5 seconds without clearing the entry field.
- OZI TODO.md is a projection of the same store. Only UUID-scoped TaskFlow markers are replaced; other notes survive. Corrupt/unavailable projections preserve primary task data and emit warnings. Task edits never automatically commit or push.
- Setup bundles desktop and agent executables. CI tests the bridge and builds all three download artifacts. Personal data, databases, backups and env files are ignored by Git.

### Verification

- Offscreen unittest run: 28 passed. Coverage includes migration, concurrent claims/additions, stale updates, task revision invalidation, review-required completion, repo/project isolation, projection preservation, rebinding/deletion, CLI integration, GUI refresh and installer copy behavior.
- RGB screenshots of the ordinary main screen match the previous source revision pixel-for-pixel at 440x640 and 340x460. New connection dialog and review state were visually inspected using synthetic data. Existing design, typography, spacing, border and resize behavior remain.
- Impeccable detector emitted advisory token/schema mismatches against the older design record; this was not a clean detector result. No unrelated design migration was performed.
- Frozen GUI verification passed: startup, SQLite, external-result refresh, compact dimensions and bundled icon, using a disposable profile with no real data or startup writes.
- Frozen agent executable completed a real read/claim/report round trip and updated a synthetic TODO projection.
- Setup archive payload hashes match the tested binaries. Installer tests copied both tools and requested two shortcuts in a mocked profile. A real-profile installation of this new setup was not performed during verification.
- Graphify AST update: 278 nodes, 536 edges, 17 communities; no LLM/API used. Generated output remains ignored.

### Local build artifacts

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist_next/TaskFlow.exe | 56291837 | e7d849edf564c6231b728de926104cc55e40c15900dc87a58aec5a4d54a8693b |
| dist_agent/TaskFlowAgent.exe | 9607153 | 5250ee2d246fd5ff6fb751ef5ed49c152b9a377208e10b68ddbb07e0227d9d56 |
| dist_installer/TaskFlowSetup.exe | 80842175 | ce290b807acf0e4e07c0cbf14a7ffeff6bdaaaeac24930565b6ef71e59f61e2e |

Synthetic verification files are local under build/agent-qa and are ignored. Public screenshots use demo data only. Historical handoff revisions remain in Git; this public document contains no personal workstation paths or process details.

### Use / next action

Close the previous desktop app through the tray Exit action, run the new setup, and bind each project once through the project menu. Install the shared taskflow skill once, then request that project's pending tasks in ordinary language. The copied prompt remains an optional fallback. Real user tasks have not been migrated by test runs. See docs/AGENT_BRIDGE.md for details and rollback limitations.

## Windows CI follow-up

Run 37274333096 passed all 28 tests and built app, agent and installer, then failed when the installer build script printed a Turkish character through the runner's cp1252 console. The success message was changed to ASCII. This changes build logging only; published runtime binaries and verified hashes remain valid. A new clean Windows run is required before claiming CI completion.

### CI closure

Windows run 37274830026 succeeded at source commit 1972606: all 28 tests, agent build, desktop build, installer build and artifact upload passed. The earlier cp1252 logging failure is closed. Public v1.1.0 assets retain the verified local SHA256 digests listed above; the logging-only follow-up does not alter runtime payloads.

## 2026-10-05: shared TaskFlow skill

The user should not have to paste bridge instructions for every project or chat.
skills/taskflow is a shared local Windows skill for natural-language task batches.
Its PowerShell resolver discovers the installed bridge and existing desktop store,
then resolves one exact named project or the current repository's saved binding.
Missing/unmigrated stores, unknown or unbound projects and unavailable repositories
fail without creating another store or guessing a project.

Codex and Claude Code user-scope junctions and thin Codex/Claude/Gemini instruction
routes were installed on the current workstation. Existing global instruction
bytes were preserved, with verified backups. The source and installed skill hashes
match. Gemini uses an instruction pointer, not an unverified native skill catalog.
Local-file discovery does not imply access from cloud sessions.

Verification: all 38 unit/integration tests passed, including 10 new resolver and
bridge-round-trip checks with disposable stores. The skill-creator validator passed.
The existing installed agent resolved a real saved project connection without
claiming tasks. The installed skill and frozen bridge also passed discovery,
list, claim, report and TODO projection checks in a disposable demo profile.
Graphify AST update completed: 303 nodes, 583 edges, 20 communities; no API. No real project tasks were executed during skill installation.
The main application, agent binary and installer payloads are unchanged; no app
reinstall is required. Windows CI now includes the new skill tests; its result for
this change must be recorded separately when available.

Use: after one-time project binding and skill setup, ask the local agent
"TaskFlow'da bekleyen Demo gorevlerini yap". Status-only requests do not execute
tasks. Explicit batches still obey the real repository's instructions, exclusive
claims, evidence requirements and review states. See docs/AGENT_BRIDGE.md.

### Shared skill Windows path follow-up

Windows CI 37282095520 ran all 38 tests: 36 passed and 2 path assertions failed
because the runner's temporary profile used RUNNER~1 while PowerShell returned
the same files under the long profile name. Discovery and bridge execution worked.
Database/repository assertions now verify actual filesystem identity with samefile,
retaining the selected-store checks across Windows short/long path aliases.
A new Windows run is required before claiming CI closure for this change.

### Shared skill CI closure

Windows run 37282414754 succeeded at 24faebb: all 38 tests, bridge/app/installer
builds and artifact upload passed. The short/long path assertion failure is closed.
Latest Graphify AST map has 304 nodes, 584 edges and 20 communities. This closeout
changes documentation only; the tested source and installed skill remain unchanged.

## 2026-10-05: reversible archives and delivery-aware results

Completed tasks now leave the active list through archiving. Archive entries retain
IDs, notes, completion dates, results and report history; restoring returns the
completed task without requeueing it. Project and overflow menus open the archive.
The footer action uses a short label at the minimum window width.

Verified local work is labeled separately from verified publication. Reports accept
local, published or not_applicable delivery scope; new reports default to local.
Legacy task payloads and their unknown delivery scope are preserved. Publication
records require evidence, a current revision and the mapped project/repo, and never
perform deployment. User-review tasks remain unticked even if publication is recorded.
Requeueing resets current delivery scope while retaining its historical evidence.

An additive SQLite event journal retains results across task deletion and project
unbinding. Existing reports are imported once without altering task payloads or
settings. Optional TASKFLOW_HISTORY.md projection preserves manual notes and uses
project UUID markers. The active TODO view excludes archives. Projection errors
preserve the primary data and can be retried without duplicate events. This journal
does not replace repo handoff or private project closeout. Previously deleted results
cannot be recovered. Old app versions do not understand archives; do not use old and
new versions simultaneously with the same store.

Verification:
- All 51 tests passed, including 13 archive/delivery/history regression checks.
- Shared skill validation passed; source and both installed skill junction hashes match.
- The resolver detects delivery support through help, retaining old-bridge compatibility.
- At 440x640 and 340x460 the main content matches the prior revision pixel-for-pixel;
  the intentionally renamed footer action is excluded from that comparison. Archive
  dialog and minimum-width action were visually inspected with synthetic data.
- Frozen application and agent passed the delivery/archive/restore/history lifecycle
  with disposable stores. No real tasks, bindings, startup settings or running app
  were altered. Real-profile installation is not claimed.
- Installer payload hashes match the tested binaries. The actual extracted payloads
  were copied into a disposable installation; shortcut requests were mocked.
- Graphify AST update: 340 nodes, 689 edges, 20 communities; generated output stays
  ignored and no API/LLM was used. Community labels used the deterministic hub fallback.
- Windows CI includes these tests and frozen GUI verification; fresh CI result pending.

Local verified artifacts:
| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist_next/TaskFlow.exe | 56301346 | afdaa67f73812873021976592f737dee59a3b5408fc8bf6527f12f54e2c7d311 |
| dist_agent/TaskFlowAgent.exe | 9613019 | 8dca8d9fe5041fb47c1e9f460d5bcf02c37eed59c16fe9266094196ca0f9d43f |
| dist_installer/TaskFlowSetup.exe | 80857684 | df0b6aa748445b4c72807a814890cdd8237ffe3bc447bcb180f0424bae0dcd8c |

Use the new setup after exiting the old app through the tray. Existing local data
and saved project connections are retained. Shared skill updates are already visible
through the installed junctions; the new runtime features require the new setup.

### Archive release Windows CI closure

Windows run 37309070137 succeeded at source commit 74c0354: all 51 tests,
agent/application/installer builds, frozen GUI archive/delivery/restore verification,
artifact upload and tag-release publishing passed. This closes the pending CI
check for the archive feature. Runtime artifacts retain the local frozen-check
and installer-payload evidence listed above; the real user installation remains
an explicit setup step.

## 2026-10-21: real-profile v1.2.0 installation

The v1.2.0 setup was installed in a real user profile on a fresh Windows 11
workstation with no previous TaskFlow installation or data. The setup came from
the v1.2.0 GitHub Release (tag 74c0354). Its size and SHA256 matched the verified
TaskFlowSetup.exe listed above. The setup is unsigned.

Verification:
- The setup exited with code 0. The installed TaskFlow.exe and TaskFlowAgent.exe
  match the verified digests listed above.
- The desktop and Start menu shortcuts point to the installed application.
- On first launch the app created a new SQLite store, opened at 440x640 (96 DPI),
  responded, and its startup log showed no errors. There were no existing tasks
  or settings to migrate.
- As designed, the first launch added the per-user startup entry with
  --minimized. Automatic start after a reboot has not been observed yet.
- The installed bridge was run with --help only; no tasks were listed, claimed
  or reported. The Claude Code junction for the shared skill already points to
  the repository skill.
- No source code or runtime payload changed, so Graphify was not rerun.

Next: on this workstation, bind each project once through the project menu.

Correction: that setup was started from inside the Claude desktop app's package
context. Windows redirected the new roaming TaskFlow folder into the package's
private cache, so the "new SQLite store" above was that redirected copy, not the
user's real profile store. The installed program files and shortcuts were real.

## 2026-10-24: task menu clicks swallowed at the window edge

User report: task edit and delete did not work in the installed app. Cause: the
application-wide resize filter mapped every mouse press, including presses in
popup menus and dialogs, into main-window coordinates. On a real screen the task
menu opens across the window's right 16px resize catchment, and that band covers
the "Görevi düzenle" / "Görevi sil" labels, so those presses started a resize and
the menu stayed open. The task store was not involved. The filter now handles only
events whose target belongs to the main window; edge resizing over the window's
own children is unchanged.

Verification:
- A real-screen probe with a disposable store found presses swallowed in every
  task menu row before the fix and none after it.
- New regression test fails on the old filter and passes with the fix; it also
  checks that the edge catchment still starts a resize. All 52 tests passed.
- Frozen --verify-build passed with disposable data. Installer payloads match the
  built binaries and the packaged app_gui contains the fix. The frozen agent read
  a disposable store.
- The new setup replaced the installed app on the real profile (launched through
  Explorer, outside the package context). The app restarted at 440x640 and the
  redirected copy was not touched. The real store was not read by the agent.
- The user confirmed that edit and delete now work in the installed app.
  Manual edge resizing has not been confirmed.
- Graphify output does not exist on this workstation, so it was not updated.

Local build (PyInstaller 6.22.3; the legacy runtime DLL backup is absent here,
so sizes differ from v1.2.0):
| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 39568715 | e9f9f21f2d2c3825b24ca183248751712dc29f0fad5b76989ba9ac3aa85f9eb0 |
| dist_agent/TaskFlowAgent.exe | 8381657 | cb5492c83a9033850d2c2df3f014af9dda48ed7dc818adb3f6a254a99101f934 |
| dist_installer/TaskFlowSetup.exe | 59006161 | 01beaa07800d1a4233ac3e69315d84e0998071b3c6e46c9f57d79f3184a91f41 |

Not published: no tag or GitHub Release was created.

### Task menu fix Windows CI closure

Windows run 41018666654 (manual dispatch) succeeded at b3dfb4c: all 52 tests,
including the new menu-edge regression test, agent/application/installer builds,
frozen GUI verification and artifact upload passed. Release asset attachment was
skipped because this was not a tag build.

## 2026-10-28: local build and installation of b3dfb4c

The checkout was fast-forwarded to origin/master (b3dfb4c, includes the task
menu fix). Build dependencies were installed (PyInstaller 6.22.3). There was no
previous installation or data store on this workstation.

Verification:
- All 52 tests passed with QT_QPA_PLATFORM=offscreen.
- Frozen --verify-build passed with disposable data; the frozen agent ran --help.
- The setup was launched through Explorer, outside the Claude desktop package
  context. Installed TaskFlow.exe and TaskFlowAgent.exe match the built digests.
  The desktop and Start menu shortcuts point to the installed app. The real
  %APPDATA%\TaskFlow\data.sqlite3 was created; the package's redirected folder
  holds only the verify-build startup log. The per-user startup entry with
  --minimized was added.
- The app process responds and its main window is 440x640. When checked it was
  hidden to the tray; the user has not visually confirmed it yet.
- No projects were bound and the bridge did not read the real store.
- Graphify was not rerun because no source code changed.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 39567664 | 8bc8c76a16b4da07ddedc0238c4caa67f132ed0a0648b42ccb59cd2107d4626b |
| dist_agent/TaskFlowAgent.exe | 8381726 | b6564aca26d07150c7c506064a9fff766f6918f9efcfe21fdc6ef88deaf210b2 |
| dist_installer/TaskFlowSetup.exe | 59004400 | 5a274318b6dabccbd7cf2f46119754031d22866c373b41166f7ee33adcfca5b1 |

Not published: no tag or GitHub Release was created.

## 2026-11-17: cloud sync design and stable project ids

The user wants tasks and notes to match across three Windows PCs and chose
Supabase (free plan) over a file-sync folder. docs/CLOUD_SYNC.md records the
design: local SQLite stays primary and offline-capable, cloud sync is optional,
revisions become shared across devices, conflicts use a three-way field merge,
and repo/OZI bindings and window settings stay device-local.

Step 1 is implemented: every project has a stable id in the additive
`project_ids` table (the v1 `projects` layout is unchanged). Bound projects
reuse their binding `project_id`, so TODO.md and history markers do not change.
Journal events now carry the project id even without a binding; older NULL
events are attached once (`journal_project_ids` meta flag). `TaskFlowAgent
projects` also prints `id`.

Verification:
- All 55 tests passed with QT_QPA_PLATFORM=offscreen, including three new
  project-id tests. Two of them fail on the previous store code.
- No build or installation was made for this change. The real store was not
  opened.

Next: step 2, the sync core tested against a fake server and two disposable
stores. No Supabase project or account exists yet.

## 2026-11-18: sync core (step 2)

task_sync.py adds SyncEngine and MemoryServer, the reference server contract
(pull by cursor, push with base revision, idempotent event push). Nothing in
the app or bridge imports it yet, so packaged builds are unchanged.

- Local state: `sync_base` (last server version per record), `sync_events`
  (journal entries known to the server), meta `sync_cursor`. Dirty records are
  found by comparing the local cloud form with the base, so no change queue.
- Tasks merge three ways; the claim/status/result fields merge as one group.
  The server version wins a same-field conflict and the local version is kept
  as a `sync_conflict` journal event (a lost claim alone is not journaled).
  A real merge bumps the revision and requeues an in_progress claim, matching
  local edit semantics. Deletion wins over a concurrent edit.
- Projects: an unsynced same-name local project adopts the cloud id (events,
  binding id and OZI markers move); remote renames and deletions apply locally;
  bindings and settings never leave the device.

Verification: 67 tests passed with QT_QPA_PLATFORM=offscreen, including 12 new
two-store sync tests (field merge, conflicts, competing claims, delete vs edit,
archive/restore, adoption with markers, rename/delete, device-local data,
offline, quiet repeat sync). test_task_sync was added to README and CI. No
build, installation or real-store access.

Known gaps for later steps: a corrupt OZI marker during a remote project
delete aborts that pull until fixed; claims are authoritative only after sync.
Next: step 3, the Supabase schema, RLS and versioned push function.

## 2026-11-18: Supabase schema and client (step 3)

- supabase/taskflow_schema.sql: taskflow_records, taskflow_events and a
  per-user taskflow_cursors row. RLS allows reading own rows only; direct table
  writes are revoked. security definer functions (empty search_path) check
  auth.uid(): taskflow_push_many (base-revision check, max 200),
  taskflow_push_events (idempotent, max 500), taskflow_pull (paged by seq).
  Seq is taken from the locked cursor row, so seq order equals commit order.
- SyncEngine contract changed from push to push_many with paged pull; the
  MemoryServer reference follows it.
- supabase_sync.py: SupabaseClient (stdlib only) with email-code sign-in
  (/auth/v1/otp, /auth/v1/verify, refresh token grant), one refresh-and-retry
  on 401/403, https-only URL, secret keys rejected. `python supabase_sync.py
  check` runs a two-store round trip against a real project; the user types the
  emailed code.
- docs/SUPABASE_SETUP.md: user setup steps (project, SQL, Magic Link template
  with {{ .Token }}, publishable key, check command).

Verification: 75 tests passed with QT_QPA_PLATFORM=offscreen, including a
batching/paging sync test and 7 client tests against a fake HTTP backend.
test_supabase_sync was added to README and CI.

Not verified: the SQL has not run on a real Postgres (no local server; a SQL
parser install was not permitted), and the auth endpoints have only been
exercised against the fake backend. Both are checked by the setup guide's check
command once the user creates the project. No build or installation.
Next: user creates the Supabase project and runs the check; then step 4.

## 2026-11-24: real Supabase project and email-link sign-in

- Email templates cannot be edited on the free plan without custom SMTP, so
  the 6-digit code flow was replaced. supabase_sync.py now uses the default
  magic link with PKCE: send_link (S256 challenge, redirect_to) and finish_link
  (grant_type=pkce). LinkCallback is a one-shot receiver on
  127.0.0.1:47615/taskflow-auth that returns the code or the link error and
  always closes.
- A real project was created by the user (free plan, Central EU Frankfurt). The
  schema ran in the SQL editor and was checked: functions are security definer,
  authenticated can execute and anon cannot, taskflow_next_seq is not callable
  by clients, RLS is on, authenticated has no direct insert. Redirect URL
  `http://127.0.0.1:47615/**` was added; Site URL left as default. The project
  URL and keys are not stored in this repository.
- docs/SUPABASE_SETUP.md and docs/CLOUD_SYNC.md describe the link flow, the
  redirect URL, region choice and new failure messages.

Verification: `python supabase_sync.py check` against the real project printed
"Supabase senkron denemesi başarılı" after the user opened the emailed link on
this PC (real sign-in, push, pull, two-store merge, delete). 77 tests passed
with QT_QPA_PLATFORM=offscreen (9 client tests incl. PKCE and the callback).
No build or installation.
Next: step 4 (GUI sync settings, sign-in, Credential Manager session,
pre-sync backup, background sync, status, sync before bridge claims).

## 2026-11-24: cloud sync in the app and the bridge (step 4)

- cloud_sync.py: CloudSync runs one sync of a store and returns a status
  (off, signed_out, offline, ok) instead of raising. Config (url, publishable
  key, email, enabled) lives in the device-only settings table under
  `cloud_sync`. The session goes to Windows Credential Manager (ctypes
  CredWriteW/CredReadW, target `TaskFlow Supabase <host>`), never to the DB.
  A file lock (`data.sqlite3.sync.lock`) allows one sync per store across the
  app and the bridge, so a rotated refresh token is never reused. The first
  sync writes `data.sqlite3.pre-sync.bak` with the SQLite backup API and
  never replaces an existing backup. A rejected refresh token (400/401) clears
  the session; network errors keep it.
- supabase_sync.py: refresh failures with 400 are SupabaseAuthError;
  LinkCallback.cancel() stops a pending sign-in.
- app_gui.py: CloudSyncDialog (address, key, email, sign-in link, turn off),
  opened from the "..." menu and the tray menu. A background thread syncs
  30 s periodically and right after any change of the store's change counter
  (GUI edits and bridge results); the window picks results up through
  reload_if_changed. The status cloud replaces the decorative footer sparkle
  only while sync is on, because an extra footer button truncated
  "Tamamlananları Arşivle" at the default 440 px width.
- taskflow_agent.py: when sync is on for the store, list/claim sync first and
  claim/report/publish sync afterwards; failures become sync_warnings and
  never block local work. The bridge's no-network note now names this one
  exception.
- Docs: README, CLOUD_SYNC, SUPABASE_SETUP (joining a computer), AGENT_BRIDGE.

Verification: 86 tests passed with QT_QPA_PLATFORM=offscreen, including 9 new
test_cloud_sync tests (fake Supabase, two stores, bridge claim lost to another
computer, offline bridge warning, backup once, revoked vs offline session,
store lock, window status and push after a GUI edit, a real Credential Manager
round trip under a unique test target that is deleted). Offscreen renders
checked the footer at 440 and 340 px and the dialog. test_cloud_sync added to
README and CI.

Not verified: the GUI sign-in against the real project (only the CLI check
was run against it), and no build, bridge build, installer or installation.
Next: build and install on this PC, sign in from the app, then join the other
two computers.

## 2026-11-25: local build and installation of a1a4f90

Verification:
- Bridge, app and installer built from a clean a1a4f90 checkout (all exit 0).
- Frozen `TaskFlow.exe --verify-build` passed with disposable data.
- Frozen `TaskFlowAgent.exe list` on a temporary store with cloud sync on and
  no stored session returned the task plus the warning "Bulut senkronu için
  yeniden giriş yapın": cloud_sync is bundled, Credential Manager is read and
  no network request is made without a session.
- The running app was closed, the setup was launched through Explorer, and
  the installed TaskFlow.exe and TaskFlowAgent.exe match the built digests.
  The installed app restarted, responds and shows its TaskFlow window.
- The store and log read from this session showed the same contents before
  and after (no tasks); this session may see the Claude package's redirected
  AppData view, so the real store was not independently inspected.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 40232565 | 72ee98f07958641a7485342e0e6e9077f92235fcdfeed3ee5cb944fe73d8b2ae |
| dist_agent/TaskFlowAgent.exe | 9133686 | 53c545228f01ede5c09d8f9b7dcdf5e51a59a6d8b1521c77847c52458fd716f2 |
| dist_installer/TaskFlowSetup.exe | 60416587 | 13f6f25834d93bcd41b2e2bba9989d3eab74c931879d0c30d8fdc38dcf35a16f |

Real project, 2026-11-26: the user signed in from the installed app's Bulut
senkronu window by email link. Credential Manager holds
`TaskFlow Supabase <project host>` (user TaskFlow) and the account is listed
in Supabase Auth. A task the user then added in the app appeared in
taskflow_records (kind task, revision 1, not deleted), so the background push
works. The second computer's first join (next section) received this
project-less task created at 17:18, so the pull side is confirmed too.
Not published: no tag or GitHub Release.

## 2026-11-26: cloud version installed on a PC with existing data

This workstation had the 2026-10-24 build (task menu fix, no cloud code) and a
real store with existing projects and tasks. The checkout was fast-forwarded to
a1a4f90.

Data safety:
- Before any build or install, the real roaming TaskFlow folder was copied
  outside AppData (the Claude desktop package context redirects AppData, so the
  copy ran through Explorer). The copy passed integrity_check: 7 projects,
  122 tasks, 230 journal events, no bindings.
- Dry run on a copy of that backup with the new code: additive migration, sync
  to MemoryServer, then an empty second store joined. Both stores held the same
  7 projects, 122 tasks and 230 events with equal task content, and a repeat
  sync was quiet.

Build: all 86 tests passed with QT_QPA_PLATFORM=offscreen. Frozen --verify-build
passed with disposable data. Installer payloads match the built binaries, and
both executables package cloud_sync, supabase_sync and task_sync. The frozen
agent read a copy of the backup.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 40231117 | 216c81df4e36fc59f24f1f4c73994f0a538189c732507d06a9777ace618680bf |
| dist_agent/TaskFlowAgent.exe | 9134460 | 3a64c730138c64647c2464db0165ba92acc674d1f95becbe94989f1a148951b2 |
| dist_installer/TaskFlowSetup.exe | 60416743 | c49ebfa0844ed9c83ada130f7f146157ad0169f91e50d89e03be929391ee8336 |

Installation and first join (real profile):
- The setup ran through Explorer with the app closed; installed files match the
  digests above. After first launch the migrated store had project_ids for all
  7 projects, the same task content fingerprint as the backup and 230 events.
- The user entered the Supabase settings and signed in from the GUI with the
  emailed link. This is the first GUI sign-in against the real project. The
  session is stored under a `TaskFlow Supabase <host>` Credential Manager
  target; `data.sqlite3.pre-sync.bak` was written and matches the backup content.
- After the first sync (read from a copy of the live store, no bulk use of the
  session): 123 tasks and 7 projects, all with a server-confirmed sync_base, no
  local differences from it, and 231 of 231 events known to the server. None of
  the 122 original tasks was removed or changed and no project id changed. One
  pending task without a project, created at 17:18 by another computer, arrived
  from the cloud, as did two tombstones from the earlier check command.
- Not verified: the cloud rows were not queried directly; the evidence is the
  local server-confirmed state. The status icon color was not checked visually.
  No project bindings exist on this PC yet.

Next: join the remaining computer, then bind projects on each PC as needed.
Not published: no tag or GitHub Release was created.

## 2026-11-27: UX critique P0/P1 fixes, local build and installation

An Impeccable dual-agent UX critique of the shipped `440x640` interface surfaced P0 interaction bugs and P1 daily-use gaps. Fixes were implemented on a branch, live-tested by the user, fast-forward merged to `master` (`d40027b`), built and installed on this PC.

### Summary of changes (`d40027b`)

- **P0 interaction reliability (`app_gui.py`):** Card menus and edit dialogs are now parented to the main window (`self.window()`), and the 1.5s `_poll_external_changes()` refresh defers while any modal dialog or popup menu is active. Frameless `eventFilter` resizing now handles active resize moves/releases outside `self.rect()` so outward drags work continuously and releases outside the window never leave resize stuck. `ModernDialog` modals are draggable. Vertical scroll position is preserved across task edits/toggles; selecting a scrolled project tab updates styles in place and scrolls the active tab into view; dragged tabs clear their pressed state on pan release.
- **Compact `440x640` / `340x460` layout (`app_gui.py`):** Existing task notes stay visible at all widths via a compact note pill; active tasks sort above completed tasks in the GUI list; card padding/spacing is tightened and the redundant `QSizeGrip` is removed; `clear_btn` switches to `'Arşivle'` below `436px` (eliminating `400-428px` overflow); below `385px` the subtitle hides and `Proje Ekle` collapses to an icon button so `340x460` has zero header/footer clipping; extra-long unbroken tokens insert zero-width break points for wrapping.
- **Daily controls & window lifecycle (`task_manager.py`, `app_gui.py`, `main.py`):** Added `move_task_project` (`Projeye taşı`), `rename_project` (`Projeyi yeniden adlandır`, preserving stable `project_ids` and journal history), `unbind_project` (`Bağlantıyı kaldır`), Windows autostart toggle (`Windows ile başlat`) in the app and tray menus, a 6-second non-blocking Undo bar + `Ctrl+Z` (`restore_deleted_task`) after task deletion, published-task uncheck confirmation, `Ctrl+N` / `Ctrl+Shift+S` shortcuts, sane `Esc` (clears/blurs input before hiding), single-click tray toggle (`Trigger` only), persisted user window geometry, and `QLocalServer` single-instance raise-to-front on relaunch.
- **Progressive Agent disclosure, semantic status pills & dialogs (`app_gui.py`, `taskflow_visuals.py`):** Agent/publication card menu items appear only for bound projects or tasks already carrying agent status/results/delivery. `in_progress`, `needs_review`, `blocked` and `published` states render with distinct color pills and vector icons while keeping dates visible. Unified `DIALOG_STYLE` and dark scrollbars across all dialogs, WCAG >= 4.5:1 primary/destructive button contrast, visible input focus ring, unmistakably disabled Add button, `"Kaydet"` submit labels on edit dialogs, multiline note editor (`Ctrl+Enter`), single-button info alerts, project labels in `Arşiv · Tümü`, `Onayla ve tamamla` / `Tekrar sıraya al` inside `Agent sonucu` for `needs_review`, and a `Şimdi eşitle` button in `CloudSyncDialog` (with `cloud_timer` stopping on `signed_out`).

### Verification

- All 90 tests passed with `QT_QPA_PLATFORM=offscreen`, including 4 new P0/P1 regression tests covering deferred poll during modal dialogs, outward edge resize & outside release, scroll & far-tab preservation, Escape/Undo/move/rename/unbind, and `400x640`/`340x460` layout non-clipping.
- Offscreen visual renders at `440x640`, `400x640`, `340x460` and all updated dialogs were inspected with zero clipping.
- Built agent bridge, desktop application and setup installer cleanly. Frozen `dist/TaskFlow.exe --verify-build` passed (`ok: true`, all 8 checks) and `dist_agent/TaskFlowAgent.exe --help` exited 0.
- Setup ran through Explorer; installed `TaskFlow.exe` and `TaskFlowAgent.exe` match the built SHA256 digests below.
- Graphify AST update completed: 670 nodes, 1782 edges; no API/LLM used.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 41947297 | aab03cb25365cc10dcebbbe9e488253f13b7473b2912067ae93ba19e8fc84ccf |
| dist_agent/TaskFlowAgent.exe | 9135071 | b2d0ff806a10ddc42bbbfc9de87ce7b4e9ecb2bba6dc76720b7eb8913c2ac543 |
| dist_installer/TaskFlowSetup.exe | 62129884 | bb9861897bc64af399c64b7a7b86c8f35efe9bc84af613889e508cf83cbff395 |

Not published: no tag or GitHub Release was created.

## 2026-11-27: update of the cloud-joined PC with existing data to 8ccc757

The workstation from the 2026-11-26 first join was fast-forwarded to 8ccc757.
Before building, the real roaming TaskFlow folder was copied outside AppData
through Explorer: integrity ok, 8 projects, 133 tasks, 256 events, cloud sync
on, every record server-confirmed and no pending local change.

Verification: all 90 tests passed with QT_QPA_PLATFORM=offscreen; frozen
--verify-build passed; installer payloads match the built binaries and both
executables package the sync modules. The setup ran through Explorer with the
app closed; installed files match the digests below and the app restarted and
responds. A copy of the live store afterwards passed integrity_check and had
the same 8 projects, 133 tasks and task content as the backup, no removed or
changed task, unchanged project ids, and all records still server-confirmed.
Not checked: the new UX changes on this PC by hand, and the status icon color.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist/TaskFlow.exe | 41948087 | 918fcbc97bf5381a57012439d601463c3b39c667639b4cec734edc52329960a6 |
| dist_agent/TaskFlowAgent.exe | 9136137 | 21fcaffb209613e062d7dc2dbc0c3ac9fbbaeffc68c24253c4409136d968df16 |
| dist_installer/TaskFlowSetup.exe | 62129475 | cc952b5d67555fcee3cbf0e56b2cec546aee34fc25954d37c328ee501a754779 |

Not published: no tag or GitHub Release was created.

## 2026-12-22: board, add and done for a personal assistant; quality gate

Branch `ozi/asistan-koprusu-2026-12` from `origin/master` 538aefa. Merged into `master` and
pushed on 2026-12-26. The agent below was installed on one computer on 2026-12-22. Not released:
no tag or GitHub Release.

- `aff7172` adds the quality gate (`ozi-gate.cmd`): compile check, the seven CI test
  modules with a redirected `%APPDATA%`, gitleaks, and bandit and Semgrep on changed files.
- `a45704d` adds `THREAT_MODEL.md`.
- `6bb29bc` adds three bridge commands that need no repository binding: `board` (open
  tasks of all projects), `add` (existing project only, refuses an open duplicate title)
  and `done` (ticks like the app, never reopens). Existing commands are unchanged; `list`
  on an unbound project still refuses. See docs/AGENT_BRIDGE.md.
- The journal marks these changes with `via: bridge` inside the event payload and uses one
  new event kind, `added`. No database schema, SQL or sync call changed. An older client
  shows the raw word `added` in `TASKFLOW_HISTORY.md`.
- `done` needs a project name, so a task without a project can be read but not ticked.

Verification:
- 90 tests passed before the change, 104 after (12 new bridge tests, 2 new cloud sync tests),
  with QT_QPA_PLATFORM=offscreen and temporary stores. Removing one guard at a time (completed,
  in progress, revision, sync before, sync after, i/ı folding) made tests fail in all six cases.
- The previous release's sync code pulled the new task and events from MemoryServer, exported
  the history and pushed its own change back; the new code read it. Not run against Supabase.
- History scan: gitleaks found nothing in the 34 commits before this branch.
- The built agent did add, refused duplicate, board, done, repeated done and board on a
  temporary store through Windows PowerShell 5.1. Without `--db` it chose
  `%APPDATA%\TaskFlow\data.sqlite3` (redirected to a temporary folder).
- A read of a copy of a real store, with cloud sync removed from the copy, returned the seven
  allowed fields only. No command, test or sync ran against the real store.
- The desktop application and the setup were not rebuilt.

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| dist_agent/TaskFlowAgent.exe | 9139547 | 63ced1afceea440cc9b74850423f2c1b21b98e4902bc60062461d4de50496ef7 |

Checked on 2026-12-22 from the assistant's own session: `add` and `done` changed the store the
desktop app uses.

Next: install the new agent on the other computers. An app installed as a Windows package may see
a redirected `%APPDATA%`.
