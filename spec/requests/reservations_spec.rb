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

    it "shows the payment state of each stay" do
      enable_stripe
      stays = [ 2, 5, 8 ].map do |from|
        create(:reservation, user: user, cabin: cabin, check_in: Date.current + from, check_out: Date.current + from + 1)
      end
      create(:payment, :paid, reservation: stays.last)

      travel_to(stays.first.due_on + 1) { get reservations_path }

      expect(response.body).to include("Po splatnosti", "Nezaplatená", "Zaplatená")
    end

    it "keeps a cancelled stay paid, with its amount" do
      stay = create(:reservation, user: user, cabin: cabin)
      create(:payment, :paid, reservation: stay)
      stay.cancel!

      get reservations_path

      expect(response.body).to include("Zrušená", "Zaplatená", "5,00 €")
      expect(response.body).not_to include("bez poplatku", "Nezaplatená")
    end

    it "shows no debt for a cancelled stay or a no-show" do
      create(:reservation, user: user, cabin: cabin, status: :cancelled)
      create(:reservation, user: user, cabin: cabin, status: :no_show)

      get reservations_path

      expect(response.body).not_to include("Nezaplatená", "Splatné do")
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

  describe "detail" do
    let(:jana) { create(:user, name: "Jana Nováková") }
    let(:companion) { create(:user, name: "Eva Kováčová") }
    let!(:reservation) do
      create(:reservation, user: jana, cabin: cabin, companions: [ companion ], extra_guests_count: 2, note: "Berieme psa",
                           check_in: Date.current + 3, check_out: Date.current + 5)
    end

    it "shows who is going and the note to everyone" do
      sign_in user

      get reservation_path(reservation), headers: { "Turbo-Frame" => "stay" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="stay"', "Jana Nováková", "Eva Kováčová", "+ 2 hostia", "Kto ide (4)", "Berieme psa")
      expect(response.body).not_to include("Zrušiť rezerváciu?")
    end

    it "shows the payment only to the booker, owners and admins" do
      enable_stripe
      [ jana, create(:user, :owner), create(:user, :admin) ].each do |allowed|
        sign_in allowed
        get reservation_path(reservation)
        expect(response.body).to include("Nezaplatená", "Splatné do")
      end

      [ companion, user ].each do |other|
        sign_in other
        get reservation_path(reservation)
        expect(response.body).not_to include("Nezaplatená", "Splatné do")
      end
    end

    it "leaves out empty sections" do
      alone = create(:reservation, user: jana, cabin: cabin, check_in: Date.current + 8, check_out: Date.current + 9)
      sign_in user

      get reservation_path(alone)

      expect(response.body).not_to include("Kto ide (", "Poznámka")
    end

    it "offers cancelling to the booker and owners" do
      [ jana, create(:user, :owner) ].each do |allowed|
        sign_in allowed
        get reservation_path(reservation)
        expect(response.body).to include("Zrušiť rezerváciu?")
      end
    end

    it "returns to the page the action came from" do
      sign_in jana

      patch cancel_reservation_path(reservation), headers: { "Referer" => calendar_url(month: "2027-01") }

      expect(response).to redirect_to(calendar_url(month: "2027-01"))
    end
  end

  describe "blocking dates" do
    let(:owner) { create(:user, :owner, name: "Peter Novák") }

    def block_params(from, to)
      stay_params(from, to).deep_merge(reservation: { kind: "block", note: "Oprava strechy" })
    end

    it "is offered to owners only" do
      sign_in user
      get new_reservation_path
      expect(response.body).not_to include("Blokovať termín")

      sign_in owner
      get new_reservation_path
      expect(response.body).to include("Blokovať termín")
    end

    it "lets an owner block dates and returns to the calendar" do
      sign_in owner

      post reservations_path, params: block_params(3, 5)

      expect(owner.reservations.last).to have_attributes(kind: "block", total_cents: 0, note: "Oprava strechy")
      expect(response).to redirect_to(calendar_path(month: (Date.current + 3).strftime("%Y-%m")))
      expect(flash[:notice]).to eq("Termín je zablokovaný.")
    end

    it "forbids a member with a forged request" do
      sign_in user

      expect { post reservations_path, params: block_params(3, 5) }.not_to change(Reservation, :count)
      expect(flash[:alert]).to eq("Na toto nemáš oprávnenie.")
    end

    it "keeps the choice when the dates are taken" do
      create(:reservation, cabin: cabin, check_in: Date.current + 4, check_out: Date.current + 6)
      sign_in owner

      post reservations_path, params: block_params(3, 5)

      page = Capybara.string(response.body)
      expect(page).to have_text("Termín je už obsadený")
      expect(page).to have_field("reservation[kind]", with: "block", checked: true)
    end

    it "shows the reason to everyone, cancelling to owners" do
      block = create(:reservation, :block, user: owner, cabin: cabin, note: "Oprava strechy")

      sign_in user
      get reservation_path(block)
      expect(response.body).to include("Nedostupné", "Dôvod", "Oprava strechy")
      expect(response.body).not_to include("Zrušiť blokovanie", "Kto ide (")

      sign_in create(:user, :owner)
      get reservation_path(block)
      expect(response.body).to include("Zrušiť blokovanie")

      patch cancel_reservation_path(block), headers: { "Referer" => reservation_url(block) }
      expect(flash[:notice]).to eq("Blokovanie je zrušené.")
      follow_redirect!
      expect(response).to have_http_status(:ok)
    end

    it "stays out of the owner's own reservations" do
      create(:reservation, :block, user: owner, cabin: cabin)
      sign_in owner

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

    it "shows no zero price before the dates are picked" do
      get new_reservation_path

      expect(Capybara.string(response.body)).to have_css("[data-stay-price-target=sum][hidden]", visible: :all)
      expect(response.body).to include("za osobu a noc")
    end

    it "takes the dates from the calendar in the panel" do
      get new_reservation_path, headers: { "Turbo-Frame" => "booking" }
      expect(response.body).to include("reservation[check_in]")
      expect(response.body).not_to include('type="date"')

      post reservations_path, params: stay_params(-2, 1), headers: { "Turbo-Frame" => "booking" }
      expect(response.body).to include("Príchod nemôže byť v minulosti")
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

    it "keeps the notice when booked from the panel beside the calendar" do
      frame = { "Turbo-Frame" => "booking" }
      post reservations_path, params: stay_params(3, 5), headers: frame
      get reservations_path, headers: frame
      get reservations_path

      expect(response.body).to include("Rezervácia je potvrdená.")
      get reservations_path
      expect(response.body).not_to include("Rezervácia je potvrdená.")
    end

    it "warns over the cabin capacity but still books" do
      cabin.update!(capacity: 2)
      warning = "[data-stay-price-target=warning]"

      get new_reservation_path
      expect(Capybara.string(response.body)).to have_css("#{warning}[hidden]", visible: :all)

      params = stay_params(3, 5)
      params[:reservation][:extra_guests_count] = 2
      expect { post reservations_path, params: params }.to change(Reservation, :count).by(1)

      post reservations_path, params: params
      expect(Capybara.string(response.body)).to have_css(warning, text: "kapacitu 2")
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

  describe "with an overdue payment" do
    let(:owner) { create(:user, :owner) }

    before do
      enable_stripe
      [ user, owner ].each_with_index do |booker, i|
        create(:reservation, user: booker, cabin: cabin, check_in: Date.current + i, check_out: Date.current + i + 1)
      end
      travel_to(Date.current + 20)
    end

    it "explains what to pay instead of the form" do
      sign_in user

      [ calendar_path, new_reservation_path ].each do |path|
        get path
        expect(response.body).to include("Najprv zaplať pobyt po splatnosti", "2,50 €", "Zaplatiť")
      end
      expect(response.body).not_to include("reservation[check_in]")

      get new_reservation_path, headers: { "Turbo-Frame" => "booking" }
      expect(response.body).to include("Rezervovať môžeš po zaplatení")
      expect(response.body).not_to include("reservation[check_in]")
    end

    it "refuses a forged request" do
      sign_in user

      expect { post reservations_path, params: stay_params(3, 5) }.not_to change(Reservation, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Najprv zaplať pobyt po splatnosti")
    end

    it "lets an owner block dates, not book" do
      sign_in owner
      get new_reservation_path
      page = Capybara.string(response.body)
      expect(page).to have_css("input[name='reservation[kind]'][value=stay][disabled]", visible: :all)
      expect(page).to have_css("input[name='reservation[kind]'][value=block][checked]", visible: :all)

      expect { post reservations_path, params: stay_params(3, 5) }.not_to change(Reservation, :count)
      expect { post reservations_path, params: stay_params(3, 5).deep_merge(reservation: { kind: "block" }) }
        .to change(Reservation.block, :count).by(1)
    end

    it "books again right after paying" do
      create(:payment, :paid, reservation: user.reservations.first)
      sign_in user

      get calendar_path
      expect(response.body).not_to include("po splatnosti")
      expect { post reservations_path, params: stay_params(3, 5) }.to change(user.reservations, :count).by(1)
    end
  end

  describe "telling companions" do
    before { sign_in user }

    def book(**attributes)
      post reservations_path, params: { reservation: { check_in: Date.current + 3, check_out: Date.current + 5, **attributes } }
    end

    it "writes to each of them after a booking" do
      ids = create_list(:user, 2).map(&:id)

      expect { book(companion_ids: ids) }.to have_enqueued_mail(StayMailer, :added).twice
    end

    it "writes to nobody when the booking fails or has no companions" do
      expect { book }.not_to have_enqueued_mail
      expect { book(companion_ids: [ create(:user).id ]) }.not_to have_enqueued_mail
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

      expect { patch cancel_reservation_path(reservation) }.to have_enqueued_mail(StayMailer, :cancelled).once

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

  describe "weather in the detail" do
    let(:reservation) { create(:reservation, check_in: Date.current + 1, check_out: Date.current + 3) }

    before { sign_in reservation.user }

    it "shows the forecast with its source" do
      create(:weather_day, date: Date.current + 1, code: 73)
      get reservation_path(reservation)

      expect(response.body).to include("Počasie na chate", "Sneženie", "6°", "0°", "70 %", "https://open-meteo.com/")
    end

    it "shows nothing without a forecast" do
      get reservation_path(reservation)

      expect(response.body).not_to include("Počasie na chate")
    end
  end
end
