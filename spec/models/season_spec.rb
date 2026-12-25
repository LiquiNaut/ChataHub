require "rails_helper"

RSpec.describe Season do
  it "names the season of a date" do
    { "2026-03-01" => "Jar 2026", "2026-08-31" => "Leto 2026", "2026-09-01" => "Jeseň 2026", "2026-12-24" => "Zima 2026/27",
      "2027-02-28" => "Zima 2026/27" }.each do |date, name|
      expect(Season.new(Date.parse(date)).name).to eq(name)
    end
  end

  it "covers three whole months" do
    expect(Season.new(Date.new(2027, 1, 15)).dates).to eq(Date.new(2026, 12, 1)...Date.new(2027, 3, 1))
  end

  it "is found by its key" do
    season = Season.new(Date.new(2026, 7, 15))

    expect(Season.parse(season.key)).to eq(season)
    expect([ nil, "", "leto", "2026-13", "2026-07-01" ].map { |key| Season.parse(key) }).to all(be_nil)
  end
end
