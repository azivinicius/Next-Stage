# Next Stage

Monorepo for the diet and training app.

- `backend/`: API in Kotlin + Spring Boot
- `app/`: Flutter app
- `docs/`: decisions and conventions

## Run locally

    docker compose up -d
    cd backend && ./gradlew bootRun
    cd app && dart run build_runner build && flutter run
