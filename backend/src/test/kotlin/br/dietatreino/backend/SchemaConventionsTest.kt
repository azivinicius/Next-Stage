package br.dietatreino.backend

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.assertThrows
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.context.SpringBootTest
import org.springframework.context.annotation.Import
import org.springframework.dao.DataIntegrityViolationException
import org.springframework.jdbc.core.JdbcTemplate
import org.springframework.transaction.annotation.Transactional
import java.util.UUID

// Each test runs in a transaction that is rolled back, so the example table disappears with it.
@Import(TestcontainersConfiguration::class)
@SpringBootTest
@Transactional
class SchemaConventionsTest(
    @Autowired private val jdbc: JdbcTemplate,
) {
    @Test
    fun `trigger controls version and server_seq`() {
        createExampleTable()
        val id = jdbc.queryForObject("SELECT uuidv7()", UUID::class.java)!!

        insertExample(id)
        val created = row(id)
        assertEquals(1, created["version"])

        // Edit with the current version: applied, and both version and cursor move forward.
        val updatedRows = jdbc.update("UPDATE ops.example SET weight_kg = 107.6 WHERE id = ? AND version = 1", id)
        assertEquals(1, updatedRows)
        val edited = row(id)
        assertEquals(2, edited["version"])
        assertTrue((edited["server_seq"] as Long) > (created["server_seq"] as Long))

        // Edit with an old version: conflict, no row changes.
        val staleRows = jdbc.update("UPDATE ops.example SET deleted_at = now() WHERE id = ? AND version = 1", id)
        assertEquals(0, staleRows)

        // A soft delete also moves the cursor, so it reaches the other devices.
        jdbc.update("UPDATE ops.example SET deleted_at = now() WHERE id = ? AND version = 2", id)
        val deleted = row(id)
        assertNotNull(deleted["deleted_at"])
        assertTrue((deleted["server_seq"] as Long) > (edited["server_seq"] as Long))
    }

    @Test
    fun `database rejects an id that is not UUIDv7`() {
        createExampleTable()
        // UUID.randomUUID() returns version 4.
        assertThrows<DataIntegrityViolationException> { insertExample(UUID.randomUUID()) }
    }

    private fun insertExample(id: UUID) {
        jdbc.update(
            "INSERT INTO ops.example (id, user_id, local_date, recorded_at, weight_kg) " +
                "VALUES (?, uuidv7(), DATE '2026-12-16', now(), 108)",
            id,
        )
    }

    private fun row(id: UUID) = jdbc.queryForMap("SELECT version, server_seq, deleted_at FROM ops.example WHERE id = ?", id)

    // Same template as docs/schema-conventions.md, without the foreign key.
    private fun createExampleTable() {
        jdbc.execute(
            """
            CREATE TABLE ops.example (
                id          uuid         PRIMARY KEY CHECK (uuid_extract_version(id) = 7),
                user_id     uuid         NOT NULL,
                local_date  date         NOT NULL,
                recorded_at timestamptz  NOT NULL,
                weight_kg   numeric(5,2) CHECK (weight_kg BETWEEN 30 AND 300),
                version     integer      NOT NULL,
                server_seq  bigint       NOT NULL,
                created_at  timestamptz  NOT NULL DEFAULT now(),
                updated_at  timestamptz  NOT NULL,
                deleted_at  timestamptz
            );
            CREATE TRIGGER stamp_change BEFORE INSERT OR UPDATE ON ops.example
                FOR EACH ROW EXECUTE FUNCTION ops.stamp_change();
            """,
        )
    }
}
