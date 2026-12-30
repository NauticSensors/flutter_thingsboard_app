# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

BlueStar is de mobiele app van NauticSensors voor Android en iOS: een fork van de ThingsBoard-app (`thingsboard/flutter_thingsboard_app`) voor het bekijken en beheren van sensoren aan boord.

Deze repository is openbaar. Commit geen secrets: geen `configs.json`, geen `android/key.properties`, geen keystores en geen sleutels in de broncode.

## Branches

`bluestar-1.8` is upstream `v.1.8.1` met daarbovenop de BlueStar-patchset, één commit per onderwerp. Houd de patchset klein: raak upstream-bestanden alleen waar het moet, zodat een volgende upstream-versie makkelijk te volgen is.

Remotes: `origin` is de fork, `upstream` is ThingsBoard.

## Development Commands

Flutter loopt via fvm (versie in `.fvmrc`).

```bash
fvm flutter pub get
fvm flutter analyze
fvm flutter run --dart-define-from-file configs.json
fvm flutter build apk --debug --dart-define-from-file configs.json
fvm flutter build appbundle --dart-define-from-file configs.json
fvm flutter build ipa --dart-define-from-file configs.json
```

Gegenereerde code staat in git. Draai de generator na een wijziging en commit het resultaat mee:

```bash
# Riverpod-providers, freezed, json_serializable
fvm dart run build_runner build --delete-conflicting-outputs

# Vertalingen (lib/l10n/*.arb -> lib/generated)
fvm dart run intl_utils:generate
```

`build_runner` herschrijft ook de hash in `login_provider.g.dart` en `noauth_provider.g.dart`, die upstream niet heeft bijgewerkt. Zet die twee terug als je ze niet hebt aangeraakt.

### iOS

- De app wordt gebouwd met Xcode 27 (iOS 27-SDK) en vraagt minimaal iOS 15.0. Daarvoor is Flutter 3.44.8 of nieuwer nodig: oudere versies roepen `lipo` aan op een manier die Xcode 27 weigert.
- De app gebruikt de UIScene-levenscyclus (`FlutterSceneDelegate` in `Info-Debug.plist` en `Info-Release.plist`). Plugins en `TbWebAuthHandler` registreren in `AppDelegate.didInitializeImplicitFlutterEngine`; in `didFinishLaunchingWithOptions` is er nog geen venster of `FlutterViewController`.
- Swift Package Manager staat uit (`flutter: config:` in `pubspec.yaml`); de iOS-plugins komen via CocoaPods. Draai `pod install` met `LANG=en_US.UTF-8`.
- Pushmeldingen onder UIScene vragen firebase_messaging 16.7 of nieuwer. Oudere versies missen de opstartmelding van de app: dan komt er geen APNs-token en blijft `getInitialMessage()` hangen. `Info.plist` zet Firebase auto-init uit tot het inloggen, en vanaf 16.x registreert de plugin pas bij APNs als auto-init aan staat. Daarom zet `NotificationService.init()` auto-init aan en wacht hij kort op het APNs-token voordat hij het FCM-token vraagt.
- De app vraagt op de iPhone meteen gewone toestemming voor meldingen. Upstream vraagt eerst voorlopige toestemming (`provisional`, iOS toont dan niets), slaat het token op, en daarna vraagt `flutter_local_notifications` bij `initialize()` alsnog gewone toestemming. Wie dan weigert, blijft op de server aangemeld. iOS toont de vraag maar één keer: na een antwoord kan de gebruiker het alleen nog in Instellingen wijzigen. De mededeling op het homescreen brengt hem daar.
- De simulator-build heeft geen `aps-environment`-entitlement en krijgt dus nooit een APNs-token. Test pushmeldingen op een echte iPhone.
- De MDI-iconen (`mdi:<naam>` van de server) komen uit `assets/fonts` en `lib/utils/ui/mdi_icons.g.dart`, gemaakt met `tool/generate_mdi_icons.py`.

## Configuratie

De app leest zijn instellingen bij het bouwen uit een JSON-bestand met dart-defines. Kopieer `configs.sample.json` naar `configs.json` (staat in `.gitignore`) en vul de waarden in:

| Sleutel | Waarvoor |
|---|---|
| `thingsboardApiEndpoint` | adres van de ThingsBoard-server |
| `thingsboardAndroidAppSecret`, `thingsboardIosAppSecret` | app-secrets uit het mobile center van de server |
| `thingsboardOAuth2CallbackUrlScheme` | terugkeerschema van de OAuth-login |
| `androidApplicationId`, `androidApplicationName`, `iosApplicationId`, `iosApplicationName` | pakketnaam en naam van de app |
| `appLinksUrlHost`, `appLinksUrlScheme` | app-links |
| `bleUploadApiKey` | api-key voor de upload van de sensorscanner; zonder sleutel stuurt de upload alleen het toegangstoken van de gebruiker mee |

Android-releases worden ondertekend met de keystore uit `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Zonder dat bestand tekent Gradle met de debug-sleutel en meldt dat in de build-uitvoer.

## Architectuur

- **Framework:** Flutter, Dart SDK ^3.7.0.
- **Backend:** ThingsBoard via het pakket `thingsboard_client`; de client komt uit `getIt<ITbClientService>().client`.
- **Routes:** go_router, per onderwerp een bestand in `lib/config/routes/v2/routes_config/routes/`.
- **State:** Riverpod-providers (`*_provider.dart` met gegenereerde `*.g.dart`), diensten in de service-locator `lib/locator.dart`.
- **Pushmeldingen:** Firebase, project `bluestar-nauticsensors`.

## BlueStar-onderdelen

| Onderdeel | Waar |
|---|---|
| Alleen-OAuth-login met één knop "Inloggen of account aanmaken" (OAuth-client "NauticSensors ID") | `lib/core/auth/login/widgets/login_widget.dart`, `o_auth_buttons.dart` |
| Uitleg bij "User not found: …" na de OAuth-login (account bij de identity provider, geen gebruiker in ThingsBoard) in plaats van de kale fout | `lib/core/auth/login/oauth_error_message.dart`, `oauthLogin` in `login_provider.dart`, sleutel `loginUnknownAccount` |
| Cache van OAuth-clients | `lib/core/auth/login/provider/oauth_clients_cache.dart`, `oauth_provider.dart` |
| Profielpagina zonder het blok Beveiliging: tweestapsverificatie en wachtwoord van ThingsBoard gelden niet bij een OAuth-login | `lib/modules/profile/widget/profile_preview_widget.dart`, `BlueStarConstants.showProfileSecurity` |
| Dashboardtitels in de taal van de app: de tegels op het homescreen en de titel bij het openen; een titel zonder vertaling, zoals de naam van een boot, blijft staan | `lib/modules/dashboard/domain/dashboard_title_translations.dart`, `dashboard_title_translations_provider.dart`, `dashboard_grid_card.dart`, `dashboards_grid.dart` |
| Account verwijderen (App Store-richtlijn 5.1.1(v)): rode knop onderaan het profiel, alleen voor klantgebruikers; de pagina `/profile/delete-account` zegt wat verdwijnt en wat blijft en roept na bevestiging `DELETE {thingsboardApiEndpoint}/bluestar-app/account` aan met het ThingsBoard-token. De backend (bluestar, `docs/account-deletion.md`) doet het werk; daarna logt de app uit. Zonder app: nauticsensors.com/account-verwijderen | `lib/modules/profile/delete_account/`, `profile_preview_widget.dart`, `profile_routes.dart`, sleutels `deleteMyAccount*` |
| Mededeling "Meldingen staan uit" onder de balk van het homescreen, met een knop naar de meldingen van de app in de instellingen van de telefoon. Geen meldingen willen is ook goed: na "Prima zo" komt de mededeling niet terug, ook niet na opnieuw inloggen, en stelt Android de vraag om toestemming niet nog eens. Alleen als de gebruiker meldingen aanzet en ze later weer uitgaan, staat hij er nog één keer. Het antwoord geldt per gebruiker en per telefoon. Zo'n telefoon gaat ook van de server af, zodat de dagelijkse push-controle de gebruiker niet als bereikbaar telt; zet de gebruiker meldingen weer aan, dan meldt de app hem opnieuw aan. De app kijkt bij het starten en elke keer dat hij weer in beeld komt | `lib/modules/notification/widgets/notifications_off_banner.dart`, `notificationsAllowed`, `showNotificationsOff`, `acceptNotificationsOff` en `checkPermission` in `notification_service.dart`, `notification_settings_page.dart`, sleutels `notificationsOff*` |
| Sensorscanner (`/ble-scanner`) | `lib/modules/ble/`, `lib/utils/services/ble_scanning/` |
| Doorverwijzen (`/referral`) | `lib/modules/referral/`, zie `docs/referral-page.md` |
| Eigen configuratie | `lib/constants/bluestar_constants.dart` |
| Huisstijl | `assets/branding/`, `assets/images/bluestar*.svg`, `lib/constants/assets_path.dart` |
| Eigen vertaalsleutels | onderaan `lib/l10n/intl_en.arb`, `intl_nl_NL.arb` en `intl_de_DE.arb` |
| Talen van de app | `lib/utils/app_languages.dart` |

### Pagina's uit het mobile center

Het menu van de app komt van de server (mobile center, bundel van de app). Een pagina van het type "Custom" heeft een pad; de app moet voor dat pad een GoRoute hebben, anders opent de pagina niet. BlueStar kent twee eigen paden:

- `/ble-scanner`: de sensorscanner;
- `/referral`: doorverwijzen.

De routes staan in `ble_scanner_routes.dart` en `referral_routes.dart` en zijn opgenomen in `allMainPages` in `main_routes.dart`. Wijzig een pad alleen samen met de instelling op de server.

### Sensorscanner

`BleScanningService` scant naar BLE-sensoren en uploadt hun advertenties naar de NauticSensors-backend. De dienst kent de ThingsBoard-client niet: wie er is ingelogd komt binnen via de interface `BleUploadSession`, met `TbClientBleUploadSession` als implementatie. De upload stuurt de api-key uit de configuratie en het toegangstoken van de ingelogde gebruiker mee.

BlueStar gebruikt de locatie van de telefoon niet. Vanaf Android 12 scant de scanner met `BLUETOOTH_SCAN` en `neverForLocation`; alleen Android 11 en ouder vragen voor een Bluetooth-scan om locatie (flutter_blue_plus doet die vraag zelf). Het manifest vraagt locatie daarom alleen tot en met Android 11 (`maxSdkVersion 30`, ook over de plugins voor ESP-provisioning en wifi heen). Google Play vraagt een verklaring voor locatierechten in het manifest.

### Vertalingen

De app wordt aangeboden in het Nederlands, Engels en Duits: de lijst staat in `lib/utils/app_languages.dart` (`appLanguages`). Een telefoon in een andere taal krijgt Engels. Upstream levert meer talen mee; die blijven in `lib/l10n/` staan, maar de app biedt ze niet aan.

- Voeg een eigen sleutel altijd toe aan alle drie: `intl_en.arb`, `intl_nl_NL.arb` en `intl_de_DE.arb`. Nederlands gebruikt "u", Duits "Sie".
- De taal van een gebruiker staat in zijn ThingsBoard-profiel (`additionalInfo.lang`) als `nl_NL`, `en_US` of `de_DE`. Lees en schrijf die waarde alleen via `appLanguageFromProfile` en `profileLanguageOf`: het profiel kan ook `en` of `nl_BE` bevatten.
- Heeft het profiel nog geen taal, dan bewaart de app bij het inloggen de taal waarin hij op die telefoon wordt getoond (`loadUser` in `login_provider.dart`). De server heeft die nodig om meldingen in de taal van de gebruiker te sturen.
- De gekozen taal staat in `appLanguageProvider` en gaat via `MaterialApp.locale` naar de hele app, ook naar de teksten van Flutter zelf. `null` betekent: volg de telefoon. Dat is de stand voor het inloggen en na het uitloggen. Roep `S.load` niet los aan zonder ook die provider te zetten.
- Het menu komt van de server met één label per pagina. De eigen pagina's krijgen hun naam daarom in de app, op pad (`NavigationHelper.getLocalizedTitle`): voeg een nieuwe eigen pagina daar toe.
- Een dashboard heeft op de server één titel, in het Nederlands, en de backend vindt zijn dashboards op die titel. De vertalingen staan in de tenant-resource `custom-translations.json`, die de webinterface ook gebruikt (`{"en_US": {"custom": {"Sensoren": "Sensors"}}}`). De app laadt die na het inloggen (`dashboardTitleTranslationsProvider`) en vertaalt de titel bij het tonen. Een nieuwe dashboardtitel krijgt zijn vertaling in die resource, niet in de ARB-bestanden. De inhoud van een dashboard draait in de webview en vertaalt zichzelf.
