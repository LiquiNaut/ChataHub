require "rails_helper"

RSpec.describe StayMailer do
  let(:booker) { create(:user, name: "Jana Nováková") }
  let(:companion) { create(:user, name: "Peter Novák") }
  let(:note) { "Vezmem gril & uhlie" }
  let(:stay) do
    create(:reservation, user: booker, companions: [ companion ], extra_guests_count: 2, note: note,
                         check_in: Date.new(2027, 5, 3), check_out: Date.new(2027, 5, 5))
  end

  def bodies(mail)
    [ Nokogiri::HTML(mail.html_part.decoded.force_encoding("UTF-8")).text, mail.text_part.decoded.force_encoding("UTF-8") ]
  end

  it "tells a companion who takes them, when and with whom" do
    mail = described_class.added(stay, companion)

    expect(mail).to have_attributes(to: [ companion.email ], subject: "Ideš na chatu 3. – 5. 5. 2027")
    expect(bodies(mail)).to all(include("Ahoj Peter Novák", "Jana Nováková ťa pridáva", "Jana Nováková, Peter Novák a 2 hostia", note))
    expect(mail.text_part.decoded).to include("/reservations/#{stay.id}")
  end

  it "says who cancelled, money only to the booker" do
    owner = create(:user, :owner, name: "Majka Majiteľka")

    expect(bodies(described_class.cancelled(stay, companion, owner)))
      .to all(include("Majka Majiteľka", "3. – 5. 5. 2027").and(satisfy { |body| body.exclude?("neplatí") && body.exclude?("nevracajú") }))
    expect(bodies(described_class.cancelled(stay, booker, owner))).to all(include("Za zrušený pobyt sa nič neplatí."))

    create(:payment, :paid, reservation: stay)
    expect(bodies(described_class.cancelled(stay.reload, booker, owner))).to all(include("peniaze sa podľa pravidiel chaty nevracajú"))
  end

  it "reminds of a stay, cancelling only to the booker" do
    expect(described_class.upcoming(stay, booker).subject).to eq("Blíži sa pobyt na chate 3. – 5. 5. 2027")
    expect(bodies(described_class.upcoming(stay, booker))).to all(include(note, "zruš rezerváciu"))
    expect(bodies(described_class.upcoming(stay, companion))).to all(satisfy { |body| body.exclude?("zruš rezerváciu") })
  end
end
