require "rails_helper"

RSpec.describe "Live calendar" do
  let!(:cabin) { create(:cabin) }
  let(:month) { Date.current.beginning_of_month >> 2 }
  let(:jana) { create(:user, name: "Jana Nováková") }

  def open_calendar
    sign_in create(:user)
    visit_calendar month
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all)
    # A late request here would use up the next sign_in
    wait_for_saved "/calendar?month=#{month.strftime("%Y-%m")}"
    wait_for_main_pages
  end

  it "shows somebody else's booking and its cancelling without a reload" do
    open_calendar
    page.execute_script("window.samePage = true")

    using_session("jana") do
      sign_in jana
      visit_calendar month
      pick month + 9
      pick month + 12
      within("#booking") { click_button "Rezervovať" }
      expect(page).to have_text("Rezervácia je potvrdená.")
    end

    expect(page).to have_css("[data-date='#{(month + 9).iso8601}'][data-stay-url]")
    expect(page).to have_text("Jana Nováková")

    jana.reservations.sole.cancel!
    expect(page).to have_no_text("Jana Nováková")
    expect(page.evaluate_script("window.samePage")).to be(true)
  end

  it "stays as it is in the tab that booked" do
    open_calendar
    page.execute_script(<<~JS)
      window.reloads = 0
      window.addEventListener("turbo:before-fetch-request", ({ target }) => { if (target.id === "calendar") window.reloads++ })
    JS
    pick month + 9
    pick month + 12
    within("#booking") { click_button "Rezervovať" }

    expect(page).to have_text("Rezervácia je potvrdená.")
    expect(page.evaluate_script("window.reloads")).to eq(0)
  end

  it "keeps the picked dates and the form when other dates change" do
    open_calendar
    pick month + 9
    pick month + 12
    fill_in "Poznámka", with: "Berieme psa"
    # Runs before the page's own handlers
    page.execute_script(<<~JS)
      window.addEventListener("turbo:frame-render", () => {
        window.pickedAtRender = document.querySelector("[data-date='#{(month + 9).iso8601}']").ariaPressed
      }, { capture: true, once: true })
    JS

    create(:reservation, cabin:, user: jana, check_in: month + 20, check_out: month + 22)

    expect(page).to have_text("Jana Nováková", minimum: 1)
    expect(page).to have_css("[data-date='#{(month + 9).iso8601}'][aria-pressed=true]")
    expect(page.evaluate_script("window.pickedAtRender")).to eq("true")
    expect(page).to have_field("Poznámka", with: "Berieme psa")
    expect(page).to have_button("Rezervovať")
  end

  it "says when somebody takes the picked dates" do
    open_calendar
    pick month + 9
    pick month + 12
    expect(page).to have_button("Rezervovať")

    create(:reservation, cabin:, user: jana, check_in: month + 11, check_out: month + 14)

    expect(page).to have_text("Vybraný termín medzitým niekto obsadil. Vyber iný.")
    expect(page).to have_no_button("Rezervovať")
    pick month + 20
    expect(page).to have_text("Teraz vyber deň odchodu.")
  end

  it "is up to date after going back" do
    open_calendar
    click_link "Profil"
    expect(page).to have_css("h1", text: "Moje údaje")
    create(:reservation, cabin:, user: jana, check_in: month + 9, check_out: month + 12)

    page.go_back

    expect(page).to have_text("Jana Nováková")
  end

  it "catches up after a lost connection" do
    open_calendar
    source = "document.querySelector('turbo-cable-stream-source')"
    page.execute_script("#{source}.subscription.consumer.disconnect()")
    expect(page).to have_no_css("turbo-cable-stream-source[connected]", visible: :all)
    create(:reservation, cabin:, user: jana, check_in: month + 9, check_out: month + 12)
    expect(page).to have_no_text("Jana Nováková", wait: 1)

    page.execute_script("#{source}.subscription.consumer.connect()")

    expect(page).to have_text("Jana Nováková")
  end
end
