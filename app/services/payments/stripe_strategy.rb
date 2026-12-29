module Payments
  class StripeStrategy
    TRANSIENT_ERRORS = [ Stripe::APIConnectionError, Stripe::APIError, Stripe::RateLimitError ].freeze
    # Same colours as our light theme
    BRANDING = {
      display_name: "ChataHub", font_family: "nunito", border_style: "rounded",
      background_color: "#D7EEE1", button_color: "#2F6B4F"
    }.freeze
    LIVE_KEY = /\A(sk|rk)_live_/

    def self.secret_key
      key = Rails.configuration.x.stripe_secret_key.presence
      raise InvalidKey, "Stripe live key outside production" if key&.match?(LIVE_KEY) && !Rails.env.production?

      key
    end

    def self.enabled?
      secret_key.present?
    end

    def self.live?
      secret_key.to_s.match?(LIVE_KEY)
    end

    # Same payment gives the same session
    def create_session(payment, name:, description:, success_url:, cancel_url:)
      request do
        sessions.create(
          {
            mode: "payment",
            allowed_payment_method_types: [ "card" ],
            locale: "sk",
            line_items: [ {
              quantity: 1,
              price_data: { currency: "eur", unit_amount: payment.amount_cents, product_data: { name:, description: } }
            } ],
            branding_settings: BRANDING,
            custom_text: { submit: { message: "Zaplatené peniaze sa nevracajú." } },
            client_reference_id: payment.id.to_s,
            metadata: { payment_id: payment.id },
            success_url:, cancel_url:
          },
          { idempotency_key: "payment-#{payment.id}-#{payment.created_at.to_i}" }
        )
      end
    end

    def find_session(id)
      request { sessions.retrieve(id) }
    end

    def expire_session(id)
      request { sessions.expire(id) }
    end

    private

    def sessions
      @sessions ||= Stripe::StripeClient.new(self.class.secret_key).v1.checkout.sessions
    end

    def request
      yield
    rescue *TRANSIENT_ERRORS => e
      raise Unavailable, e.message
    rescue Stripe::AuthenticationError, Stripe::PermissionError => e
      raise InvalidKey, e.message
    rescue Stripe::StripeError => e
      raise Rejected, e.message
    end
  end
end
