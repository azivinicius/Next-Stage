# Next Stage

Monorepo for the diet and training app.

- `backend/`: API in Kotlin + Spring Boot
- `app/`: Flutter app
- `docs/`: decisions and conventions

## Run locally

    docker compose up -d
    cd backend && ./gradlew bootRun
    cd app && dart run build_runner build && flutter run
## Daily app on the phone

`flutter run` installs the test app, Next Stage Dev. Update the daily app only like this, from `app/`:

    flutter build apk --release
    ~/Android/Sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-release.apk

Never use `flutter install`, `flutter run --release` or `flutter run --profile`: they can uninstall the daily app and erase its data.