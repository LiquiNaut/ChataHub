require "rails_helper"

RSpec.describe "Error pages in a panel", :error_pages do
  let(:user) { create(:user) }
  let(:stay) { create(:reservation, user:, check_in: Date.current + 2, check_out: Date.current + 4) }

  before do
    Capybara.raise_server_errors = false
    sign_in user
  end

  after { Capybara.raise_server_errors = true }

  it "shows the whole page for a stay that is gone and leads back" do
    allow(CalendarSignal).to receive(:broadcast)
    stay
    visit_calendar stay.check_in
    stay.destroy!

    find("[data-date='#{stay.check_in.iso8601}']").click
    expect(page).to have_css("h1", text: "Túto stránku sme nenašli")

    click_link "Späť do kalendára"
    expect(page).to have_text("Kto je na chate")
    expect(page).to have_no_css(".error-page")
  end

  it "never shows Turbo's own message when the payment page crashes" do
    enable_stripe
    payment = create(:payment, reservation: stay, status: :verifying)
    visit reservation_payment_path(stay)
    expect(page).to have_css("h1", text: "Platbu overujeme")

    allow_any_instance_of(PaymentsController).to receive(:show).and_raise("Spadlo")
    expect(page).to have_css("h1", text: "Niečo sa pokazilo", wait: 10)
    expect(payment.reload).to be_verifying
  end
end
