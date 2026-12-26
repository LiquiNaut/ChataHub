require "rails_helper"

RSpec.describe "Error pages", :error_pages, type: :request do
  let(:files) { Rails.public_path.glob("4*.html") + %w[500.html offline.html].map { |name| Rails.public_path.join(name) } }

  def expect_page(status, title)
    expect(response).to have_http_status(status)
    expect(response.parsed_body.at_css("h1").text).to eq(title)
  end

  let(:user) { create(:user) }

  before { sign_in user }

  it "explains a missing page and a missing stay" do
    [ "/neexistuje", "/reservations/999999" ].each do |path|
      sign_in user
      get path
      expect_page(:not_found, "Túto stránku sme nenašli")
    end
  end

  it "explains broken params" do
    post reservations_path

    expect_page(:bad_request, "Tejto požiadavke nerozumieme")
  end

  it "explains an expired form" do
    allow_any_instance_of(ReservationsController).to receive(:protect_against_forgery?).and_return(true)
    post reservations_path, params: { reservation: { note: "x" } }

    expect_page(:unprocessable_content, "Formulár už neplatí")
  end

  it "explains a crash and points to the reservations" do
    allow(CalendarMonth).to receive(:new).and_raise("Kalendár spadol")
    create(:cabin)
    get root_path

    expect_page(:internal_server_error, "Niečo sa pokazilo")
    expect(response.body).to include("Moje rezervácie")
    expect(response.body).not_to include("Kalendár spadol")
  end

  it "explains an old browser" do
    get root_path, headers: { "User-Agent" => "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/80.0.3987.0 Safari/537.36" }

    expect_page(:not_acceptable, "Prehliadač je príliš starý")
  end

  it "keeps every page Slovak, alike and independent of the app" do
    pages = files.map { |file| Nokogiri::HTML5(file.read) }

    expect(pages.size).to eq(6)
    expect(pages.map { |page| page.at_css("html")["lang"] }).to all(eq("sk"))
    expect(pages.map { |page| page.at_css("style").text }.uniq.size).to eq(1)
    expect(pages.flat_map { |page| page.css("[src], link").to_a }).to be_empty
  end
end
