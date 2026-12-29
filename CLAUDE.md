# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

ChataHub is a Rails 8 family cabin reservation system ("first come, first served" booking with Stripe
payments, email notifications, weather and calendar integration, and photo management). Users
(M1), reservations (M2), payments (M4), notifications (M5) and extras (M6: photos, board, weather, offline) are done; the deploy comes last (M7).

See `docs/chatahub_project_plan.md` (feature/roadmap) and `docs/project_structure_patterns.md` (intended
architecture/design patterns) for the full target design before adding new domains.

`docs/decision_log.md` is a dated log of what was added or removed from the project and why. Check it
before re-introducing something that was dropped (e.g. Elasticsearch), and add an entry for every
notable stack/architecture decision.

## Domain Rules

Invariants every feature must respect (details and open questions in the project plan):

- **One cabin**, a closed family group of **~20 invited users**. Size solutions to that — no
  multi-tenant, search engine or scale-out machinery.
- **Invite-only**: no public sign-up and no OAuth/social login; accounts are created from invitations
  (`devise_invitable`) sent by an owner or admin.
- **Roles** (`enum :role` on `User`, enforced by Pundit): `member`, `owner` (the cabin's co-owners —
  invite people, cancel others' reservations, block dates), `admin` (also manages roles). Never name
  a role `user`.
- **Access** is taken away and given back only by an admin (`/accounts`, `User#revoke_access!`), never by deleting the user. Without access:
  no sign-in, no emails, no calendar feed, not a companion; stays and debts remain. List people with `User.with_access`.
- Reservations are **auto-confirmed** (first come, first served), **1 to 30 nights**, at most
  2 years ahead (blocks have no night limit).
- A stay needs a **phone agreement** first: the booker ticks `agreed` after calling one of the `CallContact`s (`agreed_at`). Not
  for blocks, nor for the contacts themselves, nor while the list is empty. Owners and admins see it at `/call_contacts`, it changes only in the console; never put the numbers into the repo.
- **Contacts** (`/contacts`): every signed-in user sees names and phones of people with access, never emails. Admins and pending invitations are left out.
- Users edit only their own **name, phone and password** (`User#change_password`, needs the current one);
  never their email or role. A new password signs out the other devices, sends an email, has 10+ characters and is not a common one.
- **Cancelling** is allowed until the **check-in day inclusive** — by the booker, or by an owner/admin for
  anyone's reservation (same window). Cancelling frees the dates; cancelling twice is a no-op.
  Go through `Reservations::CancelService`, it emails the others.
- **Blocks** (`kind: block`): only owners/admins create and cancel them (any of them, until the block
  ends). Free, no people, never a no-show; the note is the reason, visible to all.
- Stay dates are a **half-open range `[check_in, check_out)`** — check-out day may be the next stay's
  check-in day. Overlaps are prevented by a **DB exclusion constraint**, not only a model validation.
- Price is **€2.50 per person per night** — persons = the booker + companions + guests (adults
  without an account); **children are free** (mentioned in the note). Computed
  server-side; store money as **integer cents**, never floats.
- A reservation records **who is going** (companions + guest count) and an optional
  **note**. Names, companions and notes are **visible to all users** (closed family group).
- **Nástenka** (board) = notes with author (owners can pin) + a supplies checklist. No comments or
  reactions.
- **No refunds**: the booker may cancel, but a payment is never returned.
- **Payment timing:** the booker may pay at booking but doesn't have to; payment is due **7 days after
  `check_out`**. An overdue unpaid reservation blocks creating new ones.
- **Payments can be off** (`Payments.enabled?`): then nobody owes anything, no due dates, reminders or blocking. Production
  needs a live key **and** `PAYMENTS_SINCE`; stays that ended before that day are never owed.
- **Only the system marks a payment as paid** (provider webhook / bank API, verified + idempotent) —
  no role, not even admin, has a "mark as paid" action.
- **Cancelled reservations and no-shows are not charged**; a payment already made is never refunded.
  The booker marks their own reservation `no_show` (after check-in, until the payment due date).
- **Payment providers** sit behind a strategy interface (`Payments::*Strategy`): **Stripe in test
  mode** now; later a **bank transfer to a Fio banka account**, auto-matched by variable symbol
  (= reservation ID) from the free Fio API in a Sidekiq job. Never use Stripe live keys in dev/test.
- Calendar sync is a per-user secret **iCal (.ics) feed** (`CalendarFeed`, `icalendar` gem), not a calendar API.
  Its token stays in the query string (paths are logged unfiltered); notes are left out of the feed.

See the "Technické rozhodnutia" section of `docs/chatahub_project_plan.md` for the how.

## Glossary

One meaning per term. Code uses the English term, UI and Slovak docs the Slovak one.

| Code | SK (UI, docs) | Meaning |
| --- | --- | --- |
| `User`, user | používateľ | Any invited account. Not "member". |
| access (`access_revoked_at`) | prístup | Whether a user may sign in. Not "blocked", a block is closed dates. |
| `member` / `owner` / `admin` | člen / majiteľ / admin | Values of `User#role` only. |
| booker (`reservation.user`) | rezervujúci | Who made the reservation: pays, cancels, marks `no_show`. |
| companion (`ReservationCompanion`) | spolucestujúci | Another `User` going on the stay (#91). |
| guest (`extra_guests_count`) | hosť | Adult without an account, only counted. Never a `User`. |
| child | dieťa | Free, only in the note, never counted. |
| persons | osoby | booker + companions + guests; the price basis. |
| `Reservation` | rezervácia | A `stay` or a `block` (`kind`, #122). |
| stay / block | pobyt / blokovanie | Booking by a user / dates closed by an owner. |
| `CallContact` | komu volať | Person to call before booking. Not a `User`. |
| `check_in` / `check_out` | príchod / odchod | Dates of the half-open range `[check_in, check_out)`. |
| nights | noci | `check_out - check_in`. |
| `confirmed` / `cancelled` / `no_show` | potvrdená / zrušená / neprišiel | `Reservation#status`. |
| `Payment` | platba | One payment attempt: `pending` / `verifying` / `paid` / `failed`. |
| `payment_state` | stav platby | `unpaid` / `verifying` / `paid` / `overdue`, `nil` when nothing is owed. Computed, never stored. |
| `*_cents` | — | Money in integer cents (`price_per_person_night_cents`, `total_cents`). |
| due date | splatnosť | `check_out` + 7 days. |
| `Cabin`, `current_cabin` | chata | The cabin; code reaches it via `current_cabin` (#77). |
| `Photo` | fotka | In the gallery at `/photos`. |
| `Season` | album | Photos of one season, computed from `taken_on`, never stored. |
| `GuideSection` | časť (O chate) | One topic about the cabin at `/guide`, written by owners. No passwords, it is saved offline. |
| board | nástenka | Notes + supplies checklist, at `/board`. |
| `Note` / `SupplyItem` | poznámka / položka (zásoby) | On the board. Not `Reservation#note`. |

## Tech Stack

- Ruby 4.0.10 (`.ruby-version`, Dockerfile), Rails 8.1.x
- PostgreSQL (primary DB), Redis (Sidekiq broker + cache)
- Hotwire (Turbo + Stimulus) + Tailwind CSS 4.x
- Propshaft asset pipeline — **no Sprockets** (sprockets-rails + Propshaft together break boot
  with a `Propshaft::Assembly` TypeError — never re-add sprockets-rails)
- Devise + Pundit for auth/authorization (invite-only; the `omniauth*` gems are not used for login).
  `devise_invitable` is pinned to **2.0** — 3.0.2 breaks every invite (see decision log)
- **CSP** (`content_security_policy.rb`): no inline `style=` / `onclick`, inline scripts need the nonce, new outside hosts must be allowed there
- `rails-i18n` (UI is Slovak, `default_locale = :sk`); dev emails land in Mailpit at
  `http://localhost:8025`
- Active Storage + `image_processing` 2.x for photo variants — **`ruby-vips` must stay
  `require: false`**: autoloading it at boot loads libvips via FFI and crashes environments without
  it. Active Storage requires it lazily; CI installs `libvips` for the photo specs.
  Its routes are off (they work without signing in): serve files only through `PhotosController#image`
- Sidekiq + sidekiq-cron for background jobs (Active Job adapter is `:sidekiq`, `:test` in specs).
  Emails always go out with `deliver_later` (`MailDeliveryJob`); their arguments hold tokens, never log them
  Production sends over SMTP from `SMTP_*`, `MAILER_SENDER` and `APP_HOST`; without them it does not boot
- Recurring jobs live in `config/schedule.yml` (sidekiq-cron), always with the `Europe/Bratislava` zone
- `solid_errors` stores exceptions in the primary DB; admins see them at `/errors` (our own UI, the engine is not mounted) and get an email for
  each new one. `ErrorLabel` gives them a Slovak title and advice: add new error classes there. Report handled errors with `Rails.error.report`; never turn on `record_params` /
  `record_arguments` (tokens, personal data)
- Redis is the cache and the cable in production too: no Solid Cache, Cable or Queue, one production database. No Action Text or Mailbox
- Weather comes from Open-Meteo (`Weather::FetchService`, no key; the link to them is a licence condition)
- Stripe (payments). **No SMS**: notifications are emails (see decision log)
- RSpec + FactoryBot + Shoulda Matchers, Bullet (N+1 detection, enabled in dev **and** test)

## Commands

- **Task runner:** a `justfile` wraps the common commands (`just` lists them). Prefer it for dev work:
  `just up`, `just db-setup`, `just test [path]`, `just lint`, `just ci`, `just sh`, `just console`.
  DB-touching recipes run **inside the `app` container** (host `db` only resolves on the Docker
  network — running `bin/rails`/`rspec`/`bin/ci` on the host fails name resolution). Needs `just`
  (`sudo apt install just`). Raw equivalents below:
- Run app (Docker): `docker compose up --build`, then `docker compose exec app bin/rails db:create db:migrate`
- Run all tests: `bundle exec rspec`
- Run a single test file: `bundle exec rspec spec/models/cabin_spec.rb`
- Run a single example: `bundle exec rspec spec/models/cabin_spec.rb:14`
- Lint: `bundle exec rubocop` (Omakase style via `rubocop-rails-omakase`)
- Security scan: `bundle exec brakeman`
- Annotate model schema comments: `bin/rails annotate_models` (via the `annot8` gem) — also runs
  automatically after `db:migrate` in development

## Workflow

- Default branch is **`master`** (not `main`). Follow **GitHub Flow** — no `develop` or deploy
  branch; releases are tags (`v0.x.0` per milestone). See `CONTRIBUTING.md`.
- **Always** follow the formats in `CONTRIBUTING.md` and the `.github/` templates:
  - **Issue** (one per branch/PR, in a milestone): title `TYPE(scope): …` in English (TYPE uppercase) + matching
    label; body in Slovak with *Čo a prečo*, *Úlohy*, *Technológie* (new tech: what it is → how it's
    used here), *Edge cases* (bullets), *Hotovo, keď*.
  - **Branch:** `<type>/<issue-number>-<short-kebab-description>`, e.g. `feat/12-devise-auth`.
  - **PR:** same title as the issue, body in **Slovak** mirroring the issue sections plus
    *Ako otestovať lokálne*, `Closes #<issue>`, no "Generated with Claude Code"/attribution line.
    Merge only after the user tested it locally and approved.
  - **Commits:** Conventional Commits, no `Co-Authored-By: Claude …` trailer.
- CI (`.github/workflows/ci.yml`) runs four jobs on PRs and pushes to `master`:
  `scan_ruby` (Brakeman), `scan_js` (`bin/importmap audit`), `lint` (RuboCop) and `test` (Tailwind
  build + RSpec against a Postgres service container on `localhost`). CI never boots the app server.
- JS is wired via **importmap-rails** (`config/importmap.rb`, `app/javascript/application.js`,
  `bin/importmap`); the layout loads it with `javascript_importmap_tags`. Add packages with
  `bin/importmap pin <pkg>`, not npm/yarn.
- **Dependency updates:** green CI ≠ working app (CI runs specs but never boots the app). For
  major-version bumps read the changelog and verify in the container (`just upd`, `just test`, boot
  `/up`). Watch for dependencies a bump silently drops from `Gemfile.lock`, and for **transitive
  major bumps** in the lockfile diff (e.g. #60 pulled `json` 2 → 3 and broke session cookies, #96).
  Specs only imitate Stripe: after a `stripe` bump create a real test-mode session too.
- **Dependabot version updates are off** until release (#107) — only security PRs arrive. So when
  `scan_ruby` fails because a new Brakeman is out (`--ensure-latest`), bump it by hand:
  `bundle update brakeman --conservative`. Re-enable `dependabot.yml` before the first deploy (M7).
- **Review rules:** `docs/review_rules.md` collects lessons from code review (Pravidlo / Prečo / Vzor /
  Anti-vzor). Read it before writing code and add a rule whenever review finds a repeatable mistake.
- **Language:** project docs (`docs/*.md` — plan, decision log), issue bodies and PR descriptions
  are in **Slovak**; code, comments, README, issue/PR titles and commit messages are in **English**.

## Testing

- TDD for domain logic: write the failing spec first.
- Model specs (Shoulda Matchers for validations/associations), policy specs for Pundit, and
  **request specs** for HTTP behaviour — no controller specs.
- **System specs** (`spec/system/`, headless Chromium) only for key flows that need JavaScript. Use
  `visit_calendar` / `wait_for_controller` from `spec/support/system_tests.rb`; assert on the page
  before checking the database.
- Test data via FactoryBot factories in `spec/factories/`.
- Run through the container: `just test [path]` (no browser), `just test-system [path]` (browser).

## Architecture Patterns

`docs/project_structure_patterns.md` is **aspirational, not mandatory**. Prefer the plain Rails way;
introduce a pattern (decorator, event bus, builder, metaprogramming…) only when a real need appears,
and record it in the decision log. As features are built out, follow these conventions:

- **Service Objects** in `app/services/` for business logic (e.g. `Reservations::CreateService`,
  `Payments::ProcessService`) — keep controllers and models thin.
- **Strategy pattern** for payment processing variants (`Payments::StrategyService`).
- Background work (email, weather fetch, calendar sync) goes through Sidekiq jobs in `app/jobs/`.
- Models carry `# == Schema Information` annotation comments (kept in sync via `annot8`, which
  re-annotates after every `db:migrate`) — never hand-edit them; `just annotate` refreshes them.

## UI

Follow the approved design (canvas "ChataHub UI", issue #88): mobile-first, light **and** dark mode,
Plus Jakarta Sans, pastel palette defined as Tailwind 4 `@theme` tokens — use the tokens, never raw
hex values in views. Touch targets ≥ 44 px, text contrast ≥ 4.5:1.

- **Tokens** live in `app/assets/tailwind/application.css` as `light-dark(light, dark)` values, e.g.
  `bg-canvas`, `bg-surface`, `text-ink`, `text-muted`, `border-line`, `bg-primary text-primary-ink`,
  `text-accent`, `bg-occupied`, `bg-mine`, `bg-warning`, `bg-danger`. One class works in both modes —
  no `dark:` variants needed.
- **Theme:** follows the system; `data-theme="light|dark"` on `<html>` overrides it (saved in
  `localStorage` by the `theme` Stimulus controller, applied before paint by an inline script).
- **Building blocks:** `ui_button_classes(variant)` / `ui_badge(text, tone:)` (`UiHelper`),
  `render layout: "shared/card"`, `render "shared/field", form:, attribute:, label:` and the
  navigation partials. Preview everything at **`/styleguide`** (not routed in production).
- **Pages with one form** are centered: `render layout: "shared/page", locals: { active:, narrow: true }`. Phones go through `shared/phone_field`.
- **Profile pages** (also invitation, accounts, payments, errors): `render layout: "profiles/page", locals: { current:, title: }`, with the
  menu on the left from 1024 px. Under it the menu is only at `/profile`. New ones get a row in `profiles/_menu`.
- **Error pages** are static (`public/4xx.html`, `500.html`, `offline.html`), Slovak, sharing one inline style block (a spec keeps
  it identical): change all of them together. Preview at `/404.html`.
- **Calendar page:** left is the overview (weather, who is there), the middle the calendar, right the detail of what was
  clicked (dates → booking, stay → its detail). Weather days unfold in their own card. From 1280 px all columns end in one line. Under 1280 px the overview goes below the calendar.
- **Offline (read-only):** `app/views/pwa/service-worker.js` saves the calendar, reservations, board, profile, contacts and the guide on opening the app (`READABLE`
  is an allowlist, never add pages with secrets), network first, wiped on sign-out. `offline_controller` flashes the
  glass, shows the banner and switches forms off. New caching rules mean a new cache version (`PAGES` / `ASSETS`).
- **Photo uploads:** one request per photo, `upload_controller` repeats a lost one by itself, so `Photos::UploadService` must keep the same
  file of one user only once. No Uppy (see decision log).
- **Live calendar:** `CalendarSignal` broadcasts "reload the frame", never HTML (colours differ per user). The tab that
  made the change ignores it. In dev the cable is in-process, so changes from the console do not show up live.
- **Fonts are self-hosted** (`app/assets/fonts`, OFL) — never link Google Fonts (GDPR).

## Current State

Keep this section short and update it at every milestone.

**M1 – Používatelia (`v0.1.0`) is done:** `Cabin`, and `User` with Devise login, password reset,
roles (`member`/`owner`/`admin`, Pundit deny-by-default + `verify_authorized`), invitations
(`devise_invitable`) and `rate_limit` on login/reset.

**M2 – Rezervácie (`v0.2.0`) is done:** `Reservation` (stay or block) with the overlap DB constraint,
create, cancel, no-show, companions, guests and note. `/` is the calendar (`CalendarMonth`) with a
side panel for booking and stay detail (Turbo Frames + `stay_picker` Stimulus controller).

**M3 – Základy pred platbami (`v0.3.0`) is done:** emails through Sidekiq (`MailDeliveryJob`, Mailpit in
dev), error tracking with `solid_errors` (`/errors`), system specs in Chromium, app version from the
`VERSION` file (set it in the release PR).

**M4 – Platby (`v0.4.0`) is done:** paying opens Stripe Checkout in test mode (`Payments::CheckoutService`,
`StripeStrategy`), off without a key; `ConfirmPaymentJob` alone marks it paid, after asking Stripe (webhook, `RecheckPaymentsJob`
or return page). An overdue stay blocks new ones, `PaymentReminderJob` emails reminders daily, owners and
admins see `/payment_overview`. Specs stub Stripe with `enable_stripe` + WebMock.

**M5 – UX a notifikácie (`v0.5.0`) is done:** emails about shared, cancelled and upcoming stays (`StayMailer`,
`Reservations::Notifier`, `ArrivalReminderJob`), live calendar (`CalendarSignal`), iCal feed (`CalendarFeed`), editing own
profile and password, Slovak error pages and error names (`ErrorLabel`).

**M6 – Bonusy (`v0.6.0`) is done:** photo gallery (`/photos`), board with notes and supplies (`/board`), weather with a
detail of each day (`WeatherDay`, `Weather::FetchService`, `FetchWeatherJob`), installable PWA readable offline
(`service-worker.js`), profile. The secret calendar address is only on `/calendar_token`, never in the profile.

**Next: M7 – Prvý deploy**, the last milestone. Fio transfers (and the account
balance for owners) wait for an agreement with the owners; statistics were dropped (decision log). Payments stay in test mode: before real money, the tax questions need an adviser.

## Development Environment

- Docker Compose for services (Postgres, Redis) plus a `css` service running
  `tailwindcss:watch` — see `compose.yml`. `app`/`sidekiq`
  wait for healthy dependencies. Postgres is on host port **5433** (dev DB `chata_hub_development`);
  `bundle exec rspec`/`bin/rails` outside the containers need that DB running or they fail with a
  Postgres connection/auth error.
- App code lives in WSL2 filesystem (`~/projects/chatahub`), NOT in `/mnt/c/` — critical for
  I/O performance
- VSCode + Remote WSL as primary editor
- Dockerfile has two targets: `dev` (compose) and `production` (Kamal, `config/deploy.yml`). Server settings are only in
  `.env.production`, never in the repo; run Kamal as `just kamal …`, guide in `docs/deploy.md`
- It uses `ruby:4.0.10-alpine`; if native gem build issues arise, switch to
  `ruby:4.0.10-slim` (Debian-based)

## Mobile Strategy

Hotwire web app, installable as a PWA (`app/views/pwa/manifest.json.erb`, icons in `public/`), readable offline. Hotwire Native for iOS/Android
app-store presence planned as a later milestone — no React, no separate SPA frontend.
