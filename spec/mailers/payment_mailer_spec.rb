require "rails_helper"

RSpec.describe PaymentMailer do
  it "tells the booker what was paid" do
    reservation = create(:reservation, check_in: Date.new(2027, 5, 3), check_out: Date.new(2027, 5, 5))
    mail = described_class.paid(create(:payment, :paid, reservation: reservation))

    expect(mail.to).to eq([ reservation.user.email ])
    expect(mail.subject).to eq("Pobyt na chate je zaplatený")
    [ mail.html_part, mail.text_part ].each do |part|
      expect(part.decoded.force_encoding("UTF-8")).to include("5,00 €", "3. – 5. 5. 2027")
    end
  end
end
