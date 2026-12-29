require "rails_helper"

RSpec.describe "Photo gallery" do
  # The upload sends its own token
  around do |example|
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  it "uploads photos one by one and shows them" do
    create(:cabin)
    sign_in create(:user, name: "Eva Kováčová")
    visit photos_path
    wait_for_controller "upload"

    # Cold start, first requests compile the code
    attach_file "Pridať fotky", %w[photo.jpg document.jpg].map { |name| file_fixture(name).to_s }, make_visible: true

    expect(page).to have_text("Nahrané fotky: 1 z 2.\ndocument.jpg: Súbor musí byť fotka", wait: 20)
    expect(page).to have_css("li img", count: 1)
    loaded = "[...document.images].every((image) => image.complete && image.naturalWidth > 0)"
    page.document.synchronize { raise Capybara::ElementNotFound unless page.evaluate_script(loaded) }

    find("li a").click
    expect(page).to have_text("Odfotené 15. 7. 2026")
    click_button "Vymazať"
    within("#confirm-dialog") { click_button "Vymazať" }
    expect(page).to have_text("Zatiaľ tu nie sú žiadne fotky.")
  end

  describe "with a weak signal" do
    before do
      create(:cabin)
      sign_in create(:user)
      visit photos_path
      wait_for_controller "upload"
    end

    def choose(*names)
      attach_file "Pridať fotky", names.map { |name| file_fixture(name).to_s }, make_visible: true
    end

    it "waits for the connection and finishes by itself" do
      go_offline
      choose "photo.jpg", "no_date.png"
      expect(page).to have_text("Čakám na pripojenie, zostáva 2 z 2.")

      go_online
      page.execute_script("window.dispatchEvent(new Event('online'))")
      expect(page).to have_text("Nahrané fotky: 2 z 2.")
      expect(page).to have_css("li img", count: 2)
    end

    it "saves a photo once when only the answer is lost" do
      lost = false
      allow(Rails.application).to receive(:call).and_wrap_original do |original, env|
        answer = original.call(env)
        next answer if lost || env["REQUEST_METHOD"] != "POST"

        lost = true
        env["rack.hijack"].call.close
        [ 200, {}, [] ]
      end

      choose "photo.jpg"
      expect(page).to have_text("Nahrané fotky: 1 z 1.")
      expect(lost).to be(true)
      expect(Photo.count).to eq(1)
    end

    it "stops when the sign-in is gone" do
      go_offline
      choose "photo.jpg", "no_date.png"
      expect(page).to have_text("Čakám na pripojenie")
      page.driver.browser.manage.delete_all_cookies
      logout

      go_online
      expect(page).to have_text("Nahrané fotky: 0 z 2.\nPrihlásenie vypršalo.")
      # Time enough to leave for the sign-in page
      sleep 1
      expect(page).to have_text("Prihlásenie vypršalo.")
    end

    it "asks before leaving" do
      go_offline
      choose "photo.jpg"
      expect(page).to have_text("Čakám na pripojenie")

      dismiss_confirm("Fotky sa ešte nahrávajú") { click_link "Kalendár" }
      expect(page).to have_text("Čakám na pripojenie")

      go_online
      expect(page).to have_text("Nahrané fotky: 1 z 1.")
      click_link "Kalendár"
      expect(page).to have_css("[data-date]")
    end
  end

  it "opens from the stack beside the calendar, which makes room for a booking" do
    create(:cabin)
    create(:photo)
    sign_in create(:user)
    month = Date.current.beginning_of_month >> 2
    visit_calendar month
    expect(page).to have_link("Fotky z chaty")

    pick month + 9
    pick month + 12
    expect(page).to have_button("Rezervovať")
    expect(page).to have_no_link("Fotky z chaty")

    find("body").send_keys(:escape)
    click_link "Fotky z chaty"
    expect(page).to have_css("h1", text: "Fotky")
  end
end
