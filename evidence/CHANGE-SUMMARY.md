# CHANGE SUMMARY — Issue #7: Add public GET /api/ping endpoint

Date: 2026-12-21 (UTC) · Branch: `feat/ping-endpoint` · Application: **IssueTrack Lite**

## Scope

New public, unauthenticated endpoint `GET /api/ping` that returns a simple
liveness payload. No other API behavior was changed.

- Response (HTTP 200):
  ```json
  {"ping": "pong"}
  ```
- No Bearer token / login required (public).

## Code change

`app/api.py` — new `ping()` handler under the existing `/api` router,
placed alongside the `/health` scaffolding:

```python
@router.get("/ping")
def ping():
    return {"ping": "pong"}
```

## Test evidence

- `tests/test_api_integration.py` — new
  `test_ping_public_unauthenticated`: asserts `GET /api/ping` without any
  auth headers returns HTTP 200 and the exact payload `{"ping": "pong"}`.
- Full regression run: **75 passed, 0 failed**, zero regressions
  (`python -m pytest -q`).

---

# CHANGE SUMMARY — Issue #5: Add /api/version metadata endpoint

Date: 2026-11-20 (UTC) · Branch: `feat/version-endpoint` · Application: **IssueTrack Lite**

## Scope

New public, unauthenticated endpoint `GET /api/version` that returns
application version metadata. No other API behavior was changed.

- Response (HTTP 200):
  ```json
  {"app": "IssueTrack Lite", "version": "0.2.4", "status": "active"}
  ```
- No Bearer token / login required (public).

## Code change

`app/api.py` — new `version()` handler under the existing `/api` router,
placed alongside the `/health` scaffolding:

```python
@router.get("/version")
def version():
    return {"app": "IssueTrack Lite", "version": "0.2.4", "status": "active"}
```

## Test evidence

- `tests/test_api_integration.py` — new
  `test_version_public_unauthenticated`: asserts `GET /api/version`
  returns HTTP 200 and the exact payload above.
- Full regression run: all tests pass, zero regressions
  (`python -m pytest -q`).

---

# CHANGE SUMMARY — Issue #1: Enforce Minimum Length & Whitespace Trimming on Issue Title

Date: 2026-11-20 (UTC) · Branch: `feat/issue-1-title-validation` · Application: **IssueTrack Lite**

## Scope

Enforce a minimum issue-title length (3 non-whitespace characters after
stripping leading/trailing whitespace) on issue **create** and **update** so
that tasks cannot be accidentally created with single-character typos or
whitespace-only strings. No other API behavior or product scope was changed.

## Validation rules enforced

| # | Rule | Result |
|---|------|--------|
| 1 | Valid titles (e.g. `Fix login bug`, `API`, `abc`) | Accepted, HTTP 201 (create) / 200 (update) |
| 2 | Empty title (`""`) | Rejected, HTTP 422 `VALIDATION_ERROR` |
| 3 | Whitespace-only title (`"   "`) | Rejected, HTTP 422 `VALIDATION_ERROR` |
| 4 | Title with < 3 characters (`"ab"`) | Rejected, HTTP 422 `VALIDATION_ERROR` |
| 5 | Padded short title (`"  x  "`) | Rejected, HTTP 422 `VALIDATION_ERROR` (leading/trailing whitespace also rejected per existing `validate_str` non-blank rule) |
| 6 | Titles >= 3 chars continue to be accepted | Unchanged behavior preserved |

Endpoints affected:

- `POST /api/workspaces/{workspace_id}/issues`
- `PATCH /api/workspaces/{workspace_id}/issues/{issue_id}`

## Code change

`app/api.py` — minimum-length rule for the `title` field:

- New module-level constant `MIN_ISSUE_TITLE = 3` (next to the existing
  `MAX_ISSUE_TITLE = 200`), so the threshold is explicit and reusable.
- `create_issue`: the `title` validation call was widened from
  `validate_str(payload.title, "title", 1, MAX_ISSUE_TITLE)` to
  `validate_str(payload.title, "title", MIN_ISSUE_TITLE, MAX_ISSUE_TITLE)`.
- `patch_issue`: same widening for the PATCH path, so updates are held to the
  same rule as creates.

The actual enforcement already lives in the shared domain helper
`app/domain.py::validate_str(value, field, min_len, max_len, ...)`, which:

- rejects leading/trailing whitespace (`value != value.strip()`),
- rejects blank/whitespace-only values (`value.strip() == ""`),
- enforces `min_len <= len(value) <= max_len`.

Because the endpoint code already routed through `validate_str`, the only
change needed was widening the `min_len` argument from `1` to `3` (via the
named `MIN_ISSUE_TITLE` constant) at both call sites — no changes to
`app/domain.py`, `app/schemas.py`, or any DB layer were required.

## Test evidence

- `tests/test_unit_domain.py` — new
  `TestValidators::test_issue_title_min_length_rule`: asserts
  `MIN_ISSUE_TITLE == 3`; valid titles (`Fix login bug`, `API`, `abc`) pass
  `validate_str` with the new bounds; `""`, `"   "`, `"ab"`, `"  x  "` are
  all rejected with `Validation`.
- `tests/test_api_integration.py` — new
  `test_issue_title_min_length_validation`: end-to-end coverage over both
  affected endpoints, verifying HTTP 201/200 acceptance for valid titles and
  HTTP 422 `VALIDATION_ERROR` for each rejected case, plus confirmation that
  a rejected PATCH leaves the original title unchanged.
- Existing tests in `tests/test_api_integration.py` that happened to use
  sub-3-character placeholder titles (`"x"`, `"t"`, `"t2"`) in unrelated
  assertions (archived-project 409 check, default-field checks, unknown-project
  404 check, bad-`due_date`/`type`/`priority` 422 checks, past-date 201 check,
  activity-vocabulary test, strict `due_date` test) were updated to valid
  >=3-character titles (`"arched-write"`, `"tst"`, `"new-title"`) so those
  tests exercise exactly the fields they were written to test, without being
  short-circuited by the new title rule. No test assertions about the
  *tested fields* were weakened.
- Full regression run: **66 passed, 0 failed**
  (`python -m pytest tests/ -q`).

## Commits

| SHA | Message |
|-----|---------|
| (this PR) | `feat(issue-1): enforce minimum issue title length of 3 non-whitespace chars` |

## Release candidate status

All 6 validation rules verified at the unit and API-integration level; full
regression suite green (66/66); no unrelated behavior changes.

---

# CHANGE SUMMARY — Issue #9: Replace GitHub Actions CI with local Docker-based gate

Date: 2026-12-21 (UTC) · Branch: `chore/local-ci-gate` · Application: **IssueTrack Lite**

## Scope

Remove all GitHub Actions workflows from the repository and replace the CI
gate with a single-command, reproducible local runner built on Docker
(`python:3.12`). No application behavior was changed.

## Workflow removals (requirement 1)

| Path | Action |
|------|--------|
| `.github/workflows/ci.yml` | Deleted |
| `.github/workflows/openhands-resolver.yml` | Deleted |
| `.github/ISSUE_TEMPLATE/` | **Kept** — plain templates, no Actions dependency |

After this change the repository contains no `.github/workflows/`
directory and no dependency on GitHub Actions.

## New local CI gate (requirement 2)

| File | Purpose |
|------|---------|
| `ci/Dockerfile.ci` | Reproducible gate runner image based on `python:3.12`; installs pinned `requirements.txt`; `CMD` runs the three gates **in the same order as the former `ci.yml`** |
| `ci/run_local_ci.sh` | One-command runner: `docker build` + `docker run`; propagates a non-zero exit code if the build or any gate fails |

One-command invocation (from repo root, on any machine with Docker):

```bash
ci/run_local_ci.sh
```

Gates, executed in order inside the container:

1. `flake8 . --count --select=E9,F63,F7,F82 --show-source --statistics` — 0-errors tolerance
2. `python -m pytest tests/ -v` — must pass 100%
3. `bandit -r app/ -ll`

## Bandit S608 dispositions (requirement 2, gate 3)

Bandit's `hardcoded_sql_expressions` (B608) checker flags three
Medium-severity findings in `app/api.py` that are false positives — the
flagged SQL is built from **fixed, validated fragments** with all user data
passed as bound parameters:

| Location | Why it is safe | Disposition |
|----------|---------------|-------------|
| `PATCH project` UPDATE | Column names come from a closed set of validated payload keys; values bound via `?` | `# nosec` on the `tx.execute(...)` call, with explanatory comment |
| `GET issues` list query | `WHERE` clause assembled only from fixed fragments (`i.workspace_id=?` etc.); all values bound via `params` | `# nosec` on the SQL string, with explanatory comment |
| `PATCH issue` UPDATE | Same closed-set of validated keys; values bound via `?` | `# nosec` on the `tx.execute(...)` call, with explanatory comment |

`bandit -r app/ -ll` now exits 0 (1 Low-severity `assert` finding in
`app/domain.py` remains; it is below the `-ll` (Medium+) reporting threshold).

## Documentation updates (requirement 3)

- `evidence/RUNBOOK-CLEAN-START.md` — new section **5a. Run the local CI
  gate (one command)** documenting `ci/run_local_ci.sh`.
- `evidence/CHANGE-SUMMARY.md` — this entry.

## Test evidence

- Full regression run inside the gate container: **74 passed, 0 failed**
  (`python -m pytest tests/ -v`).
- `flake8` gate: **0 errors**.
- `bandit -r app/ -ll`: **exit 0** after the `# nosec` dispositions above.
- No acceptance criteria or existing tests were modified; no tests were
  disabled.

## Commits

| SHA | Message |
|-----|---------|
| (this PR) | `chore: replace GitHub Actions CI with local Docker-based gate (#9)` |
