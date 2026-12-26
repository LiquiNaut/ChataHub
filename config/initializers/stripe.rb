# Specs never see the real key
Rails.configuration.x.stripe_secret_key = Rails.env.test? ? nil : ENV["STRIPE_SECRET_KEY"].presence
Rails.configuration.x.stripe_webhook_secret = Rails.env.test? ? nil : ENV["STRIPE_WEBHOOK_SECRET"].presence
# First day of paying in the app
Rails.configuration.x.payments_since = Rails.env.test? ? nil : ENV["PAYMENTS_SINCE"].presence&.to_date

Stripe.open_timeout = 5
Stripe.read_timeout = 10
Stripe.max_network_retries = 1
