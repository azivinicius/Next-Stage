    # Decisions

Newest first. Each entry: what was decided, why, and when to revisit it.
## 2026-12-16: Schema conventions live in the database

A trigger, not application code, fills `version`, `server_seq` and `updated_at`, so no endpoint can forget them. A `CHECK` rejects any id that is not UUIDv7. Rules: `docs/schema-conventions.md`.

## 2026-12-16 · Everything in the repository is in English
Code, comments, test names, docs and commits. Only the text users see on
screen is in Portuguese.

## 2026-12-16 · ktlint keeps its own Kotlin version
Spring forces the project's Kotlin (2.4.21) onto everything, which breaks ktlint.
The rule is at the end of `backend/build.gradle.kts`.
Revisit: when ktlint supports Kotlin 2.4.

## 2026-12-16 · analyzer pinned to 14.5.0
`build_runner` 2.17.1 crashes with `analyzer` 14.8.0.
Revisit: on the next `build_runner` release, try `flutter pub remove analyzer`.

## 2026-12-16 · Working name: Next Stage
App ID: `br.nextstage.next_stage`. Backend and database keep `dietatreino`.
Revisit: search the trademark at INPI before the first Google Play upload
(sprint 8), because the ID can't change after publishing.

## 2026-12-15 · PostgreSQL 18 everywhere
It has native `uuidv7()`. Local Docker and tests use the same version.
