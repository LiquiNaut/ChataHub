# Makes an open payment page unusable
class ClosePaymentJob < ApplicationJob
  self.enqueue_after_transaction_commit = true

  retry_on Payments::Unavailable, wait: :polynomially_longer, attempts: 8
  discard_on ActiveJob::DeserializationError

  def perform(payment, strategy: Payments::StripeStrategy.new)
    return if payment.paid?
    return payment.failed! unless payment.provider_payment_id

    session = strategy.find_session(payment.provider_payment_id)
    session = strategy.expire_session(session.id) if session.status == "open"
    return ConfirmPaymentJob.perform_later(session.id) if session.status == "complete"

    payment.failed! if session.status == "expired"
  end
end
