# ChataHub task runner — run `just` to list recipes.
# DB-dependent commands run inside the `app` container because config/database.yml
# uses host `db` (a Docker-network name that doesn't resolve on the host).

# Show all recipes
default:
    @just --list

# --- Docker lifecycle ---

# Build + start all services (foreground)
up:
    docker compose up --build

# Build + start all services (detached)
upd:
    docker compose up --build -d

# Stop services (keep data)
down:
    docker compose down

# Stop services + wipe volumes (full reset)
reset:
    docker compose down -v

# Tail logs of all services
logs:
    docker compose logs -f

# Open a shell in the app container
sh:
    docker compose exec app bash

# --- Rails ---

# Rails console
console:
    docker compose exec app bin/rails console

# Create + migrate the database
db-setup:
    docker compose exec app bin/rails db:create db:migrate

# Run pending migrations
migrate:
    docker compose exec app bin/rails db:migrate

# Save the Stripe webhook secret to .env (needs STRIPE_SECRET_KEY there)
stripe-secret:
    #!/usr/bin/env sh
    set -e
    secret=$(docker compose run --rm --no-deps -T stripe listen --print-secret 2>/dev/null | grep -o 'whsec_[A-Za-z0-9]*') || { echo "Stripe key is missing or wrong"; exit 1; }
    sed -i "s|^STRIPE_WEBHOOK_SECRET=.*|STRIPE_WEBHOOK_SECRET=$secret|" .env
    docker compose up -d app sidekiq stripe
    echo "Saved, app restarted"

# Refresh model schema annotations (annot8)
annotate:
    docker compose exec app bin/rails annotate_models

# --- Tests & checks (mirrors CI) ---

# Run the RSpec suite without the browser (pass a path to scope, e.g. `just test spec/models`)
test *args:
    docker compose exec app bundle exec rspec --tag ~type:system {{ args }}

# Run the browser specs in headless Chromium
test-system *args="spec/system":
    #!/usr/bin/env sh
    trap 'docker compose --profile test stop selenium' EXIT
    docker compose --profile test up -d --wait selenium && docker compose exec app bundle exec rspec {{ args }}

# RuboCop lint
lint:
    docker compose exec app bundle exec rubocop

# RuboCop autocorrect
lint-fix:
    docker compose exec app bundle exec rubocop -a

# Brakeman security scan
brakeman:
    docker compose exec app bundle exec brakeman

# Importmap vulnerability audit
audit:
    docker compose exec app bin/importmap audit

# Full CI bundle (runs inside the container so the DB host resolves)
ci:
    docker compose exec app bin/ci

# --- Server (settings in .env.production, see docs/deploy.md) ---

# Run Kamal, e.g. `just kamal deploy`
kamal *args:
    #!/usr/bin/env sh
    set -e
    [ -f .env.production ] || { echo "Copy .env.production.example to .env.production and fill it in"; exit 1; }
    set -a; . ./.env.production; set +a
    bundle exec kamal {{ args }}
