require "rails_helper"

RSpec.describe CalendarMonth do
  let(:cabin) { create(:cabin) }

  def month(date, today: Date.new(2027, 1, 10))
    travel_to(today) { described_class.new(month: date, cabin: cabin) }
  end

  def day(calendar, date)
    calendar.days.find { |d| d.date == date }
  end

  describe ".parse" do
    it "reads a YYYY-MM month" do
      expect(described_class.parse("2027-02")).to eq(Date.new(2027, 2, 1))
    end

    it "falls back to the current month" do
      travel_to(Date.new(2027, 1, 10)) do
        expect(described_class.parse("nonsense")).to eq(Date.new(2027, 1, 1))
        expect(described_class.parse(nil)).to eq(Date.new(2027, 1, 1))
        expect(described_class.parse("9999999-01")).to eq(Date.new(2027, 1, 1))
        expect(described_class.parse("0000-01")).to eq(Date.new(2027, 1, 1))
      end
    end
  end

  describe "grid" do
    it "starts weeks on Monday" do
      # 1 Feb 2027 is a Monday, 1 Jan 2027 a Friday
      expect(month(Date.new(2027, 2, 1)).leading_blanks).to eq(0)
      expect(month(Date.new(2027, 1, 1)).leading_blanks).to eq(4)
    end

    it "lists every day of the month" do
      days = month(Date.new(2027, 2, 1)).days

      expect(days.map(&:date)).to eq((Date.new(2027, 2, 1)..Date.new(2027, 2, 28)).to_a)
    end

    it "links to the previous and next month" do
      calendar = month(Date.new(2027, 1, 1))

      expect(calendar.previous).to eq(Date.new(2026, 12, 1))
      expect(calendar.next).to eq(Date.new(2027, 2, 1))
    end

    it "marks past days and today" do
      calendar = month(Date.new(2027, 1, 1))

      expect(day(calendar, Date.new(2027, 1, 9))).to be_past
      expect(day(calendar, Date.new(2027, 1, 10))).to be_today
      expect(day(calendar, Date.new(2027, 1, 10))).not_to be_past
    end
  end

  describe "occupancy" do
    let!(:stay) do
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 30), check_out: Date.new(2027, 2, 2))
    end

    it "marks the nights of a stay, not its departure day" do
      calendar = month(Date.new(2027, 1, 1), today: Date.new(2027, 1, 1))

      expect(day(calendar, Date.new(2027, 1, 30)).reservation).to eq(stay)
      expect(day(calendar, Date.new(2027, 1, 31)).reservation).to eq(stay)
      expect(day(calendar, Date.new(2027, 1, 29))).to be_free
    end

    it "shows a stay across the month boundary in both months" do
      february = month(Date.new(2027, 2, 1), today: Date.new(2027, 1, 1))

      expect(day(february, Date.new(2027, 2, 1)).reservation).to eq(stay)
      expect(day(february, Date.new(2027, 2, 2))).to be_free
      expect(day(february, Date.new(2027, 2, 2)).departure).to eq(stay)
    end

    it "counts no-shows but ignores cancelled stays" do
      stay.cancel!
      no_show = create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 5), check_out: Date.new(2027, 1, 6))
      travel_to(Date.new(2027, 1, 7)) { no_show.mark_no_show! }

      calendar = month(Date.new(2027, 1, 1), today: Date.new(2027, 1, 1))

      expect(day(calendar, Date.new(2027, 1, 30))).to be_free
      expect(day(calendar, Date.new(2027, 1, 5)).reservation).to eq(no_show)
    end

    it "lists the month's stays by check-in" do
      earlier = create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 5), check_out: Date.new(2027, 1, 7))
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 3, 5), check_out: Date.new(2027, 3, 7))

      calendar = month(Date.new(2027, 1, 1), today: Date.new(2027, 1, 1))

      expect(calendar.stays).to eq([ earlier, stay ])
    end

    it "ignores other cabins" do
      calendar = described_class.new(month: Date.new(2027, 1, 1), cabin: create(:cabin))

      expect(calendar.stays).to be_empty
    end
  end

  describe "#taken_nights" do
    it "lists every future taken night, whatever month is shown" do
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 1, 8), check_out: Date.new(2027, 1, 12))
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 3, 1), check_out: Date.new(2027, 3, 2))
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 4, 1), check_out: Date.new(2027, 4, 3), status: :cancelled)

      calendar = month(Date.new(2027, 1, 1), today: Date.new(2027, 1, 10))

      expect(calendar.taken_nights).to eq([ Date.new(2027, 1, 10), Date.new(2027, 1, 11), Date.new(2027, 3, 1) ])
    end
  end
end
