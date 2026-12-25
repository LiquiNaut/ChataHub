# Month grid with day states
class CalendarMonth
  Day = Data.define(:date, :reservation, :departure, :past, :today) do
    alias_method :past?, :past
    alias_method :today?, :today

    def free? = reservation.nil?
  end

  attr_reader :month

  def self.parse(value)
    Date.strptime(value.to_s[/\A2\d{3}-\d{2}\z/].to_s, "%Y-%m")
  rescue Date::Error
    Date.current.beginning_of_month
  end

  def initialize(month:, cabin:)
    @month = month.beginning_of_month
    @cabin = cabin
    @today = Date.current
  end

  def previous = month.prev_month
  def next = month.next_month

  # Monday-first weeks
  def leading_blanks = (month.wday - 1) % 7

  def days
    @days ||= (month..month.end_of_month).map do |date|
      Day.new(date:, reservation: night_of(date), departure: departure_on(date), past: date < @today, today: date == @today)
    end
  end

  def stays
    nearby.select { |r| r.check_out > month }
  end

  # Forecast by date, past days not
  def weather
    @weather ||= WeatherDay.where(date: [ month, @today ].max..month.end_of_month).index_by(&:date)
  end

  # Selection spans months, needs all
  def taken_nights
    booked.where("check_out > ?", @today).order(:check_in).flat_map do |reservation|
      ([ reservation.check_in, @today ].max...reservation.check_out).to_a
    end
  end

  private

  def booked
    @cabin.reservations.not_cancelled
  end

  # Includes stays leaving on the 1st
  def nearby
    @nearby ||= booked.overlapping(month - 1, month.next_month).order(:check_in).to_a.tap do |reservations|
      # Blocks show no people
      ActiveRecord::Associations::Preloader.new(records: reservations.select(&:stay?), associations: %i[user companions]).call
    end
  end

  def night_of(date)
    nearby.find { |r| r.check_in <= date && date < r.check_out }
  end

  def departure_on(date)
    nearby.find { |r| r.check_out == date }
  end
end
