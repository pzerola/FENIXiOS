# Ranč Fénix – iOS aplikácia

Tento projekt obaľuje pôvodný súbor `index.html` (úplne bez zmeny dizajnu, farieb, textov alebo logiky) do iOS aplikácie (`sk.rancfenix.app`, iOS 15.0+) a obsahuje automatickú GitHub Actions kompiláciu do súboru **`RancFenix.ipa`**.

## Čo je zahrnuté
- **Presná webová aplikácia:** `RancFenix/www/index.html` (bajt na bajt identická kópia pôvodného súboru).
- **Trvalé úložisko (`WKURLSchemeHandler`):** aplikácia beží na vlastnej pevnej adrese `rancfenix://app/index.html`, vďaka čomu `localStorage` a `sessionStorage` fungujú spoľahlivo a dáta zostávajú uložené medzi spusteniami aj aktualizáciami aplikácie.
- **Funkčný PIN zámok (`SHA-256`):** keďže `WKWebView` pod vlastnou schémou nemusí sprístupniť Web Crypto API (`crypto.subtle`), projekt pri načítaní injektuje kompaktnú implementáciu `crypto.subtle.digest('SHA-256', ...)`. Samotný `index.html` zostáva nezmenený.
- **Ikona aplikácie a štartovacia obrazovka:** celá sada iOS ikon (iPhone, iPad, 1024×1024 RGB bez priehľadnosti) bola vygenerovaná priamo zo vstavanej ikony v `index.html`, spolu so štartovacou obrazovkou (`LaunchScreen.storyboard`) vo farbách hlavičky (`#422817`).
- **Safe Area a vzhľad:** horná lišta / Dynamic Island má farbu hlavičky (`#422817`) s bielym textom stavového riadku, bočné okraje v režime na šírku a spodná lišta pod Home Indicator majú farbu pozadia (`#F5EFE1`).
- **Nahrávanie fotografií koní:** `Info.plist` obsahuje slovenské popisy oprávnení pre fotoaparát aj knižnicu fotiek; natívny iOS výber podporuje galériu, fotoaparát aj aplikáciu Súbory.
- **Externé odkazy:** kliknutie na odkazy v poznámkach pastvín (napr. Google Mapy) s `target="_blank"` sa otvorí priamo v prehliadači Safari alebo v príslušnej aplikácii Mapy.
- **Zákaz nechceného zoomu:** vstupné polia na iOS nespôsobia zaseknuté priblíženie celej stránky pri ťuknutí.
- **Slovenská lokalizácia systému:** `CFBundleDevelopmentRegion = sk` a `CFBundleLocalizations = ["sk"]`, takže systémové dialógy (výber dátumu, fotiek, kopírovanie) sa zobrazujú po slovensky.

## Ako vytvoriť súbor `.ipa` na GitHube

### 1. Nahratie projektu na GitHub
Vytvorte na GitHube nový repozitár (napr. `ranc-fenix-ios`) a nahrajte celý obsah priečinka `RancFenix-iOS` **vrátane skrytého priečinka `.github/workflows/build-ios.yml`**.

> **Dôležité upozornenie:** Pri nahrávaní cez webové rozhranie GitHubu prehliadač často vynechá skrytý priečinok `.github`. Najistejšie je použiť Git z príkazového riadka (alebo aplikáciu GitHub Desktop):
> ```bash
> cd RancFenix-iOS
> git init -b main
> git add .
> git commit -m "Ranč Fénix iOS aplikácia"
> git remote add origin https://github.com/VASE-MENO/ranc-fenix-ios.git
> git push -u origin main
> ```
> Ak používate len webové rozhranie GitHubu, po nahratí súborov vytvorte súbor manuálne cez **Add file → Create new file** s cestou `.github/workflows/build-ios.yml` a vložte doň jeho obsah zo ZIPu.

### 2. Automatická kompilácia
Po nahratí do vetvy `main` (alebo `master`) sa v záložke **Actions** automaticky spustí workflow **Build iOS IPA** (beží na `macos-latest`):
1. Nainštaluje nástroj **XcodeGen** (ak na runneri chýba) a vygeneruje `RancFenix.xcodeproj` zo súboru `project.yml`.
2. Skompiluje aplikáciu cez `xcodebuild` (Release, `iphoneos`, bez podpisu).
3. Zabalí ju do **`RancFenix.ipa`**.

Kompiláciu môžete kedykoľvek spustiť aj ručne: **Actions → Build iOS IPA → Run workflow**.

### 3. Stiahnutie súboru `.ipa`
Po dokončení behu otvorte daný beh v **Actions** a v časti **Artifacts** stiahnite **`RancFenix-iOS-IPA`** (vnútri ZIP archívu nájdete `RancFenix.ipa`).

## Ako nainštalovať `RancFenix.ipa` do iPhonu
Keďže GitHub Actions bez vášho Apple Developer certifikátu vytvára **nepodpísaný súbor `.ipa`**, pred inštaláciou do iPhonu sa musí aplikácia podpísať vaším Apple ID (rovnako ako pri ostatných vlastných iOS aplikáciách):

- **Sideloadly (Windows / macOS):** pripojte iPhone káblom, pretiahnite `RancFenix.ipa` do Sideloadly, zadajte svoje Apple ID a kliknite na *Start*. Následne v iPhone povoľte vývojára v **Nastavenia → Všeobecné → Správa VPN a zariadení** (pri bezplatnom Apple ID je potrebné podpísať znova každých 7 dní; pri platenom Apple Developer účte raz za rok).
- **AltStore / SideStore:** podobný postup s automatickým obnovovaním podpisu cez Wi-Fi.
- **Xcode (macOS):** ak máte Mac, môžete v priečinku spustiť `xcodegen generate`, otvoriť vygenerovaný `RancFenix.xcodeproj`, v časti **Signing & Capabilities** vybrať svoj **Team** a spustiť aplikáciu priamo na pripojenom iPhone.

## Poznámky k fungovaniu
- **Internetové pripojenie:** pôvodný `index.html` načítava Tailwind CSS a ikony Font Awesome z CDN, preto je pri prvom spustení potrebné internetové pripojenie.
- **Fotky z iPhonu:** pôvodná webová aplikácia obmedzuje veľkosť nahrávanej fotky na 4 MB (vzhľadom na limit `localStorage`). Pri veľmi veľkých fotkách z iPhonu zobrazí pôvodné upozornenie *„Obrázok je príliš veľký (max 4 MB)."*
- **Dáta:** všetky kone, úkony a pastviny sa ukladajú lokálne priamo v zariadení (`localStorage`).
- **Overenie identity pôvodného súboru:** SHA-256 hash súboru `RancFenix/www/index.html` je zhodný s pôvodným súborom `index.html`.
