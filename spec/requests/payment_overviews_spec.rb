require "rails_helper"

RSpec.describe "Payment overview", type: :request do
  let(:cabin) { create(:cabin) }
  let(:owner) { create(:user, :owner) }
  let(:page) { response.parsed_body.at_css("main aside + section") }
  let(:rows) { page.css("li").map { |row| row.text.squish } }

  # Past dates are invalid on create
  def save_past(stay)
    stay.valid?
    stay.save!(validate: false)
    stay
  end

  # Two nights of one person, 5 €
  def past_stay(name, days_ago:, **)
    check_out = Date.current - days_ago
    save_past build(:reservation, cabin:, user: create(:user, name:), check_in: check_out - 2, check_out:, **)
  end

  before { travel_to Time.zone.local(2027, 6, 15, 12) }

  it "is forbidden for members" do
    sign_in create(:user)

    get payment_overview_path

    expect(response).to redirect_to(root_path)
  end

  it "sends a guest to the login page" do
    get payment_overview_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "is linked from the profile only for owners and admins" do
    [ owner, create(:user, :admin) ].each do |user|
      sign_in user
      get profile_path
      expect(response.body).to include(%(href="#{payment_overview_path}"))
    end

    sign_in create(:user)
    get profile_path
    expect(response.body).not_to include(%(href="#{payment_overview_path}"))
  end

  it "says that payments are off instead of all paid" do
    past_stay("Nová Nora", days_ago: 20)
    sign_in owner

    get payment_overview_path

    expect(rows).to be_empty
    expect(page.text).to include("Platenie cez aplikáciu je vypnuté")
    expect(page.text).not_to include("Všetko je zaplatené")
  end

  describe "unpaid stays" do
    before { enable_stripe }

    it "lists them with the overdue ones first and sums them up" do
      past_stay("Nová Nora", days_ago: 2)
      past_stay("Dlžný Dušan", days_ago: 20, extra_guests_count: 1)
      sign_in owner

      get payment_overview_path

      expect(rows.size).to eq(2)
      expect(rows.first).to include("Dlžný Dušan", "24. – 26. 5. 2027", "10,00 €", "2. 6. 2027", "Po splatnosti")
      expect(rows.last).to include("Nová Nora", "5,00 €", "20. 6. 2027", "Nezaplatená")
      expect(page.at_css("#unpaid-total").text).to include("15,00 €")
    end

    it "leaves out stays that owe nothing yet or at all" do
      create(:reservation, cabin:, user: create(:user, name: "Budúci Boris"))
      save_past build(:reservation, cabin:, user: create(:user, name: "Práve Tu"), check_in: Date.yesterday, check_out: Date.tomorrow)
      past_stay("Zrušená Zuzana", days_ago: 5, status: :cancelled)
      past_stay("Neprišiel Noro", days_ago: 10, status: :no_show)
      create(:payment, :paid, reservation: past_stay("Platil Peter", days_ago: 15))
      sign_in owner

      get payment_overview_path

      expect(rows).to be_empty
      expect(page.text).to include("Všetko je zaplatené")
    end

    it "shows a stay with an unfinished check apart from the debts" do
      create(:payment, reservation: past_stay("Čaká Cyril", days_ago: 20), status: :verifying)
      sign_in owner

      get payment_overview_path

      expect(page.at_css("[aria-labelledby=verifying-title]").text).to include("Čaká Cyril", "5,00 €")
      expect(page.at_css("[aria-labelledby=unpaid-title]").text).to include("Všetko je zaplatené")
    end

    it "offers nobody a way to change a payment" do
      past_stay("Dlžný Dušan", days_ago: 20)
      sign_in create(:user, :admin)

      get payment_overview_path

      expect(page.css("form, button")).to be_empty
    end
  end

  it "hides the year picker while there is only one year" do
    sign_in owner

    get payment_overview_path

    expect(page.at_css("#received-total").text).to include("V roku 2027", "0,00 €")
    expect(page.css("nav")).to be_empty
  end

  describe "received payments" do
    def paid(stay, at)
      create(:payment, :paid, reservation: stay, paid_at: at)
    end

    let(:received) { page.at_css("#received-total").text }

    before do
      # Still 2026 in UTC
      paid(past_stay("Silvester", days_ago: 170), Time.zone.local(2027, 1, 1, 0, 30))
      paid(past_stay("Zrušená", days_ago: 100, status: :cancelled), Time.zone.local(2027, 3, 1))
      paid(past_stay("Vlani", days_ago: 200, extra_guests_count: 3), Time.zone.local(2026, 12, 1))
      create(:payment, reservation: past_stay("Čaká", days_ago: 50))
      sign_in owner
    end

    it "sums the current year by the time of payment" do
      get payment_overview_path

      expect(received).to include("10,00 €")
      expect(page.at_css("nav [aria-current]").text.strip).to eq("2027")
    end

    it "switches to another year" do
      get payment_overview_path(year: 2026)

      expect(received).to include("20,00 €")
      expect(page.css("nav a").map { |link| link.text.strip }).to eq(%w[2027 2026])
    end

    it "falls back to the current year for an unknown one" do
      [ "1999", "abc", { "x" => "1" } ].each do |year|
        get payment_overview_path, params: { year: }
        expect(response.parsed_body.at_css("#received-total").text).to include("10,00 €")
      end
    end
  end
end
