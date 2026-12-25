# Asks Stripe, never trusts the message itself
class ConfirmPaymentJob < ApplicationJob
  self.enqueue_after_transaction_commit = true

  retry_on Payments::Unavailable, wait: :polynomially_longer, attempts: 10
  discard_on Payments::Rejected, report: true

  def perform(session_id, strategy: Payments::StripeStrategy.new)
    payment = Payment.stripe.find_by(provider_payment_id: session_id)
    # Another app or database on the same account
    return logger.warn("Unknown Stripe session") unless payment

    Payments::ConfirmService.new(payment, strategy.find_session(session_id)).call
  end
end
