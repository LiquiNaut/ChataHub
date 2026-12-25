require "rails_helper"

RSpec.describe "Offline mode" do
  let(:user) { create(:user) }
  let(:check_in) { Date.current.beginning_of_month >> 2 }
  let!(:stay) { create(:reservation, user: create(:user, name: "Jana Nováková"), check_in:, check_out: check_in + 3) }

  before { sign_in user }

  def saved_pages
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      caches.open("chatahub-pages-v1").then((cache) => cache.keys()).then((keys) => done(keys.map((key) => new URL(key.url).pathname + new URL(key.url).search)))
    JS
  end

  def wait_for_saved(path)
    page.document.synchronize(10) { raise Capybara::ElementNotFound, "#{path} is not saved" unless saved_pages.include?(path) }
  end

  it "shows the last calendar and board, only for reading" do
    create(:supply_item, name: "Drevo")
    visit_calendar check_in
    wait_for_saved "/calendar?month=#{check_in.strftime("%Y-%m")}"
    click_link "Nástenka"
    expect(page).to have_text("Drevo")
    wait_for_saved "/board"
    go_offline

    page.refresh
    expect(page).to have_text("Server neodpovedá, stav z")
    expect(page).to have_text("Drevo")
    expect(page).to have_button("Pridať poznámku", disabled: true)

    visit calendar_path(month: check_in.strftime("%Y-%m"))
    expect(page).to have_text("Jana Nováková")
    click_link "Fotky"
    expect(page).to have_css("h1", text: "Si offline")

    go_online
    click_link "Nástenka"
    expect(page).to have_button("Pridať poznámku", disabled: false)
    expect(page).to have_no_text("Server neodpovedá")
  end

  it "keeps the calendar when a month or stay is not saved" do
    visit_calendar check_in
    wait_for_saved "/calendar?month=#{check_in.strftime("%Y-%m")}"
    go_offline

    find("a", text: "Jana Nováková").click
    expect(page).to have_text("Toto nie je uložené.")
    pick check_in + 5
    pick check_in + 6
    expect(page).to have_text("Bez spojenia sa nedá rezervovať.")

    go_online
    click_button "Skúsiť znova"
    expect(page).to have_no_text("Server neodpovedá")
    wait_for_controller "stay-picker"
    find("a", text: "Jana Nováková").click
    expect(page).to have_css("#stay", text: "3 noci")
  end

  it "forgets everything after signing out" do
    visit root_path
    wait_for_saved "/"
    click_link "Profil"
    expect(page).to have_css("h1", text: "Profil")
    expect(saved_pages).not_to include("/profile")
    click_button "Odhlásiť sa"
    expect(page).to have_button("Prihlásiť sa")
    page.document.synchronize { raise Capybara::ElementNotFound, "still saved" if saved_pages.any? }

    go_offline
    visit root_path
    expect(page).to have_css("h1", text: "Si offline")
    expect(page).to have_no_text("Jana Nováková")
  end

  it "stops changes when the connection drops on an open page" do
    visit board_path
    wait_for_controller "offline"
    page.execute_script("window.dispatchEvent(new Event('offline'))")
    expect(page).to have_button("Pridať poznámku", disabled: true)

    page.execute_script("window.dispatchEvent(new Event('online'))")
    expect(page).to have_button("Pridať poznámku", disabled: false)
  end

  it "shows the saved page when the server is too slow" do
    visit root_path
    wait_for_saved "/"
    allow(Rails.application).to receive(:call).and_wrap_original do |original, env|
      sleep 5 if env["PATH_INFO"] == "/"
      original.call(env)
    end

    visit root_path
    expect(page).to have_text("Server neodpovedá, stav z", wait: 4.5)
    sleep 2.5
  end
end
