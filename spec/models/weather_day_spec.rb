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
require "rails_helper"

RSpec.describe WeatherDay do
  it "turns weather codes into kinds" do
    { 0 => :clear, 2 => :partly_cloudy, 3 => :cloudy, 48 => :fog, 61 => :rain, 73 => :snow, 81 => :rain, 86 => :snow, 95 => :storm, 40 => :cloudy }
      .each { |code, kind| expect(WeatherDay.new(code:).kind).to eq(kind) }
  end

  describe ".for_stay" do
    let(:today) { Date.current }

    before { (0..6).each { |days| create(:weather_day, date: today + days) } }

    it "has the days of the stay with the departure day" do
      stay = build(:reservation, check_in: today + 2, check_out: today + 4)

      expect(WeatherDay.for_stay(stay).map(&:date)).to eq([ today + 2, today + 3, today + 4 ])
    end

    it "leaves out past days of a running stay" do
      stay = build(:reservation, check_in: today - 2, check_out: today + 1)

      expect(WeatherDay.for_stay(stay).map(&:date)).to eq([ today, today + 1 ])
    end

    it "has nothing for a distant or cancelled stay and a block" do
      stays = [ build(:reservation, check_in: today + 20), build(:reservation, status: :cancelled, check_in: today + 1),
                build(:reservation, :block, check_in: today + 1) ]

      expect(stays.flat_map { |stay| WeatherDay.for_stay(stay).to_a }).to be_empty
    end
  end

  it "leaves out the hours of today that have passed" do
    travel_to(Time.zone.local(2027, 1, 10, 13, 20)) do
      expect(build(:weather_day, :detailed, date: Date.current).hours_ahead.map(&:hour)).to eq([ 12, 15, 18, 21 ])
      expect(build(:weather_day, :detailed, date: Date.tomorrow).hours_ahead.size).to eq(8)
    end
  end
end
