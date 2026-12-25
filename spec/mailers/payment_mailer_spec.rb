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

  it "says what to pay, until when and where" do
    reservation = create(:reservation, check_in: Date.new(2027, 5, 3), check_out: Date.new(2027, 5, 5))
    { due: "treba zaplatiť", overdue: "nedá sa vytvoriť nová rezervácia" }.each do |email, text|
      mail = described_class.public_send(email, reservation)

      expect(mail.to).to eq([ reservation.user.email ])
      [ mail.html_part, mail.text_part ].each do |part|
        expect(part.decoded.force_encoding("UTF-8"))
          .to include(text, "5,00 €", "3. – 5. 5. 2027", "12. 5. 2027", "/reservations/#{reservation.id}/payment/new")
      end
    end
  end
end
