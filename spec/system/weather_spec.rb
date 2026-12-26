require "rails_helper"

RSpec.describe "Weather on the calendar", type: :system do
  let(:check_in) { Date.current + 3 }

  before do
    create(:reservation, check_in:, check_out: check_in + 7)
    (0..10).each { |days| create(:weather_day, date: Date.current + days) }
    sign_in create(:user)
  end

  # Capybara's own input event does not bubble
  def change_date(label, date)
    fill_in label, with: date
    find_field(label).execute_script("this.dispatchEvent(new Event('input', { bubbles: true }))")
  end

  def column_bottoms
    page.evaluate_script(<<~JS)
      [ "#stays-title", "[data-stay-picker-target=month]", "aside a[href='/photos']" ].map((css) => {
        const part = document.querySelector(css)
        return Math.round((part.closest("section") || part).getBoundingClientRect().bottom)
      })
    JS
  end

  def inside?(css, parent)
    page.evaluate_script(<<~JS)
      (() => {
        const item = document.querySelector("#{css}")
        const [ inner, outer ] = [ item, item.closest("#{parent}") ].map((part) => part.getBoundingClientRect())
        return inner.top >= outer.top - 1 && inner.bottom <= outer.bottom + 1
      })()
    JS
  end

  it "scrolls the forecast, never the page" do
    [ -> { }, -> { use_phone } ].each do |screen|
      screen.call
      visit_calendar check_in.beginning_of_month
      pick check_in

      expect(page).to have_text("Počasie na chate")
      expect(page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")).to eq(0)
    end
  end

  it "follows the dates picked for a new stay" do
    first = Date.current + 11
    (11..13).each { |days| create(:weather_day, date: Date.current + days) }
    visit new_reservation_path(check_in: first, check_out: first + 1)
    wait_for_controller "stay-price"
    expect(page).to have_css("li[data-day]", count: 2)

    change_date "Odchod", first + 2
    expect(page).to have_css("li[data-day]", count: 3)
    change_date "Príchod", first + 30
    expect(page).to have_no_css("li[data-day]")
  end

  it "unfolds one day at a time in its card and keeps the picked dates" do
    WeatherDay.update_all(details: build(:weather_day, :detailed).details)
    [ -> { }, -> { use_phone } ].each do |screen|
      screen.call
      visit_calendar check_in.beginning_of_month >> 2
      pick (check_in.beginning_of_month >> 2) + 9
      first, second = all("summary").first(2)

      first.click
      expect(page).to have_css("details[open]", text: "Nárazy vetra", count: 1)
      second.click
      expect(page).to have_css("details[open]", count: 1)
      second.click
      expect(page).to have_no_css("details[open]")
      expect(page).to have_no_css("dialog[open]")
      expect(page).to have_text("Teraz vyber deň odchodu")
    end
  end

  it "ends all columns in one line, also with a day open" do
    WeatherDay.update_all(details: build(:weather_day, :detailed).details)
    [ 0, 6 ].each do |stays|
      stays.times { |i| create(:reservation, cabin: Cabin.first, check_in: check_in + 40 + i, check_out: check_in + 41 + i) }
      visit_calendar (check_in + 40).beginning_of_month
      wait_for_controller "unfold"
      expect(column_bottoms.uniq.size).to eq(1), column_bottoms.inspect

      all("summary").last.click
      expect(page).to have_css("details[open]")
      page.document.synchronize { raise Capybara::ElementNotFound, "day is cut off" unless inside?("details[open]", "ul") }
      expect(column_bottoms.uniq.size).to eq(1), column_bottoms.inspect
    end
    # One whole stay is left
    expect(inside?("#stays-title + ul li", "ul")).to be(true)
  end

  it "leaves the current stay beside an open day, not one that is over" do
    travel_to(Time.zone.local(2027, 3, 1, 12)) do
      %w[Eva Jana].each_with_index do |name, i|
        create(:reservation, cabin: Cabin.first, user: create(:user, name:), check_in: Date.new(2027, 3, 5 + i * 10), check_out: Date.new(2027, 3, 8 + i * 10))
      end
    end
    travel_to(Time.zone.local(2027, 3, 10, 12)) do
      create(:weather_day, date: Date.current)
      sign_in create(:user)
      visit_calendar Date.current
      expect(page).to have_css("#stays-title + ul li", count: 2)

      find("summary").click
      expect(page).to have_css("#stays-title + ul li", count: 1, text: "Jana")
    end
  end

  it "marks the days of the open stay" do
    visit_calendar check_in.beginning_of_month
    pick check_in
    expect(page).to have_css("[data-date='#{check_in.iso8601}'][data-open]")
    expect(page).to have_css("a[data-open]", count: 1)

    click_button "Zavrieť detail"
    expect(page).to have_no_css("[data-open]")
  end
end
