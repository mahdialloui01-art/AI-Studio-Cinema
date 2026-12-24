# Android app (Flutter)
Arabic RTL control console for AI Studio Cinema. The phone handles project creation and review; long-running media generation belongs on cloud workers.

## Build
```bash
cd apps/android
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR-API.onrender.com
```
For Android emulator local API use the default `http://10.0.2.2:8000`.

The current screen creates projects and lists their pipeline status. Real AI media generation is not connected yet.
