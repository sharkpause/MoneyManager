# AGENTS.md — Architecture & Guardrails

## 1. Scope & Identity
**Money Manager** is a local-first personal finance app built **strictly for a single user (the creator)**.
- **Targets**: **iOS (SideStore unsigned `.ipa`)**, **Android**, and **Native Desktop (Linux / Windows)** from one Flutter codebase with **100% feature parity**.
- **Public Repo Only**: Never add multi-user auth, cloud SaaS backends, telemetry, or multi-currency abstractions. Keep personal OAuth credentials in gitignored local config.

## 2. Source-of-Truth (`Docs/`)
Read the relevant spec before changing domain, DB, or reporting code. Never contradict `Docs/` without approval:
- `Docs/Vision.md` & `Docs/DesignPrinciples.md` — Purpose and 14 core rules.
- `Docs/Entities.md`, `Docs/Events.md`, `Docs/Relationships.md` — Entities, 14 event types, causal links.
- `Docs/Scenarios.md` — Expected numerical outcomes (use as acceptance test specs).
- `Docs/Reports.md` — Reporting rules, lens toggles, 3-layer report pipeline.
- `Docs/App.md` — Adaptive Mobile/Desktop ergonomics, iOS SideStore constraints, and sync strategy.
- `Docs/Schema.md` — SQLite (`Drift`) tables, 14-event column matrix, balance/net-worth formulas.

## 3. Tech Stack & Commands
Do **not** introduce competing state managers, ORMs, or routers:
- **UI & State**: Flutter (Dart 3, Material 3), built-in **`ChangeNotifier` + `ListenableBuilder`** (MVVM). *No Riverpod, Bloc, GetX, or MobX.*
- **Navigation & Charts**: `go_router` (`StatefulShellRoute`), `fl_chart`.
- **Database & IDs**: `drift` + `drift_flutter` + `sqlite3` (native SQLite + `VACUUM INTO`), `uuid`.
- **Sync & Files**: `googleapis` + `googleapis_auth` *(no `google_sign_in`)*, `flutter_secure_storage` *(Desktop/Android; use `local_sync_meta` on iOS)*, `file_selector` + `desktop_drop`.
- **Testing**: `flutter_test` / `test` with in-memory `NativeDatabase.memory()`.
- **Commands**:
  - Codegen: `dart run build_runner build --delete-conflicting-outputs`
  - Analyze & Test: `flutter analyze` | `flutter test`
  - Unsigned iOS CI build: `flutter build ios --release --no-codesign`

## 4. Structure & Layer Rules
```text
lib/
├── core/        # Constants, Rp formatters, result types, constructor DI
├── data/        # Drift DB, tables, repositories, .db export/import, UUID merge, Drive sync
├── domain/      # Pure Dart entities, event validators, 3-layer Report Engine
└── ui/
    ├── core/    # Theme, shared chart/picker widgets, adaptive shell (BottomNav vs. Rail)
    └── features/<feature>/
        ├── <feature>_view_model.dart    # Shared ChangeNotifier
        ├── <feature>_compact_view.dart  # Narrow layout (< 600px)
        └── <feature>_expanded_view.dart # Wide multi-pane layout (>= 600px)
```
- **`domain/` purity**: Pure Dart only (no `flutter` or `data/` Drift imports); all money is `int` (`*_rp`), never `double`.
- **View rules**: Zero math/DB calls in Views; share one `ViewModel` and switch layouts via `LayoutBuilder` width, never `Platform.is*`.
- **DB & Sync**: Derive balances/reports from `events` (no cached balance columns); merge `.db` transactionally in FK order (`categories → assets → obligations → events → journal_entries`) via `updated_at` + `deleted_at`, excluding `local_sync_meta`.
- **iOS SideStore safety**: Never add paid Apple entitlements (iCloud, Push, App Groups, custom Keychain groups) or hardcoded Bundle-ID checks; SideStore re-signs the `.ipa` with a personal Apple ID and rewrites the Bundle ID/Team ID.
- No need to write tests for visuals

# Coding Conventions
- Always use descriptive variable names even when that variables is used only a couple times. Example: "database" not "db", "for(final row in rows)" not "for (final r in rows)",
- Do not prefix identifiers with an underscore when already in a scoped structure, it makes the code ugly.
- For abbreviations in camelCase always spell all uppercased, for example: "ID" not "Id" .
- Don't add comments describing what a codeblock does, describe why it's there but only for non-obvious code.
- Don't embed long logic into a widget's callback, for example if a button's onTap requires more than one operation it should be changed to call a function instead
- Don't reinvent the wheel, if a complex component is needed search for a library first before implementing.

# Design
- **Aesthetic**: Clean, calm, Material 3 (elevated borderless cards with subtle-to-deep tiered shadows by element significance and clean tonal surfaces; generous spacing). Support Light & Dark mode. Don't make it overly fancy with random neons and blurs that make the app look like vibecoded slop. The primary color is crisp iOS/Bootstrap blue.
- **Animations**: Prefer Flutter's implicit animations, no manual spring physics unless genuinely necessary. Every transition and movement needs an animation so no widget seemingly snaps or pops into existence
