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

    attach_file "Pridať fotky", %w[photo.jpg document.jpg].map { |name| file_fixture(name).to_s }, make_visible: true

    expect(page).to have_text("Nahrané fotky: 1 z 2.\ndocument.jpg: Súbor musí byť fotka")
    expect(page).to have_css("li img", count: 1)
    loaded = "[...document.images].every((image) => image.complete && image.naturalWidth > 0)"
    page.document.synchronize { raise Capybara::ElementNotFound unless page.evaluate_script(loaded) }

    find("li a").click
    expect(page).to have_text("Odfotené 15. 7. 2026")
    click_button "Vymazať"
    within("#confirm-dialog") { click_button "Vymazať" }
    expect(page).to have_text("Zatiaľ tu nie sú žiadne fotky.")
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
