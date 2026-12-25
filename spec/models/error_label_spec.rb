require "rails_helper"

RSpec.describe ErrorLabel do
  def title(name) = described_class.new(name).title

  it "names the known errors" do
    {
      "Payments::Unavailable" => "Stripe neodpovedá",
      "Payments::Rejected" => "Stripe odmietol požiadavku",
      "Payments::InvalidKey" => "Neplatný kľúč Stripe",
      "Payments::NotPayable" => "Pobyt sa už nedá zaplatiť",
      "Payments::NeedsAttention" => "Platba potrebuje kontrolu",
      "Net::SMTPAuthenticationError" => "E-mail sa nepodarilo odoslať",
      "Net::OpenTimeout" => "Spojenie s inou službou zlyhalo",
      "RedisClient::CannotConnectError" => "Úlohy na pozadí nefungujú",
      "ActiveRecord::ConnectionFailed" => "Databáza neodpovedá",
      "ActiveRecord::NotNullViolation" => "Databáza odmietla požiadavku",
      "ActiveRecord::RecordInvalid" => "Údaje sa nepodarilo uložiť",
      "NoMethodError" => "Chyba v kóde"
    }.each { |name, expected| expect(title(name)).to eq(expected), name }
  end

  it "has a general name for anything else" do
    [ "StandardError", "RuntimeError", "Gone::FromTheCode", "Kernel", "not a class" ].each do |name|
      expect(title(name)).to eq("Neočakávaná chyba"), name
    end
  end

  it "has a title and advice for every key" do
    (described_class::KEYS.values.uniq + [ :unknown ]).each do |key|
      expect(I18n.t("errors.labels.#{key}", locale: :sk, raise: true).keys).to contain_exactly(:title, :advice)
    end
  end

  it "lists only existing classes" do
    require "net/smtp"

    expect(described_class::KEYS.keys.reject(&:safe_constantize)).to be_empty
  end
end
