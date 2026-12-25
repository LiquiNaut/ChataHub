require "rails_helper"

RSpec.describe "Paying for a stay" do
  it "switches from verifying to paid by itself" do
    enable_stripe
    reservation = create(:reservation)
    payment = create(:payment, reservation: reservation)
    stub_session(payment, paid_session(payment))
    sign_in reservation.user

    visit reservation_payment_path(reservation)
    expect(page).to have_css("h1", text: "Platbu overujeme")

    ConfirmPaymentJob.perform_now(payment.provider_payment_id)
    expect(page).to have_css("h1", text: "Zaplatené", wait: 10)

    click_link "Moje rezervácie", match: :first
    expect(page).to have_text("Zaplatená")
    expect(page).to have_no_button("Zaplatiť")
  end
end
