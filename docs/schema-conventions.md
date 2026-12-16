# Schema conventions (PostgreSQL 18)

These rules apply to every table created from V2 on. `V1__conventions.sql` creates the shared parts (`ops.change_seq` and `ops.stamp_change()`), and `SchemaConventionsTest.kt` proves that the database enforces them.

## Rules

1. **Primary key:** `id uuid PRIMARY KEY CHECK (uuid_extract_version(id) = 7)`.
   - User records: the phone generates the UUIDv7, so the column has no `DEFAULT`. The same record sent twice is still one record.
   - Server-only tables: `DEFAULT uuidv7()`.
2. **Owner:** `user_id uuid NOT NULL`, with a foreign key to `identity.users`. The value comes from the JWT, never from the request body. Row-Level Security comes in sprint 16.
3. **Time:** `local_date date` is the user's day in their own time zone; `recorded_at timestamptz` is the instant. Both come from the phone, and the server never derives one from the other.
4. **Sync columns:** `version`, `server_seq`, `created_at`, `updated_at` and `deleted_at`, plus the `ops.stamp_change()` trigger. The trigger fills `version`, `server_seq` and `updated_at`; application code never sets them.
5. **Editing:** `UPDATE ... WHERE id = ? AND version = ?`, using the version the device last saw. Zero rows changed means a conflict.
6. **Deleting:** set `deleted_at`. Rows are physically deleted only when an account is deleted.
7. **Indexes:** `(user_id, local_date)` for the screens and `(user_id, server_seq)` for the pull. On workout session tables, `(user_id, local_date)` is never `UNIQUE`: one day can hold cardio, abs + stretching and strength training.
8. **Units:** stored in one canonical unit, named in the column: `weight_kg`, `waist_cm`, `energy_kcal`, `duration_min`. Conversion happens only on screen.
9. **Constraints:** plausible ranges go in a `CHECK` (weight 30–300 kg, RIR 0–10). Use `NOT NULL` and foreign keys wherever possible.
10. **Names:** English, `snake_case`, plural table names, one schema per module (`identity`, `profile`, `tracking`...).
11. **Migrations:** `V<n>__<description>.sql`. Never edit a migration that has already been applied. Make an incompatible change in two steps: expand, then contract.

## Synced table template

```sql
CREATE TABLE tracking.measurements (
    id          uuid         PRIMARY KEY CHECK (uuid_extract_version(id) = 7),
    user_id     uuid         NOT NULL REFERENCES identity.users (id),
    local_date  date         NOT NULL,
    recorded_at timestamptz  NOT NULL,
    weight_kg   numeric(5,2) CHECK (weight_kg BETWEEN 30 AND 300),
    version     integer      NOT NULL,
    server_seq  bigint       NOT NULL,
    created_at  timestamptz  NOT NULL DEFAULT now(),
    updated_at  timestamptz  NOT NULL,
    deleted_at  timestamptz
);
CREATE INDEX ON tracking.measurements (user_id, local_date);
CREATE INDEX ON tracking.measurements (user_id, server_seq);
CREATE TRIGGER stamp_change BEFORE INSERT OR UPDATE ON tracking.measurements
    FOR EACH ROW EXECUTE FUNCTION ops.stamp_change();
```

## Open issue, to solve in sprint 7

Two transactions can take `server_seq` 10 and 11 and commit in the opposite order. A pull that runs between the two commits sees 11, moves the cursor past 10 and never returns it. The sync sequence diagram must pick a fix, such as serializing each user's writes with `pg_advisory_xact_lock`.
