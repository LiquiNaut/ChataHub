module Reservations
  # Frees the dates and tells the others, once
  class CancelService
    def initialize(reservation, by:)
      @reservation = reservation
      @by = by
    end

    def call
      cancelled = @reservation.with_lock { !@reservation.cancelled? && @reservation.cancel! }
      Notifier.new(@reservation).cancelled(by: @by) if cancelled
    end
  end
end
