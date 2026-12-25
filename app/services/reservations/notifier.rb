module Reservations
  # One email per person, so failures stay apart
  class Notifier
    def initialize(reservation)
      @reservation = reservation
    end

    def added
      deliver(:added, companions)
    end

    def cancelled(by:)
      deliver(:cancelled, everyone - [ by ], by)
    end

    def upcoming
      deliver(:upcoming, everyone)
    end

    private

    def companions
      @reservation.stay? ? @reservation.companions.to_a : []
    end

    def everyone
      @reservation.stay? ? [ @reservation.user, *companions ] : []
    end

    # The change is saved, a missing email must not hide it
    def deliver(email, people, *)
      people.each { |person| StayMailer.public_send(email, @reservation, person, *).deliver_later }
    rescue RedisClient::Error => e
      Rails.error.report(e, handled: true, severity: :error)
    end
  end
end
