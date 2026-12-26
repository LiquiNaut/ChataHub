require "rails_helper"

RSpec.describe WeatherDayPolicy do
  it "lets every user see the weather" do
    expect(described_class.new(build(:user), build(:weather_day))).to be_show
  end
end
