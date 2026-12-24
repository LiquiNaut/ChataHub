require "rails_helper"

RSpec.describe FormatHelper, type: :helper do
  describe "#format_money" do
    it "formats cents as euros" do
      expect(helper.format_money(250)).to eq("2,50 €")
    end

    it "separates thousands" do
      expect(helper.format_money(123_450)).to eq("1 234,50 €")
    end

    it "formats zero" do
      expect(helper.format_money(0)).to eq("0,00 €")
    end
  end

  describe "#format_stay" do
    it "shortens a stay within one month" do
      expect(helper.format_stay(Date.new(2026, 11, 20), Date.new(2026, 11, 22))).to eq("20. – 22. 11. 2026")
    end

    it "shows both months across a month" do
      expect(helper.format_stay(Date.new(2026, 11, 30), Date.new(2026, 12, 2))).to eq("30. 11. – 2. 12. 2026")
    end

    it "shows both years across New Year" do
      expect(helper.format_stay(Date.new(2026, 12, 30), Date.new(2027, 1, 2))).to eq("30. 12. 2026 – 2. 1. 2027")
    end
  end
end
