# Localization (English / Myanmar)

Flutter gen-l10n is configured (`generate: true` in `pubspec.yaml`, `l10n.yaml`).

```text
l10n.yaml
lib/l10n/app_en.arb   # template
lib/l10n/app_my.arb
lib/l10n/app_localizations*.dart   # generated (committed)
```

## Add a string
1. Add the key to **both** `app_en.arb` and `app_my.arb`.
2. Run `flutter gen-l10n` (or `flutter pub get`).
3. Use `AppLocalizations.of(context).yourKey`.

## Runtime switch
Settings → **Interface language** (System / English / မြန်မာ) sets
`localeProvider`, which drives `MaterialApp.locale`. The choice is persisted in
`SettingsStore` (`settings.locale`). `supportedLocales` comes from
`AppLocalizations.supportedLocales` (en, my); other system locales fall back to
English.

## Current coverage
Localized now: app shell (nav labels + titles), dashboard quick tools, settings
section headers + interface language, render history, image editor.

Still hardcoded English (incremental): editor tool dock, movie-recap flow,
auth screens, Hugging Face screens, media-engine details. Add keys to the ARBs
as those surfaces are touched.
