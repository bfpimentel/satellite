# Satellite

White-noise playback app made with Flutter. The app hosts its own remote control server, so no separate machine is needed.

## How To Run

`flutter run`, or build a release APK with `flutter build apk --release`.

Once running, the app shows the address it's reachable at (e.g. `http://192.168.1.20:6333`). Open it in a browser on the same network to control playback.

## API

| Method | Path | Body |
|---|---|---|
| `GET` | `/status` | |
| `POST` | `/status` | `{"state": "Playing" \| "Paused"}` |
| `POST` | `/volume` | `{"volume": 0.0..1.0}` |
| `POST` | `/track` | `{"track": "whiteNoise" \| "rain"}` |
| `WS` | `/ws` | Pushes the status on every change |

Every endpoint responds with the current status: `{"state": "Playing", "volume": 0.5, "track": "rain"}`.

## Screenshots

<img width=300 src="./resources/app.png" />
