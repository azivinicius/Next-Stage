# Dieta + Treino

Monorepo do app. Planejamento e decisões: projeto Dieta+treino no claude.ai.

- `backend/`: API em Kotlin + Spring Boot
- `app/`: app em Flutter
- `docs/`: convenções do projeto

## Rodar localmente

    docker compose up -d
    cd backend && ./gradlew bootRun
    cd app && dart run build_runner build && flutter run
