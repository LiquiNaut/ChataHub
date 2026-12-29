# 📝 **ChataHub - Decision Log**

Datovaný záznam toho, čo sme do projektu **pridali**, **odstránili**, **ponechali** alebo vedome
**zamietli** — a hlavne **prečo**. Najnovšie záznamy sú hore.

Pred tým, než sa niečo zamietnuté vráti späť, si prečítaj pôvodný dôvod. Ak sa okolnosti zmenili,
pridaj nový záznam (starý nemaž ani neprepisuj).

**Šablóna záznamu:**

```markdown
## RRRR-MM-DD — Krátky názov
**Typ:** Pridané | Odstránené | Ponechané | Zamietnuté | Rozhodnuté · **PR:** #

**Kontext:** aká bola situácia / problém.
**Rozhodnutie:** čo sme urobili.
**Dôvod:** prečo práve takto (trade-offy).
**Kedy prehodnotiť:** čo by muselo nastať, aby sme rozhodnutie zmenili.
```

---

## 2026-12-29 — Produkčný obraz a Kamal
**Typ:** Rozhodnuté · **PR:** #PRNUM (issue #235)

**Kontext:** Príprava prvého deployu (#126). Doterajší obraz obsahoval vývojárske gemy a bežal ako root.

**Rozhodnutie:**
- Jeden `Dockerfile`, dva ciele: `dev` pre `compose.yml` a `production` pre Kamal (bez vývojárskych gemov, beží ako `rails`, zapisuje iba do `log`, `storage` a `tmp`).
- Web, Sidekiq, Postgres a Redis sú na jednom serveri. Databáza a Redis nemajú otvorený port, vidí ich iba appka.
- Obraz ide na server cez **dočasný lokálny register Kamalu**, nie cez `ghcr.io`: netreba ďalší účet ani token.
- Adresa servera, doména a tajomstvá sú iba v `.env.production` mimo repozitára. Namiesto `RAILS_MASTER_KEY` sa používa `SECRET_KEY_BASE`,
  lebo kľúč k `credentials.yml.enc` nemáme a nič v ňom nepotrebujeme.
- Doména má iba A záznam, bez IPv6: cez Docker by všetci návštevníci s IPv6 mali jednu spoločnú adresu a spoločný limit prihlásení.
- Kontrola `Client-IP` v Rails je vypnutá. Skutočnú adresu nastavuje kamal-proxy, vymyslená hlavička iba vyvolávala chybu 500.

**Dôvod:** Overené lokálne za skutočným kamal-proxy: podvrhnutá `X-Forwarded-For` limit prihlásenia neobíde a požiadavka nad 25 MB sa odmietne.
Appka, Sidekiq, databáza a Redis spolu zaberú asi 460 MB, na CX23 to stačí.
**Kedy prehodnotiť:** pri automatickom deployi (#123), ak by lokálny register v GitHub Actions nestačil.

## 2026-12-29 — Aktualizácia knižníc pred prvým deployom
**Typ:** Rozhodnuté · **PR:** #234

**Kontext:** Automatické aktualizácie sú od #107 vypnuté, takže sa ich nazbieralo asi 65.

**Rozhodnutie:**
- Všetky gemy sú na najnovšej verzii, ktorú dovolia ostatné. Nové hlavné verzie: `stripe` 19 → 22, `redis` 5 → 6, `webmock` 3 → 6.
- `devise_invitable` ostáva na 2.0, verzia 3 rozbije pozvánky.
- Platba posiela `allowed_payment_method_types` namiesto `payment_method_types`, ktoré Stripe od verzie API 2026-09-30 odmieta.
- Názvy mesiacov máme vlastné: `rails-i18n` 8.1.2 ich dáva do druhého pádu a nadpis kalendára by bol „januára 2027“.
- Dependabot a upozornenia GitHubu ostávajú vypnuté, zapnú sa tesne pred deployom (#109).

**Dôvod:** Na server pôjde aktuálna verzia bez známych zraniteľností (overené v databáze OSV) a nebudeme ju hneď
veľkým skokom meniť. Zmenu v Stripe testy nezachytili, lebo Stripe iba napodobňujú; našiel ju až changelog a skúšobná platba.

**Kedy prehodnotiť:** `devise_invitable`, keď vyjde verzia, s ktorou pozvánky fungujú.

## 2026-12-29 — Preč s nepoužívanými gemami, v produkcii iba jedna databáza
**Typ:** Odstránené · **PR:** #230

**Kontext:** Podľa auditu (#212) je každý nepoužívaný gem a adresa miesto navyše, kde môže vzniknúť zraniteľnosť.

**Rozhodnutie:**
- Preč sú `aws-sdk-s3`, `friendly_id` aj s prázdnou tabuľkou, `kaminari`, `ransack`, `chronic`, `jbuilder`, `lograge`,
  `listen`, `spring`, `vcr`, `simplecov`, `database_cleaner` a priamy zápis `bigdecimal`. S tým, čo ťahali, je to 32 gemov.
- Action Text a Action Mailbox sa nenačítajú, Mailbox mal vlastné verejné adresy na príjem pošty.
- Solid Queue, Solid Cache a Solid Cable sú preč, úlohy aj živý kalendár idú cez Redis. Do Redisu ide aj cache,
  takže limity prihlásení platia pre všetky procesy a v produkcii stačí jedna databáza namiesto štyroch.
- **`bundler-audit` do CI nepôjde.** Stačia upozornenia GitHubu (Dependabot alerts), zapnú sa pred nasadením (#109).

**Dôvod:** Upozornenie príde aj vtedy, keď sa v projekte nič nemení. Kontrola v CI beží len pri zmene a nová zraniteľnosť
by zablokovala aj PR, ktorý s ňou nesúvisí.

**Kedy prehodnotiť:** gem sa vráti s funkciou, ktorá ho naozaj potrebuje.

## 2026-12-29 — Nahrávanie fotiek sa po výpadku dokončí samo, bez Uppy
**Typ:** Pridané · **PR:** #229

**Kontext:** Na chate býva slabý signál a nedokončené fotky bolo treba vyberať znova.

**Rozhodnutie:** `upload_controller` pri strate spojenia počká na `online` alebo na časovač (2 s až 1 min) a pošle fotku
znova. Server tú istú fotku od toho istého človeka (kontrolný súčet súboru) neuloží dvakrát, súbežné pokusy
zoradí zámok na používateľovi. Odmietnutá fotka sa neopakuje, po odhlásení sa skončí.

**Dôvod:** Posiela sa jedna fotka na požiadavku, výpadok stojí najviac jednu. Zamietnuté: Uppy s protokolom tus.
Pokračuje aj uprostred súboru, ale potrebuje vlastný server alebo ďalší gem a pri fotkách do 20 MB to nestojí za to.

**Obmedzenia:** Appka musí ostať otvorená, po jej zatvorení sa zvyšné fotky vyberajú znova.

**Kedy prehodnotiť:** ak by sa nahrávali videá.

## 2026-12-29 — Komu volať sa v appke nemení
**Typ:** Odstránené · **PR:** #228

**Kontext:** Ľudia, ktorým sa pred rezerváciou volá, sa zatiaľ nebudú meniť.

**Rozhodnutie:** Stránka `/call_contacts` je iba na čítanie, bez pridávania aj mazania. Zoznam sa mení v konzole.

**Dôvod:** Mazanie bez pridávania by sa po omyle nedalo v appke vrátiť a rezervovalo by sa bez volania.

**Kedy prehodnotiť:** keď sa ľudia alebo čísla budú meniť.

## 2026-12-28 — Stránka O chate z častí, ktoré píšu majitelia
**Typ:** Pridané · **PR:** #228

**Kontext:** Cesta, voda, kúrenie a čo spraviť pred odchodom nemali v appke miesto.

**Rozhodnutie:** `/guide` skladá časti s názvom a obyčajným textom (`GuideSection`), majitelia a admin ich menia
v appke. Číta sa aj bez internetu. Bez formátovania, obrázkov a zmeny poradia, sú zoradené podľa pridania.

**Dôvod:** Pevné polia by nesedeli na každú tému, editor s formátovaním je na pár odsekov zbytočný. Heslá tam nepatria,
stránka ostáva uložená v prehliadači. Wi-Fi na chate nie je a kľúče majú vždy majitelia.

**Kedy prehodnotiť:** ak bude treba obrázky alebo iné poradie.

## 2026-12-28 — Pred rezerváciou treba zavolať a potvrdiť dohodu
**Typ:** Rozhodnuté · **PR:** #227

**Kontext:** O pobytoch majú vedieť pôvodní majitelia, appka ich doteraz obchádzala.

**Rozhodnutie:** Pobyt sa vytvorí, až keď rezervujúci zaškrtne, že má termín telefonicky dohodnutý. Kontroluje to
model, čas sa uloží do `agreed_at`. Komu sa volá, je v tabuľke `call_contacts` a menia to majitelia v appke, nie v kóde:
repozitár je verejný. Neplatí to pre blokovanie ani pre toho, komu by sa volalo.

**Dôvod:** Hovor appka overiť nevie, v rodine stačí čestné potvrdenie. Zamietnuté: schvaľovanie majiteľom v appke.
Niekto by musel vždy kliknúť, pribudol by čakajúci stav v kalendári, e-mailoch aj platbách a skončilo by „kto prvý, ten má“.

**Kedy prehodnotiť:** ak by ľudia potvrdzovali bez volania.

## 2026-12-28 — Telefóny vidia všetci prihlásení, aj bez internetu
**Typ:** Rozhodnuté · **PR:** #225

**Kontext:** Telefón v profile ostal kvôli dohode v rodine, ale nikto okrem vlastníka ho nevidel.

**Rozhodnutie:** Stránka `/contacts` ukazuje meno a telefón ľudí s prístupom okrem admina, e-maily nie. Service worker ju ukladá
ako kalendár a nástenku, po odhlásení ju zmaže. Pri poli telefónu je napísané, že ho uvidia všetci.

**Dôvod:** Na chate môže fungovať volanie aj vtedy, keď nejde internet. Uzavretá rodinná skupina, mená a pobyty už
vidia všetci.

**Kedy prehodnotiť:** ak by do appky pribudli ľudia mimo rodiny.

## 2026-12-28 — Profil má menu vľavo a obsah vpravo
**Typ:** Rozhodnuté · **PR:** #224

**Kontext:** Karty profilu na počítači nelícovali a každá podstránka vyzerala inak.

**Rozhodnutie:** Všetky stránky profilu majú spoločné rozloženie `profiles/_page`: od 1024 px menu vľavo, obsah vpravo.
Na mobile je menu samostatná stránka. Kalendár v telefóne a návod na inštaláciu sa už nerozbaľujú, majú vlastné stránky.

**Dôvod:** Profil je rozcestník, zarovnať iba jeho úvod by podstránky nezjednotilo. Zamietnuté: dve karty pod sebou
s pásom hore (bežný člen by mal jednu širokú) a jeden stĺpec v strede (admin by musel posúvať).

**Kedy prehodnotiť:** ak menu narastie tak, že sa nezmestí na bežnú obrazovku.

## 2026-12-26 — Prístup sa odoberá, účty sa nemažú
**Typ:** Pridané · **PR:** #218 (issue #214)

**Kontext:** Nedalo sa nikomu zavrieť prístup, napríklad po strate telefónu. Zmazať účet nejde, visia na ňom rezervácie
a platby.

**Rozhodnutie:**
- Admin na stránke „Ľudia a prístup“ prístup odoberie alebo vráti (`User#revoke_access!`, `restore_access!`), nikdy nie sebe.
- Odobratie platí okamžite na všetkých zariadeniach, zruší adresu kalendára, zastaví e-maily a zneplatní heslo.
- Po vrátení príde odkaz na nové heslo. Rezervácie, fotky a nezaplatené pobyty ostávajú.
- Nehovoríme tomu „blokovanie“, to v appke znamená zatvorené dni.

**Dôvod:** Bez zneplatnenia hesla by po vrátení prístupu ožilo aj prihlásenie v stratenom telefóne.
**Kedy prehodnotiť:** ak bude treba účet naozaj zmazať (GDPR) → anonymizácia.

---

## 2026-12-26 — Sprísnenie appky pred deployom
**Typ:** Rozhodnuté · **PR:** #216 (issue #212)

**Kontext:** Audit podľa OWASP Top 10 (2025) našiel miesta, ktoré treba pred verejným spustením sprísniť.

**Rozhodnutie:**
- **CSP** s nonce pre každú požiadavku: spustia sa iba naše skripty, formuláre smú odísť len k nám a na Stripe.
- V produkcii iba HTTPS a iba doména z `APP_HOST`; výnimku má `/up`.
- Heslo má aspoň 10 znakov a najbežnejšie sa odmietnu. Staršie heslá platia ďalej. Po zmene hesla príde e-mail.
- Na jeden účet najviac 20 pokusov o prihlásenie a 5 e-mailov na obnovu hesla za hodinu, navyše k limitu na IP adresu.
- Fotka najviac 120 megapixelov a 300 nahratí za hodinu na človeka.

**Dôvod:** Limit na IP adresu sa dá obísť striedaním adries. Nevýhoda limitu na účet: kto pozná e-mail, vie človeku
na hodinu zablokovať prihlásenie; zapamätané zariadenia to neovplyvní. Dvojfaktorové prihlásenie je pre ~20 ľudí priveľa.
**Kedy prehodnotiť:** ak niekto bude prihlasovanie zneužívať, alebo ak majú mať admini druhý faktor.

---

## 2026-12-26 — Server na Hetzneri, doména cez WebSupport, zálohy robí poskytovateľ
**Typ:** Rozhodnuté · **PR:** #210 (issue #126, #128)

**Kontext:** Pred deployom treba vybrať server, doménu a spôsob zálohovania. Appka potrebuje Ruby, PostgreSQL, Redis
a proces na pozadí, spolu asi 0,5 GB pamäte.

**Rozhodnutie:**
- Server **Hetzner CX23** (4 GB, 5,99 € mesačne bez DPH), prípadne **CX33** (8 GB, 8,99 €), v Nemecku alebo Fínsku.
- Doména sa kúpi na **WebSupporte** a jej DNS bude smerovať na Hetzner.
- Zapnú sa automatické zálohy Hetznera (denne, posledných 7) a raz sa vyskúša obnova. Pred väčšou zmenou sa ručne uloží
  trvalá kópia servera (snapshot). Vlastné zálohovanie (#128) sa nerobí.

**Dôvod:** Webhosting WebSupportu je na PHP a jeho VPS so 4 GB stojí 52 € mesačne s DPH. Render vychádza asi na 45 $.
Vlastné zálohy by boli kód navyše. Nevýhoda: zálohy sú u toho istého poskytovateľa a zmiznú so zmazaným serverom,
preto musia databáza aj fotky ostať na disku servera, nie na pripojenom Volume.
**Kedy prehodnotiť:** ak sa CX23 ani CX33 nebudú dať objednať (26. 12. 2026 boli dočasne nedostupné).

---

## 2026-12-26 — E-maily v produkcii cez Resend, nastavené v prostredí
**Typ:** Rozhodnuté · **PR:** #210 (issue #127)

**Kontext:** Bez e-mailov sa do appky nikto nedostane, vstupuje sa len cez pozvánku.

**Rozhodnutie:**
- Prístup k SMTP je v premenných prostredia ako pri Stripe, nie v credentials. Ak niektorá chýba, appka v produkcii
  nenaštartuje a deploy sa zastaví.
- Port 587 a povinné šifrovanie (STARTTLS). Hetzner porty 25 a 465 novým serverom štandardne blokuje.
- E-maily pôjdu zo subdomény, napr. `noreply@mail.<doména>`, s SPF, DKIM a DMARC (najprv `p=none`).
- Sledovanie otvorení a klikov ostane vypnuté.

**Dôvod:** Resend má zdarma 100 e-mailov denne a 3 000 mesačne (overené 26. 12. 2026), na 20 ľudí to bohato stačí.
Nevýhoda: údaje o e-mailoch ukladá v USA, aj keď sa posielajú z Írska.
**Kedy prehodnotiť:** ak majú údaje ostať v EÚ alebo limit nestačí. Iný poskytovateľ (Brevo) znamená len zmenu
premenných a DNS záznamov.

---

## 2026-12-26 — Platí sa cez Stripe, banka chaty (365/ČSOB) sa zatiaľ nenapája
**Typ:** Rozhodnuté · **PR:** #209 (issue #163)

**Kontext:** Peniaze za noci chodia na účet v 365.bank, ktorá sa 1. 11. 2026 zlúčila s ČSOB. Zisťovali sme, či sa dá
z neho čítať zostatok a párovať platby ako z Fio.

**Rozhodnutie:** Platby ostávajú cez Stripe. IBAN účtu chaty sa doplní neskôr v nastaveniach Stripe ako účet na výplaty,
do repozitára nepatrí. Banka sa priamo nenapája.

**Čo sme zistili:**
- 365.bank aj ČSOB majú API (PSD2) so zostatkom a pohybmi, ale len pre firmy s licenciou na platobné služby.
- Klienti 365.bank prejdú do systémov ČSOB v roku 2027 (dátum nie je známy), IBAN zatiaľ ostáva.
- Sprostredkovateľ Enable Banking uvádza obe banky. Bezplatný režim je len na vlastné účty a osobné použitie, súhlas sa
  obnovuje zvyčajne každých 180 dní. Či vracia variabilný symbol, treba vyskúšať.
- Fio dá prístupový kľúč každému klientovi k vlastnému účtu, zadarmo.

**Dôvod:** Stripe je hotový a otestovaný, napojenie na 365.bank by sa pri presune do ČSOB mohlo pokaziť.
**Kedy prehodnotiť:** po presune do ČSOB, alebo ak majitelia založia pre chatu samostatný účet vo Fio.

---

## 2026-12-26 — Vypnuté platby nikoho neblokujú
**Typ:** Rozhodnuté · **PR:** #209 (issue #163)

**Kontext:** Dlh po splatnosti blokuje nové rezervácie. Bez zapnutých platieb by nikto nemal ako zaplatiť.

**Rozhodnutie:** O tom, či sa platí, rozhoduje iba `Payments.enabled?`. Keď sú platby vypnuté, nikto nič nedlží: žiadna
splatnosť, pripomienky ani blokovanie. V produkcii sa zapnú až ostrým kľúčom Stripe **a** dňom `PAYMENTS_SINCE`.
Pobyty, ktoré skončili pred ním, sa dlhom nestanú. Testovací kľúč v produkcii platby nezapne.

**Dôvod:** Zapnutie platieb nesmie rodine zo dňa na deň vyrobiť staré dlhy a testovacia platba nesmie vyzerať ako
skutočná. Chýbajúce nastavenie znamená vypnuté, nie rozbitú appku.
**Kedy prehodnotiť:** keď pribudne prevod na účet, `Payments.enabled?` musí poznať aj ten.

---

## 2026-12-26 — Bez štatistík, stav na účte až s Fio
**Typ:** Zamietnuté · **PR:** #208 (issue #207)

**Kontext:** Plán počítal s počtami rezervácií, rebríčkom ľudí a grafmi (Chart.js). Potrebné je skôr vidieť, koľko je na účte.

**Rozhodnutie:** Štatistiky a grafy sa robiť nebudú. Zostatok na účte pribudne do „Prehľadu platieb“ spolu s Fio
prevodmi, uvidia ho majitelia a admini.

**Dôvod:** Pri jednej chate a asi 20 ľuďoch by grafy mali málo údajov, a kto nezaplatil a koľko sa vybralo, appka už
ukazuje. Zostatok pozná iba banka, Stripe v testovacom móde nie.
**Kedy prehodnotiť:** po dohode s majiteľmi na účte pre chatu; ročný súhrn pobytov po prvej sezóne, ak by chýbal.

---

## 2026-12-26 — Profil sa dá čítať offline, tajná adresa nie
**Typ:** Rozhodnuté · **PR:** #206 (issue #200)

**Kontext:** Profil sa offline neukladal, lebo obsahoval tajnú adresu kalendára.

**Rozhodnutie:** Adresa má vlastnú stránku `/calendar_token` a do profilu sa načíta až po rozkliknutí. Service worker
ju neukladá, samotný profil áno. Úpravy a odhlásenie sú bez spojenia vypnuté.

**Dôvod:** Kto má adresu, vidí obsadenosť chaty bez prihlásenia, preto nesmie ostať uložená v zariadení.
Odhlásenie musí potvrdiť server, inak by prihlásenie platilo ďalej.
**Kedy prehodnotiť:** ak by do profilu pribudol ďalší tajný údaj, musí ísť tou istou cestou.

---

## 2026-12-26 — Podrobnosti počasia v jednom JSON stĺpci
**Typ:** Rozhodnuté · **PR:** #202 (issue #198)

**Kontext:** Po kliknutí na deň sa ukáže jeho priebeh po 3 hodinách, vietor, zrážky a slnko.

**Rozhodnutie:** Deň sa rozbalí priamo v karte počasia (`<details>`, bez ďalšej požiadavky, takže ide aj offline);
vpravo ostáva len rezervácia. Všetko príde v tej istej požiadavke na Open-Meteo. Hodiny sa hneď zoskupia po troch (platí najhoršie
počasie z nich) a uložia do stĺpca `weather_days.details` (`jsonb`), nie do vlastnej tabuľky.

**Dôvod:** Podrobnosti sa iba zobrazujú, nikdy sa podľa nich nehľadá, a každé 3 hodiny sa celé prepíšu.
**Kedy prehodnotiť:** ak by sa podľa hodín filtrovalo alebo počítalo.

---

## 2026-12-26 — Offline režim len na čítanie
**Typ:** Pridané · **PR:** #201 (issue #197)

**Kontext:** Na chate býva slabý signál a appka bez internetu neukázala nič.

**Rozhodnutie:** Service worker si po otvorení appky sám uloží kalendár, rezervácie a nástenku (najviac 14 dní).
Vždy sa pýta najprv servera, kópiu ukáže až pri výpadku alebo po 3 sekundách čakania, s časom uloženia
a vypnutými formulármi. Zmenu spojenia na chvíľu oznámi „matné sklo“ cez celú obrazovku, natrvalo nie, lebo by bránilo čítaniu. Odhlásenie kópie zmaže.

**Dôvod:** Či je termín voľný, vie iba server, preto sa offline nedá rezervovať ani platiť. Profil sa neukladá,
lebo je v ňom tajná adresa kalendára. Turbo má podporu offline zatiaľ len v návrhu (hotwired/turbo#1427),
preto vlastný skript s rovnakým postupom. Odosielanie zmien na pozadí iPhone nepodporuje.
**Kedy prehodnotiť:** keď podpora vyjde v Turbo, alebo ak by rodina chcela offline odškrtávať zásoby.

---

## 2026-12-25 — Počasie z Open-Meteo namiesto OpenWeatherMap
**Typ:** Rozhodnuté · **PR:** #196 (issue #193)

**Kontext:** Plán počítal s OpenWeatherMap, ktorý potrebuje účet a kľúč.

**Rozhodnutie:** Predpoveď je z **Open-Meteo**. `FetchWeatherJob` ju sťahuje každé 3 hodiny do tabuľky
`weather_days`. Vľavo pri kalendári je prehľad na 7 dní, vpravo počasie pre
vybraný termín alebo otvorený pobyt. Poloha je konštanta (obec Veľké Uherce).

**Dôvod:** Bez registrácie a bez tajomstva v nastaveniach, 16 dní dopredu. Zadarmo pre súkromné appky bez
reklám a predplatného do 10 000 volaní denne, my robíme 8. Podmienkou je odkaz na zdroj pri predpovedi.
Pri výpadku ostane posledná predpoveď s časom.
**Kedy prehodnotiť:** ak by appka prestala byť súkromná, alebo pribudla druhá chata (poloha do `Cabin`).

---

## 2026-12-25 — Fotky: iba pre prihlásených, albumy podľa ročných období, na disku
**Typ:** Pridané · **PR:** #194 (issue #191)

**Kontext:** Active Storage dáva súborom verejné odkazy: kto odkaz má, otvorí fotku aj bez prihlásenia.
Plán počítal s cloudovým úložiskom a fotkami pri rezerváciách.

**Rozhodnutie:**
- Routes Active Storage sú vypnuté, fotky posiela `PhotosController#image` po prihlásení.
- Album je ročné obdobie podľa dátumu odfotenia (EXIF), bez dátumu podľa dňa nahrania. Nikto ich nezakladá.
- Náhľady sa robia hneď pri nahratí, poškodený súbor sa tak odmietne. Nenesú polohu (GPS), originál áno.
- Fotky sa nahrávajú po jednej, výpadok signálu stojí jednu fotku, nie celú dávku.
- Nahráva sa cez Rails, bez Uppy a podpísaných URL. Tie posielajú súbor z prehliadača rovno do cloudu
  (S3), pri disku servera by nič neušetrili.
- Súbory sú na disku servera. HEIC sa neprijíma, iPhone ho pri výbere prevedie na JPEG.

**Dôvod:** Rodinné fotky nemajú byť verejné. Pri ~20 ľuďoch disk stačí a je zadarmo, cloud je zmena
jedného nastavenia.
**Kedy prehodnotiť:** pri deployi – zálohovať treba aj priečinok s fotkami, nielen databázu. Ak by disk
nestačil → Cloudflare R2 alebo S3, vtedy aj podpísané URL (Active Storage direct upload).

---

## 2026-12-25 — iCal feed: token za otáznikom, bez poznámok
**Typ:** Pridané · **PR:** #186 (issue #181)

**Kontext:** Kalendár v telefóne sa nevie prihlásiť, preto ho k pobytom pustí tajná adresa. Plán počítal
s tvarom `/calendar/<token>.ics`.

**Rozhodnutie:**
- Adresa je `/calendar_feed.ics?token=…`.
- Token vznikne až po kliknutí v profile. Nová adresa starú zruší.
- Vo feede sú mená, termín a odkaz na detail. Poznámky a dôvody blokovania v ňom nie sú.
- Pobyty sa v kalendári neukazujú ako „zaneprázdnený“.

**Dôvod:** Rails v logu skrýva parametre, nie časti cesty, token v ceste by sa teda logoval. Kto kalendár
nepoužíva, nemá adresu, ktorá by mohla uniknúť. Feed si sťahuje Google a Apple, preto v ňom je iba to,
čo treba (v poznámke môže byť napríklad kód od brány).
**Kedy prehodnotiť:** po deployi overiť odber v Apple aj Google kalendári, na localhost sa nedostanú.

---

## 2026-12-25 — Živý kalendár posiela signál, nie HTML, cez Redis
**Typ:** Pridané · **PR:** #185 (issue #180)

**Kontext:** Plán počítal s tým, že server pošle všetkým hotový kalendár (`broadcast_replace_to`) cez
Solid Cable. Každý používateľ však vidí vlastné pobyty inou farbou.

**Rozhodnutie:**
- Po vytvorení, zrušení a „neprišiel som“ odíde iba signál. Prehliadač si načíta svoj kalendár, výber
  dátumov a formulár ostanú.
- Prehliadač, ktorý zmenu spôsobil, signál ignoruje (`X-Turbo-Request-Id`), inak by mohol prísť o hlášku.
- Po výpadku spojenia alebo návrate cez „Späť“ sa kalendár načíta znova.
- Action Cable v produkcii používa Redis, ktorý už beží kvôli Sidekiqu.

**Dôvod:** Signál nenesie žiadne údaje a farby počíta stále jeden kód na serveri. Pri ~20 ľuďoch je
jedna požiadavka navyše zanedbateľná.
**Kedy prehodnotiť:** ak by sme sa zbavovali Redisu → Solid Cable.

---

## 2026-12-25 — Bez SMS, notifikácie iba e-mailom, odstránený `twilio-ruby`
**Typ:** Odstránené · **PR:** #183 (issue #178)

**Kontext:** Plán od začiatku počítal so SMS cez Twilio. Gem bol v `Gemfile`, ale nikde sa nepoužíval.

**Rozhodnutie:** SMS nebudú. O zrušení, pridaní na pobyt a blížiacom sa príchode informujú e-maily.
Telefón v profile ostáva, rodina ho používa na dohodu.
**Dôvod:** Pri ~20 ľuďoch by SMS hovorila to isté čo e-mail, každá stojí peniaze a pribudol by účet,
kľúče a ďalšie možné chyby.
**Kedy prehodnotiť:** ak niekto z rodiny e-maily nečíta. Prvou voľbou sú vtedy upozornenia z PWA (M6),
sú zadarmo.

---

## 2026-12-25 — Nedokončené platby sa overujú každé ráno, pobyt má najviac 30 nocí
**Typ:** Pridané · **PR:** #175 (issue #172)

**Kontext:** Analýza chýb ukázala, že platba, ktorej overenie Stripe odmietol, ostala navždy „Overujeme“
a zmizla aj z prehľadu nezaplatených. Pobyt sa dal rezervovať do roku 9999.

**Rozhodnutie:**
- `RecheckPaymentsJob` sa denne o 8:00 znova opýta Stripe na platby staršie ako hodinu bez konečného
  stavu. Majitelia ich vidia v prehľade platieb zvlášť, nie ako dlh.
- Pobyt má najviac 30 nocí. Pobyt aj blokovanie môžu končiť najviac 2 roky dopredu. Platí iba pri vytvorení.
- Neviditeľný znak (null byte) v parametroch → odpoveď 400 pre všetky stránky na jednom mieste.

**Dôvod:** Vrátiť platbu do stavu „nezaplatené“ by bolo nebezpečné, človek už mohol zaplatiť a zaplatil by
znova. Kontrola o 8:00 zachytí aj stratený webhook, a to pred pripomienkami o 9:00.
**Kedy prehodnotiť:** ak niekto potrebuje dlhší pobyt; ak platby ostanú v overovaní aj po rannej kontrole.

---

## 2026-12-25 — Písmo v jednom súbore kvôli medzerám pri „ľ“ a „ď“
**Typ:** Rozhodnuté · **PR:** #167 (issue #166)

**Kontext:** Plus Jakarta Sans bolo v dvoch súboroch (`latin` a `latin-ext`). „ľ“ a „a“ boli každé v inom,
prehliadač preto nepoužil kerning a „Prehľad“ vyzeral roztrhnutý.

**Rozhodnutie:** Jeden súbor `plus-jakarta-sans-wght-normal.woff2` s latinkou aj rozšírenou latinkou,
vyrobený cez `pyftsubset` z pôvodného písma v repozitári `google/fonts` (verzia 2.071, funkcie
`kern,mark,mkmk,ccmp,locl`).
**Dôvod:** Slovenský text aj tak vždy potreboval oba súbory. Jeden má 34 kB, dva mali spolu 49 kB.
**Kedy prehodnotiť:** pri zmene písma. Súbor nikdy nedeliť medzi slovenské znaky a základnú latinku.

---

## 2026-12-25 — Pripomienky platby raz denne cez `sidekiq-cron`
**Typ:** Pridané · **PR:** #164 (issue #157)

**Kontext:** Platí sa až po pobyte, ľahko sa na to zabudne a dlh potom blokuje nové rezervácie.

**Rozhodnutie:**
- `PaymentReminderJob` beží denne o 9:00 nášho času (`config/schedule.yml`) a hľadá nezaplatené pobyty.
- Dva e-maily: deň po odchode a deň po splatnosti. Kedy odišli, je pri rezervácii
  (`payment_reminded_at`, `overdue_reminded_at`).
- Pobyt po splatnosti dostane iba druhý e-mail, aj keby prvý nestihol odísť.

**Dôvod:** Job naplánovaný dopredu pri každej rezervácii by sa musel rušiť pri zrušení a zaplatení.
Denná kontrola sa pozrie na aktuálny stav a po výpadku sa sama dobehne.
**Kedy prehodnotiť:** keď pribudnú SMS (M5), aby neprišla tá istá pripomienka dvakrát.

---

## 2026-12-25 — Zaplatené potvrdzuje iba Stripe, cez webhook a spätné overenie
**Typ:** Pridané · **PR:** #161 (issue #155)

**Kontext:** Adresu, na ktorú sa človek vráti zo Stripe, si môže otvoriť hocikto. Nie je to dôkaz platby.

**Rozhodnutie:**
- Webhook overí podpis a iba zaradí `ConfirmPaymentJob`. Job si stav, sumu a menu zistí priamo
  v Stripe, obsahu správy neverí.
- Rovnaký job spustí aj návrat z platobnej stránky. Platba sa tak potvrdí, aj keď sa webhook stratí.
- Nový stav `verifying` („Overujeme platbu“): peniaze odišli, čakáme na potvrdenie. Nedá sa platiť znova.
- Tabuľku udalostí nemáme. Opakovanú správu zastaví zámok riadku a unikátne indexy.
- Nesúlad sumy, dvojitá platba alebo platba po zrušení → chyba v `/errors` a e-mail adminovi.
- Lokálne webhooky preposiela Stripe CLI (služba `stripe`), kľúč uloží `just stripe-secret`.

**Dôvod:** Stripe posiela správy opakovane a nie vždy v poradí. Keď sa vždy pýtame na aktuálny stav,
na počte ani poradí nezáleží.
**Kedy prehodnotiť:** pri deployi (M7) treba v Stripe vytvoriť webhook na verejnú adresu.

---

## 2026-12-25 — Platba kartou cez Stripe Checkout
**Typ:** Pridané · **PR:** #160 (issue #154)

**Kontext:** Rezervujúci má vedieť zaplatiť pobyt kartou, hneď po rezervácii alebo neskôr.

**Rozhodnutie:**
- Platí sa na stránke Stripe (Checkout). Údaje karty nikdy neprejdú našou aplikáciou.
- Suma ide vždy zo servera, meno ani e-mail do Stripe neposielame.
- Rezervácia má najviac jednu otvorenú platbu (index v databáze). Druhý klik otvorí tú istú stránku;
  súbežné kliky rieši idempotency key.
- Zrušenie alebo „neprišiel som“ zneplatní otvorenú stránku v jobe `ClosePaymentJob`.
- Návrat zo Stripe nie je dôkaz platby. Zaplatené nastaví až webhook (#155).
- Bez kľúča je platenie vypnuté, ostrý kľúč sa mimo produkcie odmietne, testy kľúč z `.env` nevidia.

**Dôvod:** Vlastný formulár na kartu by znamenal prísnejšie bezpečnostné povinnosti a viac kódu.
Stratégia (`Payments::StripeStrategy`) nechá miesto pre prevod na účet vo Fio.
**Kedy prehodnotiť:** keď pribudne Fio (M6) a bude treba vyberať medzi dvoma spôsobmi.

---

## 2026-12-25 — Platba je samostatný záznam, stav pobytu sa počíta
**Typ:** Rozhodnuté · **PR:** #159 (issue #153)

**Kontext:** Pri rezervácii treba vidieť, či je zaplatená, nezaplatená alebo po splatnosti.

**Rozhodnutie:**
- `Payment` je jeden pokus o platbu (`pending` / `paid` / `failed`). Rezervácia ich môže mať viac,
  zaplatenú najviac jednu.
- Stav platby sa do rezervácie neukladá, počíta ho `Reservation#payment_state`.
- Jedinečnosť zaplatenej platby a ID u poskytovateľa stráži databáza, nie iba validácia.
- Rezervácia, ktorá má platbu, sa nedá vymazať.
- Stav platby vidí iba rezervujúci, owner a admin.

**Dôvod:** „Po splatnosti“ závisí od dnešného dátumu. Uložený stav by musel každý deň prepisovať job
a mohol by sa rozísť so skutočnosťou. Indexy ochránia pred dvojitou platbou aj vtedy, keď Stripe
pošle to isté oznámenie dvakrát naraz.
**Kedy prehodnotiť:** ak by sa pobyt dal platiť na viac častí.

---

## 2026-12-25 — Testy v prehliadači: Selenium v samostatnom kontajneri
**Typ:** Pridané / Odstránené · **PR:** #148 (issue #137)

**Kontext:** Request specy nespustia JavaScript. Chybu, keď sa po zablokovaní termínu neobnovil
kalendár (#122), zachytil iba ručný skript v prehliadači.

**Rozhodnutie:**
- System specy (Capybara + Selenium) iba pre **kľúčové toky s JavaScriptom**: rezervácia z panela
  aj na mobile, detail a zrušenie cez potvrdzovacie okno, blokovanie termínu.
- Lokálne beží Chromium v službe `selenium` (profil `test`), spustí ju iba `just test-system`.
  V CI sa použije Chrome z runnera.
- `webdrivers` je odstránený: nie je udržiavaný a držal Selenium na 4.10. Ovládač si dnes nájde
  Selenium sám.
- Testy chodia na IP adresu kontajnera, nie na `http://app`: `.app` je doména s vynúteným HTTPS.

**Dôvod:** V Alpine obraze aplikácie Chrome nie je a zväčšil by ho o stovky MB. System specy sú
pomalé, preto `just test` ostáva bez nich; CI spúšťa všetko.
**Kedy prehodnotiť:** ak by boli testy nestabilné alebo CI príliš pomalé.

---

## 2026-12-25 — `solid_errors` v hlavnej databáze, odstránený `newrelic_rpm`
**Typ:** Pridané / Odstránené · **PR:** #147 (issue #129)

**Kontext:** Namiesto Sentry zbiera chyby `solid_errors` (dôvod je v zázname o deployi na konci).

**Rozhodnutie:**
- Tabuľky sú v **hlavnej databáze**, cez bežnú migráciu; gem odporúča samostatnú.
- Prehľad na `/errors` vidí **iba admin** (Pundit). Je to vlastná stránka v našom dizajne; engine gemu
  nie je pripojený, lebo jeho UI je anglické, vyzerá inak a prepísané šablóny by záviseli od jeho vnútra.
- E-mail príde iba pri **novej alebo znova vzniknutej** chybe, vyriešené sa mažú po 30 dňoch.
- Parametre requestov a argumenty jobov sa neukladajú. Z databázových chýb sa ukladá iba prvý riadok.
- Zlyhané Sidekiq joby hlási middleware v `lib/job_errors.rb`: Sidekiq sám nahlási iba svoj obal
  `JobRetry::Handled` a Rails potom príčinu považuje za už nahlásenú. Ten istý súbor odstraňuje argumenty jobov z logu.
- `newrelic_rpm` je preč, nebol nastavený a dva nástroje netreba.

**Dôvod:** Pre ~20 ľudí by druhá databáza znamenala iba viac správy a záloh. PostgreSQL pri chybe
cituje celý riadok tabuľky, teda aj e-mail alebo telefón, preto sa detail odreže.
**Kedy prehodnotiť:** ak by chyby zaťažovali hlavnú databázu. Pri upgrade gemu overiť zmenu schémy
(stráži to spec so `SolidErrors.migrated?`).

---

## 2026-12-25 — Ako admin sa nedá pozvať nikto
**Typ:** Rozhodnuté · **PR:** #146

**Kontext:** Admin mohol v pozvánke vybrať akúkoľvek rolu, aj admina.

**Rozhodnutie:** Pozvať sa dá iba člen alebo majiteľ (zaškrtávacie políčko, vidí ho iba admin). Rolu
`admin` odmietne aj server (`InvitationPolicy#assignable_roles`). Owner naďalej pozýva iba členov.

**Dôvod:** Aplikáciu spravuje jeden admin; omylom poslaná pozvánka by dala plné práva.
**Kedy prehodnotiť:** ak pribudne druhý správca.

---

## 2026-12-25 — E-maily cez Sidekiq a SMTP, lokálne Mailpit namiesto `letter_opener_web`
**Typ:** Pridané / Odstránené · **PR:** #146 (issue #145)

**Kontext:** Devise posielal e-maily priamo počas requestu. Pri výpadku SMTP by sa pozvánka stratila.

**Rozhodnutie:**
- E-maily idú cez `deliver_later` a vlastný `MailDeliveryJob`, zaradí sa až po commite.
- Lokálne ich cez SMTP zachytí **Mailpit** (`localhost:8025`); `letter_opener_web` je odstránený.
- Argumenty jobov sa nelogujú: `log_arguments = false` pre Rails a vlastný obal error handlera
  v `lib/job_errors.rb`.
- V produkcii bude **Resend cez SMTP** (#127), záloha je Brevo.

**Dôvod:** Sidekiq zlyhané odoslanie zopakuje a dev používa SMTP rovnako ako produkcia. Sidekiq pri
chybe sám vypíše celý job aj s tokenom na reset hesla, nastavenie v Rails to nezakryje. Token je
v Redise, kým sa e-mail neodošle; Redis preto nesmie byť verejne dostupný. SES API s emulátorom
(fakecloud) by znamenalo ďalší gem a AWS účet, pre ~20 ľudí zbytočne.
**Kedy prehodnotiť:** ak nestačí limit Resendu, alebo pri major verzii Sidekiqu (overiť log chyby).

---

## 2026-12-25 — Deploy až na konci, `solid_errors` namiesto Sentry
**Typ:** Rozhodnuté · **PR:** #146 (issue #145)

**Kontext:** M3 mal byť prvý deploy a chyby malo zbierať Sentry.

**Rozhodnutie:** Deploy je posledný milestone (**M7**), po všetkých funkciách. M3 sú základy pred
platbami: e-maily, chyby, testy v prehliadači. Chyby bude ukladať `solid_errors` do našej databázy (#129).

**Dôvod:** Kým aplikáciu nikto nepoužíva, server by bol iba náklad a údržba. Sentry je ďalší účet
a údaje o chybách by odchádzali tretej strane. Nevýhoda: pád celého servera `solid_errors`
nezapíše, preto pri deployi pribudne externá kontrola `/up` (#126).
**Kedy prehodnotiť:** ak by rodina chcela aplikáciu používať skôr.

---

## 2026-12-25 — Blokovanie termínu: spoločné pre majiteľov, zrušiteľné do konca
**Typ:** Rozhodnuté · **PR:** #142 (issue #122)

**Kontext:** Blokovanie je rezervácia s `kind: block` (#122). Bolo treba určiť, kto ho spravuje, dokedy
sa dá zrušiť a kde sa ukazuje.

**Rozhodnutie:**
- Blokovanie zadá a zruší **ktorýkoľvek owner/admin**, nielen ten, kto ho vytvoril.
- Zrušiť sa dá **až do konca blokovania** (pobyt iba do dňa príchodu).
- V Mojich rezerváciách sa neukazuje, spravuje sa z kalendára.
- Osoby pri blokovaní model zahodí, cena je tak vždy 0.
- Zrušenú rezerváciu vidí v detaile okrem rezervujúceho aj owner/admin (po zrušení ostáva na jej stránke).

**Dôvod:** Oprava sa môže skončiť skôr a termín má byť hneď voľný; nič sa pri ňom neplatí. Chatu
spravujú majitelia spoločne.
**Kedy prehodnotiť:** ak by majitelia chceli blokovanie iba pre seba.

---

## 2026-12-25 — Panel vedľa kalendára cez Turbo Frames, kapacita iba upozorňuje
**Typ:** Rozhodnuté · **PR:** #141 (issue #139)

**Kontext:** Detail rezervácie a formulár sa majú otvoriť bez opustenia kalendára (#139). Zároveň
bolo treba rozhodnúť, či kapacita chaty obmedzuje počet osôb.

**Rozhodnutie:**
- Detail aj formulár sú bežné stránky (`reservations#show`, `#new`); kalendár z nich berie iba Turbo Frame.
- Detail je jeden `<dialog>`: na mobile modálny spodný panel, na desktope súčasť bočného panela.
- Panel ukazuje **vždy jednu vec**: výzvu na výber, detail, alebo formulár (až po výbere termínu).
  Zmestí sa na obrazovku – cena a tlačidlo sú stále viditeľné, posúva sa iba stred.
- V paneli sa termín mení iba v kalendári; dátumové polia sú len na samostatnej stránke.
- Na mobile sa lišta s termínom ukáže až po výbere, aby neprekrývala obsah.
- Formulár v paneli sa načíta až keď je viditeľný (`loading: lazy`), na mobile sa nenačíta vôbec.
- Presmerovanie z rámca otvorí celú stránku; `flash.keep` pri požiadavkách z rámca zachová hlášku.
- Prekročenie **kapacity chaty iba upozorní**, rezerváciu nezablokuje.
- Zrušenú rezerváciu vidí v detaile iba jej rezervujúci.

**Dôvod:** Jedna šablóna pre mobil aj desktop, bez samostatného API. Rodina sa vie dohodnúť na
prístelkách, tvrdý limit by prekážal.
**Kedy prehodnotiť:** ak by upozornenie na kapacitu nestačilo.

---

## 2026-12-25 — Kto ide: cena podľa osôb, účet spolucestujúceho sa nedá zmazať
**Typ:** Rozhodnuté · **PR:** #140 (issue #91)

**Kontext:** Rezervácia dostala spolucestujúcich, počet hostí a poznámku (#91). Cena závisí od počtu
osôb a prepočítava sa pri každom uložení, takže sa po rezervácii nesmie zmeniť počet spolucestujúcich.

**Rozhodnutie:**
- Používateľ, ktorý je niekde spolucestujúci, sa **nedá zmazať** (`restrict_with_error` + cudzí kľúč),
  rovnako ako používateľ s rezerváciami.
- Hostí je najviac **20** (validácia + DB constraint), poznámka má najviac 500 znakov.
- Vybrať sa dá každý používateľ okrem adminov (správcovský účet), aj ten, kto pozvánku ešte neprijal.
- Cena vo formulári (Stimulus) je len odhad, záväzne ju počíta server.
- #91 je rozdelená: detail rezervácie a formulár vedľa kalendára sú v #139.

**Dôvod:** Zmazanie účtu by spätne zmenilo cenu a históriu pobytov. Pri ~20 používateľoch účty mazať
netreba.
**Kedy prehodnotiť:** ak bude treba mazať účty (napr. žiadosť podľa GDPR) → anonymizácia.

---

## 2026-12-25 — Kalendár ako domovská stránka, bez system testov zatiaľ
**Typ:** Rozhodnuté · **PR:** #138 (issue #79)

**Kontext:** Kalendár obsadenosti (#79) – kde bude, ako počíta stavy dní, ako JS vie o obsadenosti
v iných mesiacoch a ako ho testovať.

**Rozhodnutie:**
- Kalendár je **domovská stránka** (`/` = `calendars#show`), podľa dizajnu #88. „Pozvať člena“ je v profile.
- Stavy dní počíta PORO `CalendarMonth` v `app/models` (nie service) – čistá logika bez vedľajších
  efektov, testovaná model specom.
- Stimulus dostane **všetky budúce obsadené noci** ako JSON, takže výber termínu funguje aj cez
  hranicu mesiacov, hoci Turbo Frame vymení iba mriežku.
- **Bez system specov** zatiaľ: v Alpine kontajneri nie je Chrome. JS je malý a overuje sa ručne;
  system testy so Selenium službou → #137 (M3).
- Detail rezervácie a formulár v bočnom paneli prídu v #91.

**Dôvod:** Pre ~20 používateľov je zoznam budúcich nocí malý (stovky dátumov), jednoduchší než API
na dotazy po mesiacoch. Selenium infra by zdvojnásobila PR kvôli jednému controlleru.
**Kedy prehodnotiť:** keď pribudne viac JS logiky (napr. formulár v #91) → #137.

---

## 2026-12-24 — No-show: okno nadväzuje na zrušenie, termín ostáva obsadený
**Typ:** Rozhodnuté · **PR:** #136 (issue #78)

**Kontext:** Rezervujúci si označuje „neprišiel som“ (#78). Bolo treba určiť, odkedy to ide a či sa
tým uvoľnia dni.

**Rozhodnutie:**
- „Neprišiel som“ ide **od dňa po príchode do splatnosti** (`check_out + 7`) vrátane. Do dňa príchodu
  vrátane sa rezervácia ruší, takže sa okná neprekrývajú a v UI je vždy najviac jedna z akcií.
- Označuje **iba rezervujúci**, ani owner/admin nie.
- No-show **neuvoľňuje termín** — exclusion constraint vynecháva iba `cancelled`.

**Dôvod:** Jedna akcia v danom čase je jasnejšia než dve s rovnakým výsledkom. No-show je záznam
o minulom pobyte; uvoľňovať zvyšné noci počas pobytu by bol samostatný prípad, ktorý zatiaľ nikto
nepotrebuje.
**Kedy prehodnotiť:** ak bude treba počas pobytu uvoľniť zvyšné noci pre iných.

---

## 2026-12-24 — Zrušenie do dňa príchodu, viac chát cez prepínač, rezervácie zatiaľ bez service objektu
**Typ:** Rozhodnuté · **PR:** #135 (issue #77)

**Kontext:** Pri vytváraní a rušení rezervácií (#77) bolo treba určiť lehotu na zrušenie, ako aplikácia
nájde chatu a či pridať `Reservations::CreateService`.

**Rozhodnutie:**
- Zrušiť sa dá **do dňa príchodu vrátane**; owner/admin môže zrušiť cudziu rezerváciu v rovnakej lehote.
  Potom ostáva iba „neprišiel som“ (#78). Minulé pobyty sa nemenia.
- Chatu poskytuje `current_cabin` v `ApplicationController` (zatiaľ `Cabin.first!`), chata je v seeds.
  Ak raz pribudne ďalšia chata, zmení sa iba tento helper a do navigácie príde **prepínač chát (session)**
  – nie dropdown pri prihlásení (prihlásenie hovorí, kto si; chata je kontext po prihlásení).
- **Bez `Reservations::CreateService`:** cenu aj obsadený termín rieši model, service by bol iba obal
  nad `save`. Pridáme ho v M4, keď pribudne blokovanie nezaplatených rezervácií a platba.

**Dôvod:** Zrušenie v deň príchodu ešte uvoľní termín pre iných. Jeden helper na chatu je najlacnejšia
príprava na viac chát. Service objekt bez logiky je zbytočná vrstva (YAGNI).

**Kedy prehodnotiť:** keď pribudne druhá chata; keď v M4 pribudne logika pri vytváraní rezervácie
(vtedy service – pozor, `save` vo vonkajšej transakcii potrebuje `transaction(requires_new: true)`).

## 2026-12-24 — Upgrade Ruby 4.0.9 → 4.0.10 (Ruby2Shell)
**Typ:** Rozhodnuté · **PR:** #131 (issue #130)

**Kontext:** Brakeman 8.1.1 (bump kvôli `--ensure-latest`) hlási kritickú zraniteľnosť
CVE-2026-132825 „Ruby2Shell“ v Ruby 4.0.0–4.0.9: pretečenie haldy pri zmene veľkosti písmen
v reťazci → vzdialené spustenie kódu. Opravené v Ruby 4.0.10 (18. 11. 2026). CI `scan_ruby` padal.

**Rozhodnutie:** Prechod na Ruby 4.0.10 (`.ruby-version`, Dockerfile). Hlásenie sme neignorovali
v `config/brakeman.ignore`.

**Dôvod:** Patch verzia bez zmien API, oprava kritickej chyby a odblokovanie CI. Ostatné bezpečnostné
bumpy gemov stále riešime až pred deployom (#109).

**Kedy prehodnotiť:** —

## 2026-12-24 — Rezervácia si ukladá cenu za osobu a noc, kontrola termínu aj v DB
**Typ:** Rozhodnuté · **PR:** #121 (issue #75)

**Kontext:** Cena je 2,50 € za osobu a noc, no stĺpec `Cabin#price_per_night_cents` názvom
naznačoval cenu za celú noc. Počet osôb pribudne až v #91.

**Rozhodnutie:** Stĺpec premenovaný na `price_per_person_night_cents`. `Reservation` si pri vytvorení
uloží kópiu tejto ceny a `total_cents = cena × osoby × noci` počíta server (osoby sú zatiaľ 1).
`check_out > check_in` stráži aj PostgreSQL check constraint. Používateľa ani chatu s rezerváciami
nejde zmazať (`restrict_with_error`).

**Dôvod:** Zmena ceny chaty nesmie zmeniť už vytvorené rezervácie ani platby. Premenovanie pred
prvými reálnymi dátami je lacné a #91 už len doplní počet osôb bez ďalšej migrácie ceny. Check
constraint chráni dáta aj pri zápise mimo modelu.

**Kedy prehodnotiť:** ak by cena závisela od sezóny alebo by deti mali zníženú cenu.

## 2026-12-24 — Zamietnuté React knižnice komponentov (Base UI, shadcn/ui, Aceternity UI)
**Typ:** Zamietnuté · **PR:** #125

**Kontext:** Zvažovali sme populárne knižnice komponentov Base UI, shadcn/ui a Aceternity UI. Všetky
tri sú pre React: Base UI sú neštylované primitívy, shadcn/ui hotové komponenty na Base UI / Radix,
Aceternity animácie pre landing pages (časť platená).

**Rozhodnutie:** Ostávame pri Hotwire + Tailwind 4 tokenoch a vlastných partials (`UiHelper`,
`shared/*`, `/styleguide`). Zložitejšie prvky riešime natívne v prehliadači (`<dialog>`, atribút
`popover`) a malými Stimulus controllermi. Zamietli sme aj Rails porty (RubyUI, shadcn-phlex – pridávajú
Phlex a sú mladé; shadcn-rails – už sa aktívne nevyvíja).

**Dôvod:** React by priniesol JS bundler a druhý spôsob vykresľovania vedľa Turbo, popieral by výhody
Hotwire a skomplikoval Hotwire Native. Komponentov je málo a máme schválený vlastný dizajn (#88).

**Kedy prehodnotiť:** ak by sme potrebovali veľa hotových komponentov → najprv
[Basecoat](https://github.com/hunvreus/basecoat) (vzhľad shadcn v čistom HTML/CSS, bez Reactu),
napojený na naše tokeny.

## 2026-10-31 — `rate_limit` z Rails 8 namiesto Rack::Attack a Devise `lockable`
**Typ:** Rozhodnuté · **PR:** #118

**Kontext:** Prihlásenie a reset hesla nemali obmedzenie pokusov.

**Rozhodnutie:** Vlastné `Users::SessionsController` a `Users::PasswordsController` s `rate_limit`
podľa IP: prihlásenie 10 / 3 min, reset hesla 5 / 15 min. Po prekročení sa formulár znova zobrazí
s HTTP 429 a slovenskou hláškou. Test beží na `:memory_store` (čistí sa pred každým testom), lebo
`:null_store` nič nepočíta.

**Dôvod:** `rate_limit` je vstavaný a stačí na ~20 ľudí – Rack::Attack netreba. Devise `lockable`
nechceme: útočník by vedel zamknúť cudzí účet. Limit je dosť vysoký, aby rodina za jednou Wi-Fi
nenarazila pri bežných preklepoch.

**Kedy prehodnotiť:** pri deployi (M3) – počítadlá sú v `Rails.cache`, ktorý v produkcii ešte nie je
nastavený; musí byť zdieľaný medzi procesmi (Solid Cache) a `request.remote_ip` musí za proxy vracať
skutočnú IP klienta, inak limit platí pre všetkých naraz.

## 2026-10-31 — `devise_invitable` 2.0, nie 3.0
**Typ:** Rozhodnuté · **PR:** #117

**Kontext:** `devise_invitable` 3.0.0 vyšiel 28. 10. 2026 (3 dni pred týmto rozhodnutím) – pozvánky
presunul do vlastnej tabuľky `devise_invitations` a `User` vytvára až pri prijatí. Verzia 3.0.2 však
pri generovaní tokenu stále kontroluje unikátnosť v stĺpci `users.invitation_token`, ktorý v novej
schéme neexistuje → každé pozvanie padá na `PG::UndefinedColumn`.

**Rozhodnutie:** `devise_invitable ~> 2.0, >= 2.0.14` (podporuje Devise 5). Stĺpce pozvánky sú priamo
v `users`. Pozývajúci zadá e-mail a **meno** (`name` je `NOT NULL`, `validate_on_invite = true`),
platnosť 7 dní. Owner pozýva iba `member`, admin akúkoľvek rolu (`InvitationPolicy#assignable_roles`).

**Dôvod:** Overená verzia s jednoduchšou schémou; pre ~20 ľudí výhody v3 (viac pozvánok na jeden
e-mail, viac pozývajúcich) nepotrebujeme. Opravovať čerstvú major verziu monkey-patchom nechceme.

**Kedy prehodnotiť:** keď v3 dozrie (opravené generovanie tokenu, pár patch verzií) – prechod cez
`devise_invitable:upgrade User`. Nová major verzia nemusí mať chyby, ale nech má aspoň pár týždňov.

## 2026-10-31 — Pundit „všetko zakázané“ + povinné `authorize`
**Typ:** Rozhodnuté · **PR:** #114

**Kontext:** Roly `member`/`owner`/`admin` (`enum` na `User`) a prvé policy.

**Rozhodnutie:** `ApplicationPolicy` zakazuje všetko, každá policy povoľuje iba explicitne.
`after_action :verify_authorized` v `ApplicationController` (okrem Devise) – akcia bez `authorize`
spadne; stránky bez autorizácie (úvod, styleguide) to vypínajú výslovne `skip_after_action`.
`Scope#resolve` bez definície vyhodí chybu (nie prázdny zoznam). Zamietnutie → presmerovanie späť
s hláškou. Posledného admina chráni aj validácia v modeli.

**Dôvod:** Zabudnuté `authorize` je najčastejšia diera v autorizácii – takto ju zachytí test, nie
používateľ. Pravidlo „admin nemení vlastnú rolu“ v policy samo stačí na to, aby admin nezmizol cez UI;
validácia v modeli kryje aj konzolu a budúci kód.

**Kedy prehodnotiť:** —

## 2026-10-31 — Devise bez registrácie, paranoid mode, telefón bez extra gemu
**Typ:** Rozhodnuté · **PR:** #110

**Kontext:** Prvý `User` model a prihlásenie e-mail + heslo.

**Rozhodnutie:** Devise moduly `database_authenticatable`, `recoverable`, `rememberable`,
`validatable` – bez `registerable` (route `/users/sign_up` neexistuje). `config.paranoid = true`,
heslo min. 8 znakov. Telefón voliteľný, normalizovaný (`normalizes`: preč medzery/pomlčky/zátvorky,
`00` → `+`) a validovaný regexom na E.164; číslo bez predvoľby (`0901…`) je nevalidné.

**Dôvod:** Paranoid mode dáva rovnakú hlášku pre existujúci aj neexistujúci e-mail (pri prihlásení
aj resete hesla) – neprezradí, kto má účet. Gem `phonelib` (Google libphonenumber) by vedel overiť
reálne čísla, ale pre ~20 ľudí stačí formát; `0901…` neprevádzame na `+421`, lebo časť rodiny môže
mať české číslo.

**Kedy prehodnotiť:** ak SMS (Twilio) začnú padať na neplatných číslach → `phonelib`.

## 2026-10-31 — Pridané `rails-i18n` a `letter_opener_web`
**Typ:** Pridané · **PR:** #110

**Kontext:** UI je po slovensky (`default_locale = :sk`), Devise posiela e-maily (reset hesla,
neskôr pozvánky #74).

**Rozhodnutie:** `rails-i18n` (slovenské hlášky validácií, názvy mesiacov a dní) a v development
`letter_opener_web` – odoslané e-maily sa neposielajú, ale zobrazia na `/letter_opener`.

**Dôvod:** Preklady validácií a dátumov ručne písať nechceme (kalendár ich bude potrebovať).
Bez `letter_opener_web` by sa odkaz na reset hesla dal nájsť iba v logu kontajnera.

**Kedy prehodnotiť:** —

## 2026-10-31 — Dependabot version updates vypnuté do dokončenia aplikácie
**Typ:** Odstránené · **PR:** #108

**Kontext:** Dependabot bežal denne pre bundler aj GitHub Actions (limit 10 PR každý) – naraz viselo
9 PR, väčšinou patch bumpy. Dependabot alerts a security updates boli v repe vypnuté.

**Rozhodnutie:** Zmazaný `.github/dependabot.yml` (žiadne bežné bumpy). Zapnuté Dependabot alerts
+ security updates – PR prídu len pri známej zraniteľnosti (CVE).

**Dôvod:** Kým aplikácia nie je hotová a nebeží verejne, bežné bumpy sú len šum a riziko (pozri #96).
Bezpečnostné záplaty sú zriedkavé a lacné, preto ostávajú. Mení to záznam „Ponechaný
`--ensure-latest`“: nový Brakeman už nepríde automaticky → pri páde CI ručne
`bundle update brakeman --conservative`.

**Kedy prehodnotiť:** po dokončení aplikácie, najneskôr pred prvým deployom (M3) – vrátiť
`dependabot.yml` s mesačným rozvrhom a zoskupenými bumpmi (`groups`).

## 2026-10-25 — Upgrade Rails 8.1.3 → 8.1.4 (oprava kompatibility s `json` 3)
**Typ:** Rozhodnuté · **PR:** _doplniť_ (issue #96)

**Kontext:** Dependabot PR #60 (rubocop-rails) pri rebase potichu povýšil nepriamu závislosť `json`
2.19.9 → 3.1.0. ActiveSupport 8.1.3 volá `JSON.parse` s pozičným hashom, `json` 3 prijíma iba
keyword arguments → čítanie session cookie padalo na `ArgumentError` (druhá návšteva stránky = 500).
CI to nezachytilo: testy nečítali session a v teste je CSRF ochrana vypnutá.

**Rozhodnutie:** Upgrade na Rails 8.1.4 (obsahuje opravu aj bezpečnostné záplaty z 8.1.3.1),
`bundle update rails --conservative` (menia sa iba Rails gemy), v `Gemfile` `~> 8.1.4`.
Regresný test šifruje a číta správu s metadátami rovnako ako session cookie.

**Dôvod:** Oprava v zdroji je lepšia než zamknúť `json < 3` – to by problém len odložilo.

**Kedy prehodnotiť:** — Poučenie: pri Dependabot PR čítať aj **diff `Gemfile.lock`**, nielen
povýšený gem – tranzitívne major verzie sú najväčšie riziko (zapísané v CLAUDE.md).

## 2026-10-24 — Farby cez `light-dark()`, vlastné hostovanie písma, Tailwind watcher ako služba
**Typ:** Rozhodnuté · **PR:** #95 (issue #88)

**Kontext:** Prenos schváleného dizajnu do kódu. Tailwind, Turbo ani Stimulus neboli nainštalované.

**Rozhodnutie:**
- Farby sú Tailwind `@theme` tokeny s hodnotou `light-dark(svetlá, tmavá)`. Režim určuje
  `color-scheme` – podľa systému, prepísateľný cez `data-theme` na `<html>`. Jedna trieda (`bg-surface`)
  funguje v oboch režimoch, bez `dark:` variantov.
- Písmo Plus Jakarta Sans je **hostované v aplikácii** (`app/assets/fonts`), nie z Google Fonts.
- Tailwind sa v dev kompiluje v samostatnej compose službe `css` (`tailwindcss:watch[always]`);
  `bin/dev` + foreman z inštalátora sme nepoužili. CI kompiluje Tailwind pred testami.
- UI stavebné bloky ako helpery a partials (bez ViewComponent, bez Flowbite) + stránka `/styleguide`.

**Dôvod:** `light-dark()` odstraňuje duplicitu svetlých/tmavých tried. Google Fonts posiela IP
návštevníkov Googlu (v EÚ posudzované ako problém GDPR) a vlastné hostovanie je rýchlejšie.
Všetko ostatné beží v Dockeri, tak aj Tailwind watcher. ViewComponent by bol pri pár komponentoch YAGNI.

**Kedy prehodnotiť:** `light-dark()` vyžaduje Safari 17.5+ / Chrome 123+ / Firefox 120+;
`allow_browser :modern` púšťa aj Safari 17.2–17.4, kde by tokeny nefungovali. Ak by sa ozval niekto
so starším iPhonom, zvýšiť požiadavku v `allow_browser` alebo pridať záložné farby.

## 2026-10-24 — Schválený dizajn: mobile-first, pastelové farby, svetlý aj tmavý režim
**Typ:** Rozhodnuté · **PR:** #95 (issue #88)

**Kontext:** Pred prvou obrazovkou (#72) sme chceli jednotný vzhľad. Väčšina používateľov bude na mobile.

**Rozhodnutie:** Návrh na plátne „ChataHub UI“: písmo Plus Jakarta Sans, šalviovo zelená (primárna),
levanduľová (obsadené), broskyňová (upozornenia), chladné neutrálne pozadie; každá obrazovka na mobile
aj desktope, svetlý aj tmavý režim. Navigácia dole (mobil) / hore (desktop). Farby sa prenesú do
Tailwind 4 `@theme` tokenov. Čistý Tailwind + vlastné partials, bez TailwindUI (platený) a zatiaľ bez Flowbite.

**Dôvod:** Jednotný vzhľad od začiatku je lacnejší než prerábanie. Pastelové farby s tmavým textom
spĺňajú kontrast WCAG AA (≥ 4.5:1).

**Kedy prehodnotiť:** po prvom použití rodinou na mobile.

## 2026-10-24 — Cena 2,50 € za osobu a noc, deti zadarmo
**Typ:** Rozhodnuté · **PR:** #95 (issue #91)

**Kontext:** Pôvodne 5 € za noc za celú rezerváciu. Na chatu však často ide viac ľudí.

**Rozhodnutie:** Cena = **2,50 €** × noci × osoby (`price_per_night_cents` = 250). Osoby = rezervujúci + vybraní členovia rodiny + počet
ďalších dospelých hostí bez účtu. **Deti sa neplatia** – uvedú sa v poznámke, samostatné počítadlo nie je.

**Dôvod:** Férovejšie rozdelenie nákladov. Počítadlo hostí je nutné, inak by sa ľudia bez účtu
do ceny nezapočítali. Samostatná evidencia detí by bola YAGNI.

**Kedy prehodnotiť:** ak by sa mali deti platiť (napr. znížená cena) alebo by sa cena menila podľa sezóny.

## 2026-10-24 — Spolucestujúci a poznámka pri rezervácii, mená viditeľné všetkým
**Typ:** Rozhodnuté · **PR:** #95 (issue #91)

**Kontext:** V kalendári bolo vidno iba „Obsadené“. Rodina chce vedieť, kto je na chate a s kým.

**Rozhodnutie:** V kalendári je meno rezervujúceho; po kliknutí detail so spolucestujúcimi
(členovia + „+ N hostia“) a voliteľnou poznámkou. Viditeľné pre všetkých členov.

**Dôvod:** Uzavretá rodinná skupina (~20 ľudí) – súkromie medzi členmi nie je problém, prehľad je užitočný.

**Kedy prehodnotiť:** ak by sa skupina rozšírila mimo užšej rodiny.

## 2026-10-24 — Pridaná Nástenka: poznámky a zásoby
**Typ:** Pridané · **PR:** #95 (issue #92)

**Kontext:** Plán mal „Food board“ (zoznam potravín). Pribudol nápad na poznámky s menom autora.

**Rozhodnutie:** Nástenka s dvoma časťami: **Poznámky** (autor, dátum, majitelia môžu pripnúť) a
**Zásoby** (zaškrtávací zoznam s menom, kto pridal). Najnovšie poznámky aj nad kalendárom (desktop).
Bez komentárov a reakcií. Milestone M6.

**Dôvod:** Nahrádza odkazy v rodinnom chate, ktoré sa strácajú; zásoby pokrývajú pôvodný Food board.

**Kedy prehodnotiť:** ak by ľudia chceli na poznámky reagovať.

## 2026-10-24 — Upgrade Ruby 3.4.4 → 4.0.9
**Typ:** Rozhodnuté · **PR:** #90

**Kontext:** Projekt začínal na Ruby 3.4.4 s poznámkou „Ruby 4.0 zatiaľ nie, ekosystém nie je
pripravený“ (krátko po vydaní 4.0 v 12/2025). Medzitým vyšlo 9 opravných verzií 4.0.x.

**Rozhodnutie:** Prechod na **Ruby 4.0.9** (`.ruby-version`, Dockerfile). Alternatíva bola 3.4.9
(len opravy, podpora približne do jari 2028).

**Dôvod:** Skúšobný beh na 4.0.9 prešiel (bundle install, testy, boot Rails). Upgrade je najlacnejší
teraz, keď má aplikácia jeden model; neskôr by sa preverovalo oveľa viac. Pre nový portfóliový
projekt je aktuálna stabilná verzia lepší signál.

**Kedy prehodnotiť:** ak by niektorý gem zapájaný v M1/M4 (Devise, Sidekiq joby, Stripe) na 4.0
nefungoval – CI to ukáže pri danom issue; návrat = zmena `.ruby-version` a Dockerfile.

## 2026-10-24 — Platobná brána: teraz Stripe (test mód), neskôr prevod + Fio API
**Typ:** Rozhodnuté · **PR:** #67

**Kontext:** Hľadali sme bránu bez poplatkov s automatickým potvrdením platby. Prieskum: Stripe
1,5 % + 0,25 € (pri 5 € ≈ 6,5 %), Revolut Merchant (len Revolut Business), SK brány (spravidla pre
podnikateľov), open-banking „pay by bank“ (pre firmy), BTCPay (iba bitcoin). Nulové poplatky
s automatickým potvrdením ponúka len **prevod na účet v banke s bezplatným API (Fio)**.

**Rozhodnutie:** Strategy pattern `Payments::*Strategy`. Teraz `StripeStrategy` v **test móde**
(zadarmo, na naučenie webhookov, podpisov a idempotencie). Neskôr `BankTransferStrategy` – prevod na
účet chaty vo Fio banke, párovanie cez variabilný symbol z Fio API v Sidekiq jobe.

**Dôvod:** Stripe má najlepšiu dokumentáciu a test mód bez nákladov; Fio dáva 0 € poplatky bez
ručného označovania. Strategy pattern tu má reálny dôvod – vymeniteľný poskytovateľ.

**Kedy prehodnotiť:** keď sa owneri dohodnú na účte – ak nebude vo Fio, ostáva Stripe live (alebo
Revolut Merchant pri Revolut Business účte). Treba overiť dostupnosť Stripe pre súkromnú osobu v SR.

## 2026-10-24 — Platba: zaplatiť hneď alebo do 7 dní po pobyte, „zaplatené“ označuje iba systém
**Typ:** Rozhodnuté · **PR:** #67

**Kontext:** Pôvodný plán mal Stripe, „nezaplatená blokuje ďalšie“ a nebolo jasné, kedy sa platí.
Zvažované: (a) platba hneď s dočasným držaním termínu, (b) do termínu pred príchodom, (c) po pobyte,
(d) periodické vyúčtovanie, (e) predplatený kredit.

**Rozhodnutie:** Rezervácia je potvrdená hneď. Zaplatiť sa dá hneď, ale nemusí; splatnosť je
**7 dní po `check_out`**. Po splatnosti nezaplatená rezervácia blokuje nové. Platbu ako zaplatenú
označuje **výhradne systém** (webhook / bankové API) – žiadna rola na to nemá oprávnenie.
**Zrušená rezervácia a no-show sa neplatia**; vopred zaplatená suma sa však nevracia (no refunds).
No-show si označuje **hosť sám** (stav `no_show`, po `check_in` až do splatnosti) – systém inak
nevie rozlíšiť uskutočnený pobyt od neuskutočneného. Prípadná strata pri zrušení vopred zaplatenej
rezervácie je akceptovaná (peniaze ostávajú na účte rodiny, stáva sa zriedka).

**Dôvod:** Rodinné prostredie – platí sa za skutočne využitý pobyt, nikto nie je tlačený platiť
vopred. Automatické potvrdenie odstraňuje ručnú evidenciu a spory „zaplatil/nezaplatil“.

**Kedy prehodnotiť:** ak by sa hromadili nezaplatené pobyty, alebo ak zvolená brána neumožní
automatické potvrdenie, alebo ak by sa no-show zneužíval.

## 2026-10-24 — Zamietnutý PAY by square s ručným označovaním platieb
**Typ:** Zamietnuté · **PR:** #67

**Kontext:** Ako bezpoplatková alternatíva k Stripe bol navrhnutý QR prevod (PAY by square) s tým,
že owner platbu ručne označí ako zaplatenú.

**Rozhodnutie:** Nepoužijeme.

**Dôvod:** Ručné odškrtávanie platieb nechceme – zaplatenie má potvrdiť systém.

**Kedy prehodnotiť:** ak by cieľový účet bol v banke s bezplatným API na výpisy (napr. Fio) –
vtedy by išlo o prevod s **automatickým** párovaním cez variabilný symbol, bez ručného označovania.

## 2026-10-24 — Roly `member` / `owner` / `admin`
**Typ:** Rozhodnuté · **PR:** #67

**Kontext:** Chatu vlastnia 3 súrodenci, aplikáciu spravuje admin, ostatní sú pozvaní členovia rodiny.

**Rozhodnutie:** `enum :role, { member: 0, owner: 1, admin: 2 }` na `User` + Pundit. Owner smie
pozývať, rušiť cudzie rezervácie a blokovať termíny; admin navyše mení roly. Rola sa nevolá `user`
(kolízia s modelom `User` – `user.user?`).

**Dôvod:** Jedna chata → globálna rola stačí; tabuľka `cabin_memberships` (rola per chata) by bola YAGNI.

**Kedy prehodnotiť:** ak by aplikácia mala spravovať viac chát.

## 2026-10-24 — Odstránený Google login a Google Calendar API, calendar sync cez iCal feed
**Typ:** Odstránené · **PR:** #66

**Kontext:** V `Gemfile` boli `omniauth`, `omniauth-google-oauth2`, `omniauth-rails_csrf_protection`
a `google-apis-calendar_v3` – na Google login a synchronizáciu s Google kalendárom.

**Rozhodnutie:** Gemy odstránené. Registrácia iba cez pozvánky, prihlásenie e-mail + heslo.
Calendar sync = tajná per-user URL s **iCal feedom** (`icalendar` gem), ktorú si používateľ pridá
ako odber do Apple aj Google kalendára.

**Dôvod:** Pri pozvánkach OAuth komplikuje kontrolu, kto sa smie prihlásiť. iCal feed funguje na
iOS aj Androide bez OAuth a API kľúčov – je to jeden endpoint.

**Kedy prehodnotiť:** ak by bola potrebná obojsmerná synchronizácia alebo okamžité zobrazenie
v Google kalendári (odbery sa obnovujú raz za pár hodín).

## 2026-10-24 — Prekrývanie rezervácií cez DB exclusion constraint, minimum 1 noc
**Typ:** Rozhodnuté · **PR:** #67

**Kontext:** „First come, first served“ – dvaja ľudia môžu rezervovať ten istý termín naraz.

**Rozhodnutie:** Polootvorený interval `[check_in, check_out)`, `EXCLUDE USING gist` constraint
(`btree_gist`) ignorujúci zrušené rezervácie; validácia v modeli len kvôli hláške. Minimálna dĺžka
pobytu znížená z 2 na **1 noc**.

**Dôvod:** Validácia v modeli race condition nezachytí – iba databáza vie garantovať, že prejde
jedna z dvoch súbežných rezervácií.

**Kedy prehodnotiť:** —

## 2026-10-24 — Automatické mazanie vetiev po merge
**Typ:** Pridané · **PR:** —

**Kontext:** Na GitHube aj lokálne sa hromadili vetvy zmergovaných PR.

**Rozhodnutie:** V repozitári zapnuté „Automatically delete head branches“, lokálne
`git config --global fetch.prune true`.

**Dôvod:** Zmaže sa iba názov vetvy – commity ostávajú v histórii `master` (merge commity) a celý
diff ostáva v PR; vetva sa dá obnoviť tlačidlom „Restore branch“.

**Kedy prehodnotiť:** —

## 2026-10-24 — Ponechaný `image_processing` (bump na 2.2) + explicitný `ruby-vips`
**Typ:** Ponechané · **PR:** #65

**Kontext:** Dependabot #51 navrhol `image_processing` 1.14 → 2.0. Verzia 2.0 už neťahá backendy
(`ruby-vips`, `mini_magick`) ako závislosti — po merge by z `Gemfile.lock` zmizli a prvé vytvorenie
variantu fotky by spadlo na `LoadError` (CI ani testy by to nezachytili).

**Rozhodnutie:** Ponechať gem (photo management je v pláne), bump na 2.2 a do `Gemfile` explicitne
pridať `ruby-vips` (Rails default `variant_processor = :vips`; systémový `vips` je už v Dockerfile).
`mini_magick` sa nepoužíva, odpadol. #51 zatvorený.

**Dôvod:** Fotky z mobilov majú 4–12 MB — bez zmenšených variantov je galéria nepoužiteľná. 2.0.x
opravuje viaceré RCE zraniteľnosti. Nepribúda žiadna služba (Active Storage je súčasť Rails).

**Kedy prehodnotiť:** ak by sa photo management z plánu vypustil. Pozor: od 2.0 vips blokuje
„unfuzzed“ loadery — pri HEIC fotkách z iPhonu to bude treba riešiť.

## 2026-10-24 — Odstránený Elasticsearch + Searchkick
**Typ:** Odstránené · **PR:** #64

**Kontext:** Elasticsearch bol v pláne na full-text, faceted search, autocomplete a search analytics.
Hlavný dôvod bol portfóliový („skúsenosť s search enginom“), nie potreba domény. ChataHub je
**jedna chata a ~20 pozvaných používateľov** — dát budú rádovo stovky záznamov.

**Rozhodnutie:** Odstránená služba `elasticsearch` z `compose.yml` (vrátane volume), gemy `searchkick`
a `elasticsearch` a s nimi aj na ES postavené návrhové vzory `SearchBuilders` (Builder) a `Searchable`
concern (metaprogramovanie) z dokumentácie. Zatvorený Dependabot PR #57 (elasticsearch gem 8 → 9).

**Dôvod:**
- Vyhľadávanie nemá reálny use case — rezervácie sa zobrazujú v kalendári a filtrujú bežným `where`,
  20 používateľov sa zmestí na jednu obrazovku.
- ES stál ~1 GB RAM (viac ako celá Rails appka), pridával synchronizáciu indexu s DB, ďalšiu službu
  v compose a pri deployi by vyžadoval drahší server.
- Verzie klienta (gem) a servera sa musia držať zosúladené — klient 9 so serverom 8 nefunguje (#57).
- Metaprogramovanie ostáva v pláne cez dynamické notification handlery, Builder sa doplní, keď
  vznikne reálna potreba.

**Kedy prehodnotiť:** keď vznikne konkrétna potreba vyhľadávať v dátach, ktorých je toľko, že sa
nedajú rozumne prezrieť/filtrovať. Prvá voľba je potom PostgreSQL full-text (`pg_search`), nie
samostatný search engine.

## 2026-10-24 — Nepridávame ani `pg_search`
**Typ:** Zamietnuté · **PR:** #64

**Kontext:** Ako náhrada za Elasticsearch sa zvažoval `pg_search` (full-text, prefix/autocomplete,
trigram na preklepy, `unaccent` na diakritiku — všetko priamo v PostgreSQL, bez ďalšej služby).

**Rozhodnutie:** Zatiaľ nepridávame žiadne full-text vyhľadávanie.

**Dôvod:** YAGNI — pri 1 chate a ~20 ľuďoch neexistuje funkcia, ktorá by vyhľadávanie potrebovala.
Doplnenie neskôr je lacné (jedna migrácia na extensions + jeden `pg_search_scope`).

**Kedy prehodnotiť:** napr. pri väčšom množstve fotiek s popismi alebo poznámok, v ktorých by sa
reálne hľadalo.

## 2026-10-24 — Odstránený `logstash-event`
**Typ:** Odstránené · **PR:** #64

**Kontext:** Gem bol v `Gemfile` s komentárom „Logging with Logstash to Elasticsearch“, ale nikde
v konfigurácii sa nepoužíval.

**Rozhodnutie:** Odstránený spolu s Elasticsearchom.

**Dôvod:** Nepoužitá závislosť; bez ES (a Logstashu) nemá zmysel.

**Kedy prehodnotiť:** ak bude v produkcii potrebné centralizované/štruktúrované logovanie — vtedy
skôr `lograge` + JSON logy do služby, ktorú bude hosting ponúkať.

## 2026-10-24 — Ponechaný `--ensure-latest` v `bin/brakeman`
**Typ:** Ponechané · **PR:** #63

**Kontext:** CI job `scan_ruby` začal padať na `master` (exit code 5), lebo vyšiel Brakeman 8.1.0
a `bin/brakeman` beží s `--ensure-latest` (Rails default). Opravené bumpom na 8.1.0 v #63.

**Rozhodnutie:** Flag ponechávame.

**Dôvod:** CI tak vždy skenuje najnovšími bezpečnostnými pravidlami. Cena je, že CI občas spadne pri
novom vydaní Brakemanu — Dependabot (daily) však zvyčajne do dňa otvorí PR s novou verziou, stačí ho
mergnúť.

**Kedy prehodnotiť:** ak by nečakané pády CI kvôli novým verziám začali brzdiť prácu.
