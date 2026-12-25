module Payments
  # Applies what Stripe says, safe to repeat
  class ConfirmService
    def initialize(payment, session)
      @payment = payment
      @session = session
    end

    def call
      return close if @session.status == "expired"
      return unless @session.payment_status == "paid"
      return report("Payment #{@payment.id} has a different amount") unless amount_matches?

      report("Payment #{@payment.id} was paid after its stay ended") if mark_paid && !@payment.reservation.confirmed?
    rescue ActiveRecord::RecordNotUnique
      report("Reservation #{@payment.reservation_id} was paid twice")
    end

    private

    def amount_matches?
      @session.amount_total == @payment.amount_cents && @session.currency == "eur"
    end

    # True only the first time
    def mark_paid
      @payment.with_lock do
        next false if @payment.paid?

        @payment.update!(status: :paid, paid_at: Time.current)
        PaymentMailer.paid(@payment).deliver_later
        true
      end
    end

    def close
      @payment.with_lock { @payment.failed! unless @payment.paid? }
    end

    # Admin has to look at it
    def report(message)
      Rails.error.report(NeedsAttention.new(message), handled: true, severity: :error)
    end
  end
end
