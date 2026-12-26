require "rails_helper"

RSpec.describe "Payments", type: :request do
  let!(:cabin) { create(:cabin, price_per_person_night_cents: 250) }
  let(:user) { create(:user) }
  let!(:reservation) { create(:reservation, user: user, cabin: cabin) }

  before { sign_in user }

  it "is not offered without a Stripe key" do
    get reservations_path
    expect(response.body).not_to include("Zaplatiť")
    expect(response.body).not_to match(/splatn|Nezaplatená/i)
    get new_reservation_path
    expect(response.body).not_to include("Zaplatiť treba")

    post reservation_payment_path(reservation)
    expect(response).to redirect_to(reservations_path)
    expect(flash[:alert]).to eq("Cez aplikáciu sa teraz neplatí.")
    get new_reservation_payment_path(reservation)
    expect(response).to redirect_to(reservations_path)
  end

  context "with a Stripe key" do
    before { enable_stripe }

    it "sends the booker to the payment page" do
      stub_request(:post, StripeHelpers::SESSIONS_URL).to_return(stripe_session)

      post reservation_payment_path(reservation)

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("https://checkout.stripe.com/c/pay/cs_test_1")
    end

    it "offers paying in the list and in the detail, to the booker only" do
      get reservations_path
      expect(response.body).to include("Zaplatiť")
      get reservation_path(reservation)
      expect(response.body).to include("Zaplatiť")

      [ create(:user), create(:user, :owner), create(:user, :admin) ].each do |other|
        sign_in other
        get reservation_path(reservation)
        expect(response.body).not_to include("Zaplatiť")
      end
    end

    it "refuses someone else's, cancelled and paid stays" do
      cancelled = create(:reservation, user: user, cabin: cabin, status: :cancelled)
      paid = create(:payment, :paid, reservation: create(:reservation, user: user, cabin: cabin, check_in: Date.current + 20))
      foreign = create(:reservation, cabin: cabin, check_in: Date.current + 30)

      [ cancelled, paid.reservation, foreign ].each do |stay|
        post reservation_payment_path(stay)
        expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
      end
      expect(a_request(:any, /stripe/)).not_to have_been_made
    end

    it "explains an outage and keeps the reservation" do
      stub_request(:post, StripeHelpers::SESSIONS_URL).to_timeout

      post reservation_payment_path(reservation)

      expect(response).to redirect_to(reservations_path)
      expect(flash[:alert]).to include("Platobná brána neodpovedá")
      expect(reservation.reload).to be_confirmed
    end

    it "offers paying right after booking" do
      post reservations_path, params: { reservation: { check_in: Date.current + 15, check_out: Date.current + 17 } }
      expect(response).to redirect_to(new_reservation_payment_path(user.reservations.last))

      follow_redirect!
      expect(response.body).to include("Rezervácia je potvrdená", "Zaplatiť teraz", "Zaplatiť neskôr", "5,00 €")
    end
  end

  describe "link from a reminder" do
    before { enable_stripe }

    it "asks to pay a past stay, or says it is paid already" do
      travel_to(reservation.check_out + 1) { get new_reservation_payment_path(reservation) }
      expect(response.body).to include("Zaplatiť pobyt", "Splatné do")
      expect(response.body).not_to include("Rezervácia je potvrdená")

      create(:payment, :paid, reservation: reservation)
      get new_reservation_payment_path(reservation)
      expect(response).to redirect_to(reservation_payment_path(reservation))
    end
  end

  describe "return page" do
    let(:payment) { create(:payment, reservation: reservation) }

    before { enable_stripe }

    it "is verifying once Stripe says the page was completed" do
      stub_session(payment, paid_session(payment))

      expect { get reservation_payment_path(reservation) }.to have_enqueued_job(ConfirmPaymentJob).with(payment.provider_payment_id)

      expect(response.body).to include("Platbu overujeme")
      expect(response.body).not_to include("Ďakujeme")
      expect(payment.reload).to be_verifying

      get reservations_path
      expect(response.body).to include("Overujeme platbu", "Zaplatené peniaze sa nevracajú.")
      expect(response.body).not_to include("Nezaplatená", ">Zaplatiť<", "Splatné do")
    end

    it "changes nothing when opened by hand without paying" do
      stub_session(payment, stripe_session(id: payment.provider_payment_id))

      get reservation_payment_path(reservation)

      expect(response).to redirect_to(reservations_path)
      expect(payment.reload).to be_pending
    end

    it "thanks once paid" do
      create(:payment, :paid, reservation: reservation)

      get reservation_payment_path(reservation)

      expect(response.body).to include("Ďakujeme")
    end

    it "does not worry the booker when Stripe is down" do
      stub_request(:get, /#{payment.provider_payment_id}/).to_timeout

      get reservation_payment_path(reservation)

      expect(response).to redirect_to(reservations_path)
      expect(flash[:notice]).to include("Stav platby")
    end

    it "is hidden from others and empty without a payment" do
      get reservation_payment_path(reservation)
      expect(response).to redirect_to(reservations_path)

      sign_in create(:user, :admin)
      get reservation_payment_path(reservation)
      expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
    end
  end
end
