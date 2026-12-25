module Payments
  # Returns the payment page URL, nil when already paid there
  class CheckoutService
    def initialize(reservation, strategy: StripeStrategy.new)
      @reservation = reservation
      @strategy = strategy
    end

    def call(success_url:, cancel_url:)
      payment = open_payment
      session = session_for(payment, success_url:, cancel_url:)

      if session.status == "expired"
        payment.failed!
        payment = open_payment
        session = session_for(payment, success_url:, cancel_url:)
      end

      return payment.verify! && nil if session.status == "complete"

      ensure_still_payable(payment)
      session.url
    end

    private

    # The index allows one pending
    def open_payment
      @reservation.payments.pending.first ||
        Payment.transaction(requires_new: true) do
          @reservation.payments.create!(amount_cents: @reservation.total_cents, provider: :stripe)
        end
    rescue ActiveRecord::RecordNotUnique
      @reservation.payments.pending.reload.first!
    end

    def session_for(payment, **urls)
      return @strategy.find_session(payment.provider_payment_id) if payment.provider_payment_id

      @strategy.create_session(payment, name: "Pobyt na chate", description:, **urls).tap do |session|
        payment.update!(provider_payment_id: session.id)
      end
    rescue Unavailable, Rejected
      give_up(payment)
      raise
    end

    # Stripe replays errors for the same key
    def give_up(payment)
      payment.failed! if payment.reload.provider_payment_id.nil?
    end

    # Cancelled while Stripe was answering
    def ensure_still_payable(payment)
      return if @reservation.reload.payable?

      ClosePaymentJob.perform_later(payment)
      raise NotPayable, "Reservation #{@reservation.id} is not payable"
    end

    def description
      helpers = ApplicationController.helpers
      [
        helpers.format_stay(@reservation.check_in, @reservation.check_out),
        I18n.t("reservations.nights", count: @reservation.nights),
        I18n.t("reservations.persons", count: @reservation.persons),
        "#{helpers.format_money(@reservation.price_per_person_night_cents)} za osobu a noc"
      ].join(" · ")
    end
  end
end
