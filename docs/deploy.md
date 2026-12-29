# 🚀 **ChataHub - Spustenie na serveri**

Návod na prvé spustenie (#126) a na bežnú prevádzku. Príkazy sa púšťajú v priečinku projektu na tvojom počítači,
server si nastaví Kamal sám cez SSH.

**Ako to do seba zapadá:** na jednom serveri beží appka, Sidekiq (e-maily, počasie, pripomienky), databáza a Redis. Pred nimi
je kamal-proxy, ktorá vybaví HTTPS. Von je otvorená iba ona, databáza a Redis sú dostupné len appke.

---

## 1. Účty a nákupy

- [ ] **Doména** na WebSupporte.
- [ ] **Hetzner Cloud**: účet a projekt.
- [ ] **Resend**: účet na odosielanie e-mailov.

## 2. Kľúč na prihlásenie k serveru

```bash
ssh-keygen -t ed25519        # Enter, ponúkané miesto nechaj
cat ~/.ssh/id_ed25519.pub    # toto vlož do Hetznera
```

Súbor **bez** `.pub` je tajný, nikam ho nevkladaj. Ak si kľúču dáš heslo, pred deployom spusti `ssh-add`.

## 3. Server na Hetzneri

1. Vytvor server **CX23** (prípadne CX33), Nemecko alebo Fínsko, systém najnovšie **Ubuntu LTS**.
2. SSH kľúč: vlož verejný kľúč z kroku 2.
3. **Backups**: zapni.
4. **Cloud config**: vlož obsah [`config/server-init.yml`](../config/server-init.yml). Vypne prihlasovanie heslom a zapne
   automatické bezpečnostné aktualizácie (reštart o 4:00, ak ho treba).
5. **Firewall** v Hetzneri (nie `ufw`, ten Docker obchádza): dnu pusti iba TCP **22, 80, 443** a priraď ho serveru.
6. Poznač si IPv4 adresu.

## 4. Doména

Vo WebSupporte pridaj **A záznam** domény na IPv4 adresu servera.
**AAAA záznam (IPv6) nepridávaj**, prípadný existujúci zmaž: všetci návštevníci cez IPv6 by mali pre appku jednu spoločnú adresu
a limit prihlásení by platil pre všetkých naraz.

Pokračuj, až keď `dig +short tvoja-domena.sk` vypíše adresu servera, inak sa nevystaví HTTPS certifikát.

## 5. E-maily

V Resende pridaj subdoménu (napr. `mail.tvoja-domena.sk`, región Írsko) a jeho záznamy **SPF, DKIM a DMARC** vlož do DNS
na WebSupporte. Keď je doména overená, vytvor API kľúč.

## 6. Nastavenia

```bash
cp .env.production.example .env.production
openssl rand -hex 64         # spusti dvakrát: SECRET_KEY_BASE a POSTGRES_PASSWORD
```

Doplň zvyšok súboru, Stripe nechaj prázdny (platby budú vypnuté). Kópiu si odlož do správcu hesiel. **Nikdy ho neposielaj ani necommituj.**

## 7. Spustenie

Nasadí sa posledný **commit**, neuložené zmeny nie. Docker musí bežať.

```bash
bundle install
ssh root@IP_SERVERA          # over prihlásenie, napíš yes, potom exit
just kamal setup
```

Prvé spustenie nainštaluje na server Docker, databázu, Redis aj appku. Potom otvor `https://tvoja-domena.sk/up`, má byť zelená.

## 8. Prvé údaje

`just kamal console` otvorí konzolu na serveri:

```ruby
User.invite!(email: "...", name: "...", role: :admin)   # príde pozvánka, heslo si nastavíš cez ňu
CallContact.create!(cabin: Cabin.first, name: "...", phone: "+421...")   # komu volať pred rezerváciou
```

Chata sa vytvorí sama.

## 9. Kontrola

- [ ] pozvánka prišla do schránky, nie do spamu, a odkaz funguje
- [ ] prihlásenie, rezervácia, nahratie fotky (aj z iPhonu)
- [ ] inštalácia na plochu a čítanie v režime lietadlo (iPhone aj Android)
- [ ] odber kalendára v Apple a Google kalendári
- [ ] reštart servera v Hetzneri: appka nabehne sama
- [ ] skúšobná obnova zálohy na nový server, potom ho zmaž
- [ ] externá kontrola adresy `/up`, ktorá pri výpadku pošle e-mail

## 10. Platby (neskôr)

Až po odpovedi daňového poradcu: v Stripe doplň IBAN a vytvor webhook na `https://tvoja-domena.sk/webhooks/stripe` s udalosťami
`checkout.session.completed` a `checkout.session.expired`. Do `.env.production` daj ostrý kľúč, kľúč webhooku a deň `PAYMENTS_SINCE`,
potom `just kamal deploy`.

---

## Bežná prevádzka

| Čo | Príkaz |
| --- | --- |
| nová verzia | `just kamal deploy` |
| návrat k predošlej | `just kamal app versions`, potom `just kamal rollback VERZIA` |
| čo appka práve píše | `just kamal logs` |
| stav všetkého | `just kamal details` |
| konzola | `just kamal console` |

- Pred väčšou zmenou sprav v Hetzneri **snapshot**. Návrat k predošlej verzii nevráti zmeny v databáze.
- Zmena v `.env.production` platí až po ďalšom `just kamal deploy`.
- Keď nová verzia nenabehne, ostane bežať stará.
