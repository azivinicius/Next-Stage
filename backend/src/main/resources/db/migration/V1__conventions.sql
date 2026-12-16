-- V1: what every module shares (see docs/schema-conventions.md).
-- Each module's own tables start at V2.

CREATE SCHEMA IF NOT EXISTS ops;

-- Cursor for GET /sync/pull: an increasing number the server writes on every
-- inserted or changed row (never the phone's clock).
CREATE SEQUENCE ops.change_seq AS bigint;

-- Standard trigger for every synced table:
--   INSERT: version = 1
--   UPDATE: version = previous + 1, and created_at never changes
--   always: updated_at = now() and server_seq = next cursor value
-- A soft delete (deleted_at) is an UPDATE, so it also moves the cursor.
CREATE FUNCTION ops.stamp_change() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        NEW.version    := OLD.version + 1;
        NEW.created_at := OLD.created_at;
    ELSE
        NEW.version := 1;
    END IF;
    NEW.updated_at := now();
    NEW.server_seq := nextval('ops.change_seq');
    RETURN NEW;
END;
$$;
