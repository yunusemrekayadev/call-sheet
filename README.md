# Call Sheet

[![Call Sheet CI](https://github.com/yunusemrekayadev/call-sheet/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/yunusemrekayadev/call-sheet/actions/workflows/ci.yml)

Call Sheet gives film crews one place to check call times, set locations, and the shooting schedule. Crew can read the last published copy during a connection loss. Editors can prepare a separate draft and publish when online. This is Project 10 of the Flutter portfolio.

## Screenshots

### Light theme

| Published plan | Offline copy | Draft |
| --- | --- | --- |
| <img src="docs/screenshots/published.png" width="200" alt="Published call sheet with a clapperboard call card and schedule timeline"> | <img src="docs/screenshots/offline.png" width="200" alt="Cached call sheet with the offline copy badge"> | <img src="docs/screenshots/draft.png" width="200" alt="Saved draft with edit and publish actions"> |

| Edit draft | Settings |
| --- | --- |
| <img src="docs/screenshots/editor.png" width="200" alt="Draft editor grouped into details and schedule cards"> | <img src="docs/screenshots/settings.png" width="200" alt="Settings with preferences and demo controls"> |

### Dark theme

| Published plan | Offline copy | Draft |
| --- | --- | --- |
| <img src="docs/screenshots/published-dark.png" width="200" alt="Published call sheet with a clapperboard call card and schedule timeline in the dark theme"> | <img src="docs/screenshots/offline-dark.png" width="200" alt="Cached call sheet with the offline copy badge in the dark theme"> | <img src="docs/screenshots/draft-dark.png" width="200" alt="Saved draft with edit and publish actions in the dark theme"> |

| Edit draft | Settings |
| --- | --- |
| <img src="docs/screenshots/editor-dark.png" width="200" alt="Draft editor grouped into details and schedule cards in the dark theme"> | <img src="docs/screenshots/settings-dark.png" width="200" alt="Settings with preferences and demo controls in the dark theme"> |

### Turkish

| Yayımlanan plan | Taslak | Yayımlanan plan (koyu) | Ayarlar (koyu) |
| --- | --- | --- | --- |
| <img src="docs/screenshots/published-tr.png" width="200" alt="Turkish published plan"> | <img src="docs/screenshots/draft-tr.png" width="200" alt="Turkish draft view"> | <img src="docs/screenshots/published-tr-dark.png" width="200" alt="Turkish published plan in the dark theme"> | <img src="docs/screenshots/settings-tr-dark.png" width="200" alt="Turkish settings in the dark theme"> |

Every screen is also captured as `*-tr.png` and `*-tr-dark.png` in [`docs/screenshots`](docs/screenshots).

## Features

- View the shoot date, crew call time, venue, address, ordered activities, and notes. Schedule times use Istanbul time.
- Restore the last published plan and saved draft after relaunching offline.
- Review newer plans before retrying a publication that would overwrite another editor's changes.
- Use a crew key for read-only access and an editor key to publish.
- Choose English or Turkish and Light, Dark, or System appearance.
- Simulate a connection loss or a second editor from the built-in demo.

## Design and theming

The interface uses Material 3 with a "studio slate" look: a midnight call card that echoes a clapperboard, tungsten amber for actions and times, and paper-like surfaces that turn into a dim sound stage in dark mode. All tokens live in [`lib/core/theme.dart`](lib/core/theme.dart).

- `buildSheetTheme(Brightness)` derives the color scheme from a tungsten amber seed (`#B26F1C`) with tuned warm surfaces and styles cards, filled inputs, dropdown menus, buttons, switches, dialogs, the navigation bar, and snack bars in one place.
- The `SlatePalette` theme extension holds the slate gradient, card ink colors, the tungsten accent, live and cached status colors, and the schedule timeline color. Each token has a light and a dark value, and screens read it with `context.slate`.
- The published plan shows status badges, the call card with a painted clapperboard stripe, a schedule timeline, and a highlighted crew notes card. The draft editor and settings group their fields into titled section cards.
- Appearance follows the system by default and can be fixed to Light or Dark in **Settings**. English and Turkish strings live in `lib/l10n/app_en.arb` and `lib/l10n/app_tr.arb`. Run `flutter gen-l10n` after editing them.

## Technology choices

| Technology | Reason |
| --- | --- |
| Flutter and Material 3 | Responsive schedule and editor views with accessible controls and status messages. |
| Flutter Bloc and Cubit | Explicit state for cached reads, draft saves, publication, and conflicts. |
| CouchDB | Uses revisions to reject concurrent edits based on an old copy. |
| Sembast and AES-256-GCM | Store one authenticated, encrypted snapshot of the plan and draft. |
| Flutter Secure Storage | Stores the cache key and access credential in platform security services. |
| get_it and go_router | Inject storage and gateway adapters and define the published, draft, editor, and settings routes. |
| Node.js gateway | Checks crew and editor permissions, validates plans, and keeps CouchDB credentials on the server. |

## Architecture

```mermaid
flowchart TD
    UI["Crew view and draft editor"] --> C["SheetCubit"]
    C --> L["Encrypted Sembast snapshot"]
    C --> K["Secure access key"]
    C --> R["SheetRemote"]
    D["Demo remote"] -. implements .-> R
    H["HTTP adapter"] -. implements .-> R
    H --> G["Role-aware gateway"]
    G --> DB[("CouchDB published document")]
```

```text
.
├── .github/workflows/ci.yml
├── android/
├── backend/
│   ├── couch.mjs
│   ├── compose.yml
│   ├── Dockerfile
│   ├── fixture.json
│   ├── server.mjs
│   ├── server.test.mjs
│   └── setup.mjs
├── docs/screenshots/
├── integration_test/call_sheet_flow_test.dart
├── ios/
├── lib/
│   ├── core/
│   ├── features/sheet/
│   │   ├── data/
│   │   ├── domain/
│   │   └── presentation/
│   ├── l10n/
│   ├── main.dart
│   └── sheet_app.dart
├── test/
├── tool/
├── pubspec.lock
└── pubspec.yaml
```

## Data model

| Resource | Contents |
| --- | --- |
| CouchDB `call_sheet/published` | `_rev`, publication timestamp, operation ID, and the plan with its date, venue, address, call time, ordered activity blocks, and notes. |
| Sembast `sheet/snapshot-v1` | Authenticated ciphertext holding the published plan, local draft, and last confirmed access role. The draft carries its base revision and retry ID. |
| Secure storage | A randomly generated 256-bit cache key and the access token. Storage is scoped to the configured gateway URL. |

An outdated revision results in HTTP 409. An identical retry of the most recent successful publication returns its existing revision. The draft stays on the device until the editor publishes. [CouchDB document API](https://docs.couchdb.org/en/stable/api/document/common.html) · [Sembast](https://pub.dev/packages/sembast)

## Run the demo

Use Flutter **3.47.7** and Dart **3.13.5**. Start an Android emulator or select a device with `flutter devices`.

```bash
git clone https://github.com/yunusemrekayadev/call-sheet.git
cd call-sheet
flutter pub get --enforce-lockfile
flutter run -d emulator-5554
```

Open **Settings** to simulate offline mode. To see a conflict, save a draft, simulate another editor publishing, then select **Review latest published plan**.

## Connect CouchDB

Use Node.js **24** and Docker Compose. Copy `backend/compose.env.example` to `backend/compose.env`, choose a strong admin password, and start CouchDB 3.5.3 on loopback.

```bash
docker compose --env-file backend/compose.env -p call-sheet -f backend/compose.yml up -d --build
```

Set `COUCH_URL=http://127.0.0.1:15984/` in a private provisioning env file outside the repository. Supply the admin credentials as `COUCH_USER` and `COUCH_PASSWORD`. Set `COUCH_GATEWAY_USER` and `COUCH_GATEWAY_PASSWORD` for a separate database member. Use at least 16 characters for the gateway password. Set `CALL_SHEET_INITIAL_PLAN` to a JSON file shaped like `backend/fixture.json` or set `CALL_SHEET_SEED_FIXTURE=1` for sample data.

```bash
node --env-file=/path/to/provisioning.env backend/setup.mjs
```

Copy `backend/.env.example` to `backend/.env`. Supply the restricted gateway account and two distinct high-entropy access keys. Keep administrator credentials on the provisioning host. Use HTTPS for production gateway traffic and for a CouchDB connection that crosses hosts.

```bash
node --env-file=backend/.env backend/server.mjs
```

Copy `.env.example` to `.env` and set `CALL_SHEET_API_URL` to your gateway URL. The example reaches the host from an Android emulator. Android debug builds support the local HTTP endpoint. Use HTTPS for an iOS development endpoint.

```bash
flutter run --dart-define-from-file=.env -d emulator-5554
```

Open **Settings**, enter a crew or editor key, and choose **Connect**. **Forget this device** clears the token, draft, and saved plan. This single-production access model uses shared role keys. Rotation controls online access. A device with a saved copy can still read it offline.

## Tests and CI

```bash
flutter analyze
flutter test --coverage
dart run tool/check_coverage.dart
node --test backend/server.test.mjs
flutter test integration_test -d emulator-5554
```

For the real concurrency test, provision a disposable database and run `CALL_SHEET_LIVE_TEST=1 node --env-file=backend/.env --test backend/server.test.mjs`. The test replaces the published fixture. CI provisions its own database and uses the fixture-only keys `local-fixture-crew-access-key` and `local-fixture-editor-access-key` for the Android gateway test.

GitHub Actions checks formatting, analysis, the **60%** coverage minimum, editor authorization, concurrent publication, and both Android modes. The workflow builds a demo APK and records a preview in the matching `main`, `dev`, or `test` environment. Commits use Conventional Commits.

## Engineering skills demonstrated

Offline read models, encrypted device storage, optimistic concurrency, explicit conflict resolution, and end-to-end tests across Flutter, a gateway, and CouchDB.

## Roadmap

- Add per-person production memberships and audit history.
- Support multiple shooting days and side-by-side conflict comparison.

## License

[MIT](LICENSE).
