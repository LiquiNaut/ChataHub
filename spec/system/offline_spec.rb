require "rails_helper"

RSpec.describe "Offline mode" do
  let(:user) { create(:user) }
  let(:check_in) { Date.current.beginning_of_month >> 2 }
  let!(:stay) { create(:reservation, user: create(:user, name: "Jana Nováková"), check_in:, check_out: check_in + 3) }

  before { sign_in user }

  it "shows the last calendar and board, only for reading" do
    create(:supply_item, name: "Drevo")
    create(:guide_section, body: "Uzáver je v pivnici.")
    visit_calendar check_in
    wait_for_saved "/calendar?month=#{check_in.strftime("%Y-%m")}"
    click_link "Nástenka"
    expect(page).to have_text("Drevo")
    wait_for_saved "/board"
    wait_for_saved "/contacts"
    wait_for_saved "/guide"
    go_offline

    page.refresh
    expect(page).to have_text("Bez spojenia · stav z")
    expect(page).to have_text("Drevo")
    expect(page).to have_button("Nová poznámka", disabled: true)

    visit calendar_path(month: check_in.strftime("%Y-%m"))
    expect(page).to have_text("Jana Nováková")
    visit guide_sections_path
    expect(page).to have_text("Uzáver je v pivnici.")
    visit contacts_path
    expect(page).to have_link("+421 901 234 567")
    expect(find_link("Fotky").style("pointer-events")).to eq("pointer-events" => "none")
    visit photos_path
    expect(page).to have_css("h1", text: "Si offline")

    go_online
    click_link "Nástenka"
    expect(page).to have_button("Nová poznámka", disabled: false)
    expect(page).to have_no_text("Bez spojenia")
  end

  it "keeps the calendar when a month or stay is not saved" do
    visit_calendar check_in
    wait_for_saved "/calendar?month=#{check_in.strftime("%Y-%m")}"
    go_offline

    find("a", text: "Jana Nováková").click
    expect(page).to have_text("Toto nie je uložené")
    pick check_in + 5
    pick check_in + 6
    expect(page).to have_text("Bez spojenia sa nedá rezervovať.")

    go_online
    click_button "Skúsiť znova"
    expect(page).to have_no_text("Bez spojenia")
    wait_for_controller "stay-picker"
    find("a", text: "Jana Nováková").click
    expect(page).to have_css("#stay", text: "3 noci")
  end

  it "saves all main pages after signing in, none of them opened" do
    logout
    create(:note, body: "Vypni istič")
    create(:reservation, user:, check_in: Date.current + 5, check_out: Date.current + 7)
    visit new_user_session_path
    fill_in "E-mail", with: user.email
    fill_in "Heslo", with: user.password
    click_button "Prihlásiť sa"
    expect(page).to have_css("h2", text: "Nová rezervácia")
    wait_for_main_pages
    go_offline

    visit root_path
    expect(page).to have_text("Bez spojenia · stav z")
    click_link "Moje rezervácie"
    expect(page).to have_text("2 noci")
    click_link "Nástenka"
    expect(page).to have_text("Vypni istič")
    click_link "Kalendár"
    click_link "Nasledujúci mesiac"
    expect(page).to have_css("[data-date='#{Date.current.next_month.beginning_of_month.iso8601}']")
    use_phone
    visit board_path
    click_link "Zásoby"
    expect(page).to have_text("Nič nechýba.")
  end

  it "forgets everything after signing out" do
    visit root_path
    wait_for_main_pages
    click_link "Profil"
    expect(page).to have_css("h1", text: "Moje údaje")
    expect(saved_pages).to include("/profile")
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
    wait_for_controller "dialog"
    click_button "Nová poznámka"
    fill_in "Text pre rodinu", with: "Došlo drevo"
    page.execute_script("window.dispatchEvent(new Event('offline'))")
    expect(page).to have_text("Nemáš spojenie")
    expect(page).to have_no_text("Nemáš spojenie")
    expect(page).to have_button("Pridať poznámku", disabled: true)

    page.execute_script("window.dispatchEvent(new Event('online'))")
    expect(page).to have_text("Spojenie obnovené")
    expect(page).to have_no_text("Spojenie obnovené")
    expect(page).to have_field("Text pre rodinu", with: "Došlo drevo")
    click_button "Pridať poznámku"
    expect(page).to have_css("p", text: "Došlo drevo")
  end

  it "shows the profile without the calendar address, the theme still changes" do
    user.reset_calendar_token!
    visit profile_path
    wait_for_main_pages
    click_link "Kalendár v telefóne"
    expect(page).to have_field("Tvoja tajná adresa")
    saved = page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      caches.keys().then((names) => Promise.all(names.map((name) => caches.open(name).then(async (cache) => {
        const pages = await Promise.all((await cache.keys()).map((key) => cache.match(key).then((page) => page.text())))
        return pages.join("")
      })))).then((all) => done(all.join("")))
    JS
    expect(saved).to include(user.email)
    expect(saved).not_to include(user.calendar_token)
    go_offline

    visit profile_path
    expect(page).to have_text("Bez spojenia · stav z")
    expect(page).to have_button("Odhlásiť sa", disabled: true)
    expect(page).to have_text("Odhlásiť sa dá až po pripojení.")
    [ "Zmeniť heslo", "Kalendár v telefóne" ].each do |link|
      expect(find_link(link).style("pointer-events")).to eq("pointer-events" => "none")
    end

    wait_for_controller "theme"
    expect(page).to have_no_text("Nemáš spojenie")
    click_button "Vzhľad"
    find("[role=radio]", text: "Tmavý").click
    expect(page).to have_css("html[data-theme=dark]")
  end

  it "shows the saved page when the server is too slow" do
    visit root_path
    wait_for_main_pages
    allow(Rails.application).to receive(:call).and_wrap_original do |original, env|
      sleep 5 if env["PATH_INFO"] == "/"
      original.call(env)
    end

    visit root_path
    expect(page).to have_text("Bez spojenia · stav z", wait: 4.5)
    sleep 2.5
  end
end
