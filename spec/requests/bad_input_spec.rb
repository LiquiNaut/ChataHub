require "rails_helper"

RSpec.describe "Bad input", type: :request do
  let!(:cabin) { create(:cabin) }
  let(:dates) { { check_in: Date.current + 5, check_out: Date.current + 7 } }

  it "refuses a null byte without recording an error" do
    sign_in create(:user)
    post reservations_path, params: { reservation: { **dates, note: "a\0b" } }
    expect(response).to have_http_status(:bad_request)

    sign_out :user
    post user_session_path, params: { user: { email: "a\0@example.com", password: "x" } }
    expect(response).to have_http_status(:bad_request)

    expect(Reservation.count + SolidErrors::Error.count).to eq(0)
  end

  it "keeps a literal %00 in a note" do
    sign_in create(:user)
    post reservations_path, params: { reservation: { **dates, note: "zľava 100%00" } }

    expect(Reservation.sole.note).to eq("zľava 100%00")
  end

  it "explains a date out of range" do
    sign_in create(:user)
    post reservations_path, params: { reservation: { **dates, check_out: "99999999-01-01" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("môže byť najviac 30 nocí po príchode")
  end
end
