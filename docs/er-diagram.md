# ER diagram: identity, profile, program and tracking

The tables the app needs up to version 0.4 (sprint 9). The phone builds its local tables from this diagram from sprint 1 on, and the server migrations follow in sprint 5. General rules are in `schema-conventions.md`.

```mermaid
erDiagram
    direction LR
    users ||--o| profiles : has
    users ||--o{ diet_goals : sets
    users ||--o{ step_entries : records
    users ||--o{ sleep_entries : records
    users ||--o{ measurements : records
    users ||--o{ meal_entries : records
    users ||--o{ workouts : creates
    users ||--o{ workout_sessions : records
    workouts ||--o{ workout_exercises : lists
    workouts |o--o{ workout_sessions : "is followed in"
    users ||--o{ planned_workouts : plans
    workouts ||--o{ planned_workouts : "is planned in"
    planned_workouts |o--o{ workout_sessions : "is done in"
    workout_sessions ||--o{ set_entries : contains

    users["identity.users"] {
        uuid id PK
        text idp_subject UK "login provider id"
        timestamptz created_at
    }
    profiles["profile.profiles"] {
        uuid id PK
        uuid user_id FK, UK
        date birth_date
        text sex "male, female"
        numeric height_cm
    }
    diet_goals["profile.diet_goals"] {
        uuid id PK
        uuid user_id FK
        date effective_from
        integer energy_kcal "nullable"
        numeric protein_g "nullable"
        numeric carbs_g "nullable"
        numeric fat_g "nullable"
    }
    workouts["program.workouts"] {
        uuid id PK
        uuid user_id FK
        text name "A, B, Push, Legs..."
        integer position "order on the screen"
        text session_type "strength, cardio, core"
    }
    workout_exercises["program.workout_exercises"] {
        uuid id PK
        uuid user_id FK
        uuid workout_id FK
        integer position "order in the workout"
        text exercise_name
        integer sets "nullable"
        integer reps_min "nullable"
        integer reps_max "nullable"
        integer duration_sec "nullable"
        integer distance_m "nullable"
        integer rir "nullable"
        integer rest_sec "nullable"
    }
    planned_workouts["program.planned_workouts"] {
        uuid id PK
        uuid user_id FK
        uuid workout_id FK
        integer weekday "1 Monday to 7 Sunday"
        integer start_min "minutes after midnight"
    }
    step_entries["tracking.step_entries"] {
        uuid id PK
        uuid user_id FK
        date local_date
        timestamptz recorded_at
        integer steps
    }
    sleep_entries["tracking.sleep_entries"] {
        uuid id PK
        uuid user_id FK
        date local_date
        timestamptz recorded_at
        integer duration_min
    }
    measurements["tracking.measurements"] {
        uuid id PK
        uuid user_id FK
        date local_date
        timestamptz recorded_at
        numeric weight_kg "nullable"
        numeric waist_cm "nullable"
    }
    meal_entries["tracking.meal_entries"] {
        uuid id PK
        uuid user_id FK
        date local_date
        timestamptz recorded_at
        text meal_type "breakfast, lunch, dinner, snack"
        integer energy_kcal "nullable"
        numeric protein_g "nullable"
        numeric carbs_g "nullable"
        numeric fat_g "nullable"
        boolean is_free_meal
    }
    workout_sessions["tracking.workout_sessions"] {
        uuid id PK
        uuid user_id FK
        date local_date
        timestamptz recorded_at "start"
        timestamptz finished_at "null = in progress"
        text session_type "strength, cardio, core"
        uuid workout_id FK "null = no saved workout"
        uuid planned_workout_id FK "null = not in the week"
        text cardio_type "cardio only: hiit, sprint, long"
        integer duration_min "cardio only"
        numeric distance_km "cardio only, nullable"
        integer effort "cardio only, 0 to 10, nullable"
    }
    set_entries["tracking.set_entries"] {
        uuid id PK
        uuid user_id FK
        uuid session_id FK
        timestamptz recorded_at
        text exercise_name
        numeric load_kg "nullable"
        integer reps "nullable"
        integer rir "nullable"
    }
```

Every table except `users` also has the sync columns, left out of the drawing: `version`, `server_seq`, `created_at`, `updated_at` and `deleted_at`.

## Rules the drawing doesn't show

| Table | Rule |
|---|---|
| `users` | Created by the server at first login, so `id` uses `DEFAULT uuidv7()`. It holds no name or e-mail: those stay with the login provider |
| `profiles` | One row per user. Height 100–250 cm. Weight is not here: it is a measurement |
| `diet_goals` | The goal for a day is the one with the latest `effective_from` up to that day. One goal per start date. Changing a goal adds a row, so past days keep the goal they had. At least one of the four values is filled |
| `workouts` | A saved workout that a user can repeat. Each user can have any number of them. Workouts A to F are the first six rows, not something fixed in the code |
| `workout_exercises` | The exercises of a workout, with the target sets (1–20), rep range (1–100), time, distance, RIR (0–10) and rest (0–900 s). Stretches can leave the targets empty |
| `planned_workouts` | The weekly plan: one workout on one weekday, at a time. The app allows 3 per day. Rows are never edited: moving one soft-deletes it and adds another, so past days keep the plan they had |
| `step_entries` | One row per user and day, 0–100,000 steps |
| `sleep_entries` | One row per user and day, 0–1,440 minutes. `local_date` is the day the user woke up |
| `measurements` | At least one of `weight_kg` (30–300) and `waist_cm` (40–200) is filled. A day can have more than one row |
| `meal_entries` | At least one of the four values is filled, unless it is a free meal. Energy 0–10,000 kcal, each macro 0–1,000 g; the same ranges apply in `diet_goals` |
| `workout_sessions` | One row per workout done, so a day can have any number of them. `cardio_type` and `duration_min` are required for cardio, and all cardio columns are empty otherwise. `workout_id` is optional, so a workout can be logged without saving it first |
| `set_entries` | One row per completed set, ordered by `recorded_at`. Load 0–500 kg, reps 1–100, RIR 0–10. Has no `local_date`: the day is the session's |

Three details:

- **Abs + stretching checklist:** a ticked item is one `set_entries` row with only `exercise_name`. Unticking it soft-deletes the row.
- **Plan and history are separate:** `workout_exercises` says what to do and `set_entries` says what was done. Editing a workout never changes past sessions.
- **Ownership:** foreign keys between a user's own records include `user_id`, such as `(session_id, user_id)`. The ids come from the phone, so this stops a record from being attached to another user's data.

`exercise_name` is what the person typed, so it can be renamed. It becomes a reference when the exercise catalog exists (sprint 10).

## On the phone

Local tables use the same table names, column names and units, with three columns left out until there is a server: `user_id` (the phone holds one person's data), `version` and `server_seq`. They arrive with login and sync (sprints 6 to 8).

## Left for later

Each one is designed one sprint before it is used.

| What | Sprint |
|---|---|
| `devices` | 8 |
| Programs: phases, weekly schedule, and who generated or changed each workout | 10–11 |
| Food catalog, linked from `meal_entries` | 12 |
| `consents`, `health_screenings`, `routines`, `equipment`, `profile_history` | 13 |
| `deletion_requests` | 14 |
| Who set each diet goal (user or nutritionist) | 18 |
| `progress_photos` | 19 |
