class ArrivalReminderJob < ApplicationJob
  def perform
    Reservation.arriving_soon.where(arrival_reminded_at: nil).find_each do |stay|
      # Claimed first, two runs send one email
      claimed = Reservation.arriving_soon.where(id: stay.id, arrival_reminded_at: nil).update_all(arrival_reminded_at: Time.current)
      Reservations::Notifier.new(stay).upcoming if claimed == 1
    end
  end
end
