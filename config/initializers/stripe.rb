# Specs never see the real key
Rails.configuration.x.stripe_secret_key = Rails.env.test? ? nil : ENV["STRIPE_SECRET_KEY"].presence

Stripe.open_timeout = 5
Stripe.read_timeout = 10
Stripe.max_network_retries = 1
