# 🏠 **ChataHub - Rodinný Rezervačný Systém**

## 📋 **Projekt Overview**

**ChataHub** je jednoduchý rezervačný systém pre správu jednej rekreačnej chaty pre rodinnú skupinu s automatickými rezerváciami (prvý príde, prvý má) a integrovanými platbami.

---

## 🎯 **Hlavný cieľ projektu**

Ukázať schopnosť navrhnúť, implementovať a nasadiť produkčne pripravenú webovú aplikáciu s moderným fullstack stackom, TDD prístupom, CI/CD pipeline, integráciou platieb a škálovateľnou architektúrou.

---

## 🛠️ **Tech Stack**

| Vrstva              | Technológia                                   |
| ------------------- | --------------------------------------------- |
| **Ruby/Rails**      | Ruby 4.0 + Rails 8.1                         |
| **Frontend**        | Hotwire (Turbo + Stimulus) + Tailwind CSS    |
| **UI Components**   | Flowbite + TailwindUI                        |
| **Database**        | PostgreSQL (primárna) + Redis (cache/jobs)   |
| **Deploy**          | Kamal + Docker (na Fly.io alebo Railway)     |
| **Storage**         | ActiveStorage + cloud (S3/Cloudflare R2)     |
| **Auth**            | Devise + Pundit (autorizácia)                |
| **Jobs**            | Sidekiq (notifikácie, cleanup)               |
| **Payments**        | Stripe (test mód) → neskôr prevod + Fio API   |
| **Testing**         | RSpec + FactoryBot + SimpleCov               |
| **CI/CD**           | GitHub Actions                               |
| **Dev tooling**     | just (task runner) + Docker Compose          |

---

## ✨ **Core Features**

### 🏠 **Chata Management**
- **Jedna chata** s fotkami, popisom, pravidlami
- **Lokalizácia** pre weather API

### 👨‍👩‍👧‍👦 **User Management**
- **Rodinná skupina** - pozvaní členovia cez email
- **Role**: `member` (člen rodiny), `owner` (majitelia chaty – 3 súrodenci), `admin` (správca aplikácie)
- **Registrácia len cez pozvánku** od admina/ownera, prihlásenie e-mailom + heslom (bez Google loginu)
- **Profily** s avatar, telefón, preferencie

### 📅 **Rezervácie - "First Come, First Served"**
- **Kalendárový výber** s real-time dostupnosťou
- **Automatické potvrdenie** (žiadne čakanie na schválenie)
- **Vlastné zrušenie** rezervácie (platba sa nevráti)
- **Overlapping prevention** - nemožnosť rezervovať obsadené termíny
- **Dĺžka pobytu**: 1 až 30 nocí, najviac 2 roky dopredu (blokovanie nemá limit nocí)
- **Blokovanie** ďalších rezervácií pri nezaplatenej existujúcej
- **Kto ide**: k rezervácii sa dajú pridať členovia rodiny a počet ďalších dospelých hostí bez účtu, plus voliteľná poznámka
- **Mená sú viditeľné všetkým**: v kalendári je vidno, kto má termín; po kliknutí aj spolucestujúcich a poznámku

### 💳 **Platby**
- **Platobná brána**: Stripe (počas vývoja v test móde); neskôr prevod na účet vo Fio banke s automatickým párovaním cez Fio API
- **Cena**: 2,50 € za osobu a noc (rezervujúci + vybraní členovia + ďalší dospelí hostia); **deti zadarmo** (uvedú sa v poznámke)
- **Zaplatiť hneď** pri rezervácii je možné, ale nie povinné; **najneskôr do 7 dní po skončení pobytu**
- **Platbu označuje ako zaplatenú iba systém** (po potvrdení od platobnej brány), nikdy človek
- **Zrušená rezervácia a „no-show“ sa neplatia**; ak už bola zaplatená, peniaze sa nevracajú (no refunds)
- **Cieľový účet**: spravuje ho jedna z ownerov (banka zatiaľ neznáma)
- **Unpaid reservations** po termíne splatnosti blokujú nové rezervácie

### 🔔 **Notifikácie**
- **Iba e-maily**, bez SMS (dôvod v decision logu)
- **Zrušený pobyt** → rezervujúcemu a spolucestujúcim, okrem toho, kto ho zrušil
- **Pridanie na pobyt** → spolucestujúcim
- **Pripomienka 3 dni pred príchodom** → všetkým, čo idú; pripomienky platby → rezervujúcemu
- O každej novej rezervácii sa celej rodine nepíše, na to je kalendár

### 🌤️ **Weather Integration**
- **Predpoveď pri kalendári, pri výbere termínu a v detaile pobytu** – na 16 dní dopredu, pre polohu chaty
- **Open-Meteo** – sťahuje sa každé 3 hodiny na pozadí

### 📋 **Nástenka**
- **Poznámky** – odkazy pre rodinu s menom autora a dátumom; majitelia môžu poznámku pripnúť navrch
- **Zásoby** – zoznam vecí na chatu so zaškrtnutím „donesené“ a menom, kto položku pridal
- Zatiaľ bez komentárov a reakcií

### 📸 **Photo Management**
- **Spoločná galéria** – fotky pridáva každý, vidí ich iba prihlásený používateľ
- **Albumy podľa ročných období** – tvoria sa samy z dátumu odfotenia
- **ActiveStorage** – originál na stiahnutie a zmenšené náhľady, zatiaľ na disku servera

### 🧩 **Metaprogramovanie**
- **Dynamic notification handlers** pre rôzne typy eventov
- **Flexible pricing rules** system
- **Auto-generated API endpoints**
- **Dynamic validation rules**

### 📅 **Calendar Sync**
- **iCal (.ics) feed** – každý používateľ má tajnú URL, ktorú si raz pridá ako odber do Apple aj Google kalendára
- Bez OAuth a API kľúčov; rezervácie sa v kalendári objavia automaticky (Google obnovuje odbery raz za pár hodín)

---

## 🧭 **Technické rozhodnutia**

Ako presne dosiahneme kľúčové funkcie. Prečo sme sa rozhodli tak, ako sme sa rozhodli, je v
[decision logu](decision_log.md).

### 📅 Prekrývanie rezervácií (first come, first served)
- Termín je **polootvorený interval `[check_in, check_out)`** – deň odchodu môže byť dňom príchodu
  ďalšieho pobytu. Minimálne 1 noc (`check_out > check_in`).
- **Hlavná ochrana je v databáze** – exclusion constraint (vyžaduje rozšírenie `btree_gist`):
  `EXCLUDE USING gist (cabin_id WITH =, daterange(check_in, check_out) WITH &&) WHERE (status <> 1)`
  – zrušené rezervácie termín neblokujú (`status` je integer enum, `1` = `cancelled`).
- **Race condition** (dvaja klikli naraz): validácia v modeli prejde obom, ale DB pustí iba jednu
  rezerváciu; druhá dostane `PG::ExclusionViolation` → zachytíme ju a ukážeme „termín je už obsadený“.
- Validácia v modeli ostáva len kvôli peknej chybovej hláške, nie ako ochrana.
- Test so súbežnými vláknami, ktorý dokáže, že vznikne iba jedna rezervácia.

### 🔒 Blokovanie termínu (owner)
- Owner/admin zablokuje termín (údržba, oprava, rodinná akcia) ako **rezerváciu s `kind: block`**
  (`enum :kind, { stay: 0, block: 1 }`) – nie samostatná tabuľka.
- Ten istý exclusion constraint tak stráži aj prekryv blokovania s pobytmi; samostatná tabuľka by
  potrebovala vlastnú (a pri súbežnosti nespoľahlivú) kontrolu naprieč dvoma tabuľkami.
- Blokovanie má cenu 0, nevzniká platba, nepočíta sa do splatnosti; dôvod je v poznámke.
- Blokovanie cez existujúcu rezerváciu DB odmietne – owner ju musí najprv zrušiť (smie).

### 💳 Platby
- **Časovanie:** rezervácia je potvrdená hneď. Zaplatiť sa dá hneď, ale nemusí; splatnosť je
  **7 dní po `check_out`**. Po splatnosti nezaplatená rezervácia blokuje vytváranie nových.
- **Zaplatenie označuje výhradne systém** na základe potvrdenia od platobnej brány (webhook /
  bankové API) – nikto z rolí nemá tlačidlo „zaplatené“.
- **Peniaze v centoch (integer)**; sumu vždy počíta server (`250 × noci × osoby`, osoby = rezervujúci + vybraní členovia + ďalší dospelí hostia; deti sa nepočítajú). Cena za noc sa pri vytvorení skopíruje do rezervácie.
- **Spoľahlivosť potvrdení:** overenie podpisu webhooku, idempotentné spracovanie (tabuľka prijatých
  udalostí s unikátnym ID – duplicitná udalosť sa preskočí), spracovanie v Sidekiq jobe.
- **Zrušená rezervácia a „no-show“ (neprišiel) sa neplatia** – platba vzniká iba za uskutočnený
  pobyt. Ak bola zaplatená vopred, peniaze sa nevracajú (no refunds).
- **No-show označuje rezervujúci sám:** pri vlastnej nezrušenej rezervácii môže po `check_in` až do
  splatnosti kliknúť „neprišiel som“ → stav `no_show`, platba nevzniká. (Rodinná dôvera; nejde
  o označenie platby, iba o informáciu, že pobyt sa nekonal.)
- **Platobná brána – Strategy pattern** (`Payments::*Strategy`):
  1. **`StripeStrategy`** – teraz, v **test móde** (zadarmo): Stripe Checkout, webhook
     `checkout.session.completed`.
  2. **`BankTransferStrategy`** – neskôr: prevod na účet chaty vo **Fio banke**; Sidekiq job
     pravidelne sťahuje pohyby z (bezplatného) Fio API a páruje ich podľa **variabilného symbolu**
     (= ID rezervácie). 0 € poplatky, žiadne ručné označovanie.

### 🔌 Volanie externých služieb (Stripe, Fio, počasie)
Jeden postup pre všetky integrácie. Do CLAUDE.md sa presunie pri prvej integrácii (M4).

- **Konfigurácia** z `Rails.application.credentials`. Nič nenastavené → služba je zámerne vypnutá
  (napr. platba sa neponúkne, v logu raz informácia). Nastavená iba časť → chyba už pri štarte aplikácie.
- **Timeout pri každom volaní.** Stripe gem má predvolene open 30 s / read 80 s a **0 opakovaní** →
  nastaviť kratšie timeouty a `Stripe.max_network_retries = 2` (s idempotency key). Pri `httparty`
  vždy `timeout:`.
- **Dve triedy chýb** v `app/services/<služba>/`:
  - `*::Unavailable` – timeout, výpadok siete, 5xx, 429 → **opakuje sa** (`retry_on` v jobe),
  - `*::Rejected` – ostatné 4xx → **neopakuje sa** (`discard_on` + `Rails.error.report`).
  - Výnimka: **Fio** vracia `409` pri dotaze častejšie ako raz za 30 s → `Unavailable`.
- **Kontrola odpovede:** pri ručných HTTP volaniach (Fio, počasie) sa skontroluje, že JSON má
  očakávané kľúče a typy. Aj odpoveď 2xx, ktorá nesedí, je chyba. Stripe SDK vracia
  hotové objekty, tam to netreba.
- **Tajomstvá nie v URL.** Výnimka: Fio API má token v URL (tak je navrhnuté) → URL sa nesmie
  dostať do logov ani do error trackera (`filter_parameters`, vlastná chybová hláška bez URL).
- **Čo používateľ nepotrebuje hneď, beží v Sidekiq jobe** (e-maily, sťahovanie pohybov z Fio, počasie).
  Job neopakuje chybu, ktorú opakovanie neopraví.
- **Testy:** WebMock/VCR, žiadne skutočné volania v testoch; spec pre timeout, 5xx, 4xx aj zlú odpoveď.

### ⚡ Živý kalendár obsadenosti
- Kalendár mesiaca sa vykresľuje **na serveri** (partial); Stimulus iba na výber rozsahu dátumov –
  žiadna JS knižnica na kalendár.
- Po vytvorení/zrušení rezervácie `CalendarSignal` pošle cez Action Cable (Redis) iba signál, každý
  prehliadač si načíta svoju verziu → ostatným sa kalendár prekreslí bez reloadu.

### 👥 Používatelia, pozvánky, roly
- **`devise_invitable`** – pozvánka e-mailom (token, expirácia, prijatie); verejná registrácia vypnutá,
  žiadny OAuth/Google login.
- **Roly** ako `enum :role, { member: 0, owner: 1, admin: 2 }` na `User` + Pundit policies:

| Oprávnenie                                        | member | owner | admin |
| ------------------------------------------------- | :----: | :---: | :---: |
| vlastné rezervácie (vytvoriť, zrušiť)             |   ✅   |  ✅   |  ✅   |
| pozývať ľudí                                      |   ❌   |  ✅   |  ✅   |
| zrušiť cudziu rezerváciu, blokovať termín (údržba) |   ❌   |  ✅   |  ✅   |
| meniť roly, technická správa                      |   ❌   |  ❌   |  ✅   |
| označiť platbu ako zaplatenú                      |   ❌   |  ❌   |  ❌ (iba systém) |

- **Telefón** v E.164 formáte (na dohodu v rodine).
- **TDD poradie:** model specs → policy specs → request specs.

### 📆 Calendar sync
- Per-user **iCal feed** `/calendar_feed.ics?token=…` (gem `icalendar`), adresa vznikne až na požiadanie
  v profile a dá sa vymeniť za novú. Poznámky v ňom nie sú.

### ❓ Otvorené otázky
- Dohoda s ownermi: založenie účtu chaty vo Fio banke (alebo ostrý Stripe účet) – registrovať sa
  musí majiteľ účtu.

---

## 🏗️ **Architektúra**

### **Models**
```ruby
# Core models
User (Devise)
Cabin (singleton - jedna chata)
Reservation 
Payment (Stripe)
Photo (ActiveStorage attachments)
ReservationParticipant (kto ide – členovia rodiny)
Note (nástenka – poznámky)
SupplyItem (nástenka – zásoby)

# Support models
Notification
WeatherCache
CalendarSync
```

### **Services**
```ruby
# Business logic v service objektoch
Reservations::CreateService
Reservations::CancelService
Payments::ProcessService
Weather::FetchService
Calendar::SyncService
Photos::ProcessService
```

### **Jobs**
```ruby
# Background processing
SyncCalendarJob
FetchWeatherJob
SendEmailReminderJob
PhotoProcessingJob
```

---

## 🎯 **Prečo je to skvelé pre junior pohovor:**

### 1. **Real-world Problem Solving**
> "Vyriešil som skutočný problém v našej rodine - plánovanie chaty bolo chaotické, teraz máme automatizovaný systém s platbami."

### 2. **Modern Rails Stack**
> "Použil som najnovší Rails 8.1 s Ruby 4.0, Hotwire pre reactive UI, Tailwind CSS s Flowbite komponentmi."

### 3. **Unique Features**
> "Implementoval som photo management s ActiveStorage, metaprogramovanie pre dynamické handlery a calendar sync s Apple/Google kalendárom."

### 4. **Metaprogramovanie**
> "Použil som metaprogramovanie pre dynamické notification handlery a flexible business logic, čo ukázalo schopnosť písať DRY a rozšíriteľný kód."

### 5. **Vedomé technické rozhodnutia**
> "Zvážil som Elasticsearch, ale pri jednej chate a ~20 používateľoch by priniesol viac prevádzkovej zložitosti než úžitku, tak som ho vynechal. Každé takéto rozhodnutie mám zdokumentované v decision logu."

---

## 📊 **Jednoduché Technické Riešenie**

### **Database Design**
- **Základné Postgres** setup
- **Foreign keys** a jednoduché indexy
- **Štandardné Rails migrations**

### **Security**
- **Devise** pre authentication
- **Pundit** pre basic authorization
- **Rails defaults** pre CSRF a basic security

### **Simple Testing**
- **RSpec** - model + request tests
- **FactoryBot** pre test data
- **Fokus na business logic**, nie edge cases

### **Integrácie**
- **Stripe** pre platby
- **Open-Meteo** pre počasie (bez kľúča)
- **iCal feed** (`icalendar` gem) pre kalendáre
- **ActiveStorage** + cloud storage

---

## 🚀 **Deployment & DevOps**

### **Docker Setup**
```dockerfile
# Multi-stage build
FROM ruby:4.0.10-alpine AS builder
# optimized layers
FROM ruby:4.0.10-alpine AS runner
```

### **Kamal Configuration**
```yaml
# deploy.yml
service: chatahub
image: chatahub
servers:
  - your-server.com
registry:
  server: ghcr.io
```

### **CI/CD Pipeline**
- **CI** (`.github/workflows/ci.yml`, beží) – pri každom PR a pushi na `master`: Brakeman,
  `importmap audit`, RuboCop, RSpec proti Postgresu. Aplikáciu nespúšťa.
- **CD** (M7, #123) – push release tagu `v*` → po zelenom CI build image do `ghcr.io` a
  `kamal deploy` na VPS; HTTPS a prepnutie bez výpadku cez kamal-proxy, rollback `kamal rollback`.
  Push na `master` bez tagu nič nenasadzuje.

---

## 💡 **BONUS Features**

- **Dark mode** support s Tailwind
- **Photo management** s ActiveStorage
- **Metaprogramovanie** pre dynamic handlers
- **Calendar sync** (Apple/Google)
- **Weather integration** pre planning
- **Nástenka** – poznámky a zásoby
- **E-mailové notifikácie**

---

## ✅ **Čo to prezentuje o tebe:**

| Skill                    | Dôkaz v projekte                           |
| ------------------------ | ------------------------------------------ |
| **Business Understanding** | Practical solution, no-refund policy     |
| **Modern Rails**         | Rails 8.1, Hotwire, Tailwind + Flowbite  |
| **Technical Judgment**   | Decision log (`docs/decision_log.md`)     |
| **Metaprogramovanie**    | Dynamic handlers, flexible architecture  |
| **File Management**      | ActiveStorage + cloud integration        |
| **API Integration**      | Stripe, Weather, Calendar sync           |
| **Frontend Skills**      | Stimulus, Turbo, responsive design       |

---

## 🔧 **Implementácia – Milestones**

Práca je rozdelená na [GitHub milestones a issues](https://github.com/LiquiNaut/ChataHub/milestones)
(postup v `CONTRIBUTING.md`). Každý dokončený milestone = release s tagom.

| Milestone | Obsah | Release |
| --- | --- | --- |
| **M0 – Upratanie a základy** | Cabin úpravy, RSpec v CI, šablóny issues/PR | — |
| **M1 – Používatelia** | Devise User, pozvánky (`devise_invitable`), roly, Pundit | `v0.1.0` |
| **M2 – Rezervácie** | Reservation, exclusion constraint, zrušenie, no-show, kalendár | `v0.2.0` |
| **M3 – Základy pred platbami** | e-maily cez Sidekiq a Mailpit, `solid_errors`, testy v prehliadači | `v0.3.0` |
| **M4 – Platby** | Stripe (test mód), webhooky, splatnosť, blokovanie nezaplatených | `v0.4.0` |
| **M5 – UX a notifikácie** | živý kalendár, iCal feed, e-maily o pobytoch, úprava profilu, slovenské chyby | `v0.5.0` |
| **M6 – Bonusy** | fotky, nástenka, počasie, inštalácia do telefónu, čítanie offline, nový profil | `v0.6.0` |
| **M7 – Prvý deploy** | produkčný Docker, Kamal, VPS, doména, HTTPS, Resend, zálohy, CD z tagu | — |

Odložené z M6: **Fio prevody** a s nimi **stav na účte** v „Prehľade platieb“ (zostatok a čas, kedy platil; vidia ho
majitelia a admini). Najprv sa treba dohodnúť s majiteľmi chaty, najlepšie na samostatnom účte len pre chatu,
s prístupom iba na čítanie. Účet je dnes v 365.bank (ČSOB), čo sa s ním dá, je v decision logu (26. 12. 2026).
