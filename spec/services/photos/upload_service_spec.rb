require "rails_helper"
require "vips"

RSpec.describe Photos::UploadService do
  let(:user) { create(:user) }

  def upload(name, type = "image/jpeg")
    described_class.new(user:, file: Rack::Test::UploadedFile.new(file_fixture(name), type)).call
  end

  it "keeps the date, makes previews and drops the position from them" do
    photo = upload("photo.jpg")

    expect(photo).to be_persisted
    expect(photo.taken_on).to eq(Date.new(2026, 7, 15))
    thumb = Vips::Image.new_from_buffer(photo.image.variant(:thumb).processed.download, "")
    expect([ thumb.width, thumb.height ]).to eq([ 600, 400 ])
    expect(thumb.get_fields.grep(/GPS/)).to be_empty
    expect(photo.image.download).to eq(file_fixture("photo.jpg").binread)
  end

  it "uses today without a date" do
    expect(upload("no_date.png", "image/png").taken_on).to eq(Date.current)
  end

  it "ignores a date from the future" do
    travel_to Date.new(2026, 7, 1) do
      expect(upload("photo.jpg").taken_on).to eq(Date.new(2026, 7, 1))
    end
  end

  it "keeps the same photo of one user only once" do
    first = upload("photo.jpg")

    expect(upload("photo.jpg")).to eq(first)
    expect(upload("no_date.png", "image/png")).not_to eq(first)
    described_class.new(user: create(:user), file: Rack::Test::UploadedFile.new(file_fixture("photo.jpg"), "image/jpeg")).call
    expect(Photo.count).to eq(3)
  end

  it "refuses other and broken files and keeps nothing" do
    { "document.jpg" => "Súbor musí byť fotka JPEG, PNG alebo WebP", "broken.jpg" => "Súbor je poškodený a nedá sa otvoriť" }.each do |name, message|
      expect(upload(name).errors.full_messages).to eq([ message ])
    end
    expect(Photo.count).to eq(0)
  end
end
