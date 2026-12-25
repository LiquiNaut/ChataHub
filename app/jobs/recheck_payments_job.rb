# Asks Stripe again, no payment stays stuck
class RecheckPaymentsJob < ApplicationJob
  def perform
    return unless Payments::StripeStrategy.enabled?

    Payment.stripe.unresolved.find_each { |payment| ConfirmPaymentJob.perform_later(payment.provider_payment_id) }
  end
end
