# == Schema Information
#
# Table name: weather_days
#
#  id               :bigint           not null, primary key
#  code             :integer          not null
#  date             :date             not null
#  details          :jsonb            not null
#  rain_probability :integer
#  temperature_max  :float            not null
#  temperature_min  :float            not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_weather_days_on_date  (date) UNIQUE
#
class WeatherDay < ApplicationRecord
  # WMO weather codes
  KINDS = {
    0..0 => :clear, 1..2 => :partly_cloudy, 3..3 => :cloudy, 45..48 => :fog, 51..67 => :rain, 71..77 => :snow,
    80..82 => :rain, 85..86 => :snow, 95..99 => :storm
  }.freeze

  # Three hours of the day
  Hour = Data.define(:hour, :code, :temperature, :rain_probability, :night) do
    alias_method :night?, :night

    def kind = WeatherDay.kind_of(code)
  end

  scope :coming, -> { where(date: Date.current..).order(:date) }

  # Departure day included, past days not
  def self.for_stay(reservation)
    return none unless reservation.stay? && reservation.confirmed?

    where(date: [ reservation.check_in, Date.current ].max..reservation.check_out).order(:date)
  end

  def self.kind_of(code)
    KINDS.find { |codes, _| codes.cover?(code) }&.last || :cloudy
  end

  def to_param = date.iso8601
  def kind = self.class.kind_of(code)
  def night? = false

  def hours
    details.fetch("hours", []).map { |hour| Hour.new(**hour.symbolize_keys) }
  end

  # Today without what has passed
  def hours_ahead
    date.today? ? hours.select { |hour| hour.hour + 3 > Time.current.hour } : hours
  end
end
