module Webhooks
  class StripeController < ActionController::API
    EVENTS = %w[checkout.session.completed checkout.session.expired].freeze

    def create
      secret = Rails.configuration.x.stripe_webhook_secret.presence
      # An empty secret could be forged
      return head :service_unavailable unless secret

      event = Stripe::Webhook.construct_event(request.raw_post, request.headers["Stripe-Signature"].to_s, secret)
      ConfirmPaymentJob.perform_later(event.data.object.id) if EVENTS.include?(event.type)
      head :ok
    rescue JSON::ParserError, Stripe::SignatureVerificationError
      head :bad_request
    end
  end
end
