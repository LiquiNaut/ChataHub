require "rails_helper"

RSpec.describe "Reservations", type: :request do
  let!(:cabin) { create(:cabin, price_per_person_night_cents: 250) }
  let(:user) { create(:user) }

  def stay_params(from, to)
    { reservation: { check_in: Date.current + from, check_out: Date.current + to } }
  end

  it "redirects a signed-out visitor to the login page" do
    get reservations_path

    expect(response).to redirect_to(new_user_session_path)
  end

  describe "list" do
    before { sign_in user }

    it "shows the user's own reservations only" do
      create(:reservation, user: user, cabin: cabin, check_in: Date.new(2027, 5, 3), check_out: Date.new(2027, 5, 5))
      create(:reservation, cabin: cabin, check_in: Date.new(2027, 6, 7), check_out: Date.new(2027, 6, 9))

      travel_to(Date.new(2027, 4, 1)) { get reservations_path }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("3. – 5. 5. 2027", "5,00 €", "Potvrdená", "Zrušiť rezerváciu?")
      expect(response.body).not_to include("7. – 9. 6. 2027")
    end

    it "groups cancelled stays below the active ones" do
      create(:reservation, user: user, cabin: cabin, check_in: Date.new(2027, 5, 3), check_out: Date.new(2027, 5, 5),
                           status: :cancelled)
      create(:reservation, user: user, cabin: cabin, check_in: Date.new(2027, 6, 7), check_out: Date.new(2027, 6, 9))

      travel_to(Date.new(2027, 4, 1)) { get reservations_path }

      body = response.body
      expect(body.index("7. – 9. 6. 2027")).to be < body.index("Zrušené")
      expect(body.index("Zrušené")).to be < body.index("3. – 5. 5. 2027")
    end

    it "labels cancelled stays as free of charge" do
      create(:reservation, user: user, cabin: cabin, status: :cancelled)

      get reservations_path

      expect(response.body).to include("Zrušená", "bez poplatku")
    end

    it "counts everyone who is going, for more stays at once" do
      companions = create_list(:user, 2)
      [ 3, 10 ].each do |from|
        create(:reservation, user: user, cabin: cabin, companions: companions,
                             check_in: Date.current + from, check_out: Date.current + from + 2)
      end

      get reservations_path

      expect(response.body).to include("3 osoby", "15,00 €")
    end

    it "shows the note, escaped" do
      create(:reservation, user: user, cabin: cabin, note: "Ideme aj s deťmi <3")

      get reservations_path

      expect(response.body).to include("Ideme aj s deťmi &lt;3")
    end

    it "shows an empty state" do
      get reservations_path

      expect(response.body).to include("Zatiaľ nemáš žiadnu rezerváciu")
    end
  end

  describe "booking" do
    before { sign_in user }

    it "shows the form" do
      get new_reservation_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("reservation[check_in]", "2,50 €")
    end

    it "prefills the dates picked in the calendar" do
      get new_reservation_path(check_in: "2027-03-01", check_out: "2027-03-04")

      expect(response.body).to include('value="2027-03-01"', 'value="2027-03-04"')
    end

    it "creates a confirmed reservation in the current cabin" do
      expect { post reservations_path, params: stay_params(3, 5) }.to change(user.reservations, :count).by(1)

      reservation = user.reservations.last
      expect(reservation).to be_confirmed
      expect(reservation.cabin).to eq(cabin)
      expect(reservation.total_cents).to eq(500)
      expect(response).to redirect_to(reservations_path)
      expect(flash[:notice]).to eq("Rezervácia je potvrdená.")
    end

    it "offers other users as companions, except admins" do
      create(:user, name: "Jana Nováková")
      create(:user, :owner, name: "Peter Novák")
      create(:user, :admin, name: "Správca Systému")

      get new_reservation_path

      expect(response.body).to include("Jana Nováková", "Peter Novák", "Ďalší hostia", "Poznámka")
      expect(response.body).not_to include("Správca Systému")
      expect(response.body).not_to include(%(value="#{user.id}"))
    end

    it "books with companions, guests and a note" do
      jana = create(:user)
      params = stay_params(3, 5)
      params[:reservation].merge!(companion_ids: [ "", jana.id ], extra_guests_count: 2, note: "Ideme aj s deťmi")

      post reservations_path, params: params

      reservation = user.reservations.last
      expect(reservation.companions).to eq([ jana ])
      expect(reservation).to have_attributes(extra_guests_count: 2, note: "Ideme aj s deťmi", total_cents: 2000)
    end

    it "keeps the choices when the booking fails" do
      jana = create(:user)
      params = stay_params(-2, 1)
      params[:reservation].merge!(companion_ids: [ jana.id ], extra_guests_count: 2, note: "Ideme aj s deťmi")

      post reservations_path, params: params

      expect(response).to have_http_status(:unprocessable_content)
      page = Capybara.string(response.body)
      expect(page).to have_field("reservation[companion_ids][]", with: jana.id.to_s, checked: true)
      expect(page).to have_field("reservation[extra_guests_count]", with: "2")
      expect(page).to have_field("reservation[note]", with: "Ideme aj s deťmi")
      expect(page).to have_css("[data-stay-price-target=total]", text: "30,00 €")
    end

    it "explains a guest count out of range" do
      params = stay_params(3, 5)
      params[:reservation][:extra_guests_count] = 21

      expect { post reservations_path, params: params }.not_to change(Reservation, :count)
      expect(response.body).to include("Ďalší hostia musia byť celé číslo od 0 do 20")
    end

    it "ignores a price and owner sent from the form" do
      other = create(:user)
      post reservations_path, params: { reservation: { check_in: Date.current + 3, check_out: Date.current + 5,
                                                       total_cents: 1, user_id: other.id, status: "cancelled" } }

      reservation = Reservation.last
      expect(reservation.user).to eq(user)
      expect(reservation.total_cents).to eq(500)
      expect(reservation).to be_confirmed
    end

    it "explains when the dates are taken" do
      create(:reservation, cabin: cabin, check_in: Date.current + 3, check_out: Date.current + 6)

      expect { post reservations_path, params: stay_params(4, 7) }.not_to change(Reservation, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Termín je už obsadený")
    end

    it "rejects dates in the past" do
      post reservations_path, params: stay_params(-2, 1)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("nemôže byť v minulosti")
    end

    it "rejects a missing check-out" do
      post reservations_path, params: { reservation: { check_in: Date.current + 3 } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "cancelling" do
    let!(:reservation) { create(:reservation, user: user, cabin: cabin, check_in: Date.current + 3, check_out: Date.current + 5) }

    it "lets the booker cancel and frees the dates" do
      sign_in user

      patch cancel_reservation_path(reservation)

      expect(reservation.reload).to be_cancelled
      expect(response).to redirect_to(reservations_path)
      expect(flash[:notice]).to eq("Rezervácia je zrušená.")
      expect(build(:reservation, cabin: cabin, check_in: reservation.check_in, check_out: reservation.check_out)).to be_valid
    end

    it "is idempotent" do
      sign_in user
      reservation.cancel!

      patch cancel_reservation_path(reservation)

      expect(reservation.reload).to be_cancelled
      expect(response).to redirect_to(reservations_path)
    end

    it "forbids another member" do
      sign_in create(:user)

      patch cancel_reservation_path(reservation)

      expect(reservation.reload).to be_confirmed
      expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
    end

    it "lets an owner cancel someone else's reservation" do
      sign_in create(:user, :owner)

      patch cancel_reservation_path(reservation)

      expect(reservation.reload).to be_cancelled
    end

    it "forbids cancelling after the check-in day" do
      sign_in user

      travel_to(Date.current + 4) { patch cancel_reservation_path(reservation) }

      expect(reservation.reload).to be_confirmed
    end
  end

  describe "marking a no-show" do
    let!(:reservation) { create(:reservation, user: user, cabin: cabin, check_in: Date.current + 3, check_out: Date.current + 5) }

    it "lets the booker mark a no-show after the check-in day" do
      sign_in user

      travel_to(Date.current + 4) do
        get reservations_path
        expect(response.body).to include("Neprišiel si na pobyt?")

        patch no_show_reservation_path(reservation)
      end

      expect(reservation.reload).to be_no_show
      expect(response).to redirect_to(reservations_path)
      expect(flash[:notice]).to eq("Rezervácia je označená ako „neprišiel som“ – bez poplatku.")
    end

    it "is not offered before check-in" do
      sign_in user

      get reservations_path
      patch no_show_reservation_path(reservation)

      expect(response.body).not_to include("Neprišiel si na pobyt?")
      expect(reservation.reload).to be_confirmed
    end

    it "forbids an owner" do
      sign_in create(:user, :owner)

      travel_to(Date.current + 4) { patch no_show_reservation_path(reservation) }

      expect(reservation.reload).to be_confirmed
      expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
    end
  end
end
