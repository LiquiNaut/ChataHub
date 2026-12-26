require "rails_helper"

RSpec.describe "Calendar feed", type: :request do
  let!(:cabin) { create(:cabin) }
  let(:user) { create(:user).tap(&:reset_calendar_token!) }
  let(:check_in) { Date.current + 10 }

  def events
    get calendar_feed_path(format: :ics, token: user.calendar_token)
    expect(response).to have_http_status(:ok)
    Icalendar::Calendar.parse(response.body).sole.events
  end

  it "has a stay as a whole-day event without the departure day" do
    peter = create(:user, name: "Peter Malý")
    stay = create(:reservation, cabin:, user: create(:user, name: "Jana Nováková"), companions: [ peter ],
                                extra_guests_count: 2, note: "Kľúč je pod rohožkou", check_in:, check_out: check_in + 3)

    event = events.sole

    expect(response.media_type).to eq("text/calendar")
    expect(event.dtstart).to eq(check_in)
    expect(event.dtend).to eq(check_in + 3)
    expect(response.body).to include("DTSTART;VALUE=DATE:#{check_in.strftime("%Y%m%d")}")
    expect(event.summary).to eq("Chata: Jana Nováková")
    expect(event.description).to eq("Idú: Jana Nováková, Peter Malý, 2 hostia")
    expect(event.url.to_s).to eq(reservation_url(stay))
    expect(response.body).not_to include("rohožkou")
  end

  it "has blocks" do
    create(:reservation, :block, cabin:, check_in:, check_out: check_in + 2)

    expect(events.sole.summary).to eq("Chata: nedostupná")
  end

  it "keeps the event id and drops a cancelled stay" do
    stay = create(:reservation, cabin:, check_in:)
    expect(events.sole.uid).to eq(events.sole.uid)

    stay.cancel!

    expect(events).to be_empty
  end

  it "works for calendar apps with an old browser name" do
    create(:reservation, cabin:, check_in:)
    get calendar_feed_path(format: :ics, token: user.calendar_token),
        headers: { "User-Agent" => "Mozilla/4.0 (compatible; MSIE 7.0; Windows NT 10.0; ms-office)" }

    expect(response).to have_http_status(:ok)
  end

  it "is not found without a valid token" do
    create(:user)

    [ nil, "", "wrong", "a" * 36, "#{"a" * 35}\0", { a: 1 } ].each do |token|
      get calendar_feed_path(format: :ics), params: { token: }
      expect(response).to have_http_status(:not_found)
    end
  end

  it "keeps the token out of the log" do
    get calendar_feed_path(format: :ics, token: user.calendar_token)

    expect(request.filtered_path).to eq("/calendar_feed.ics?token=[FILTERED]")
  end

  describe "the address" do
    it "is made on request and replaced by a new one" do
      user = create(:user)
      sign_in user
      get calendar_token_path
      expect(response.body).to include("Vytvoriť adresu")

      post calendar_token_path
      old_token = user.reload.calendar_token
      follow_redirect!
      expect(response.body).to include(calendar_feed_url(format: :ics, token: old_token), "webcal://")

      post calendar_token_path
      get calendar_feed_path(format: :ics, token: old_token)
      expect(response).to have_http_status(:not_found)
      get calendar_feed_path(format: :ics, token: user.reload.calendar_token)
      expect(response).to have_http_status(:ok)
    end

    it "never gets into the profile page, which is saved offline" do
      sign_in user
      get profile_path

      expect(response.body).not_to include(user.calendar_token)
      expect(response.parsed_body.at_css("turbo-frame#calendar-token")).to have_attributes(attributes: include("loading", "src"))
    end

    it "needs a signed-in user" do
      [ -> { get calendar_token_path }, -> { post calendar_token_path } ].each do |request|
        request.call
        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
