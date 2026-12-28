require "rails_helper"

RSpec.describe "Photos", type: :request do
  let(:user) { create(:user, name: "Eva Kováčová") }

  before { create(:cabin) }

  def upload(name = "photo.jpg")
    post photos_path, params: { photo: { image: fixture_file_upload(name, "image/jpeg") } }, headers: { "Accept" => "application/json" }
  end

  describe "without signing in" do
    it "shows no photo and takes none" do
      photo = create(:photo)

      [ photos_path, photo_path(photo), image_photo_path(photo), image_photo_path(photo, size: "thumb") ].each do |path|
        get path
        expect(response).to redirect_to(new_user_session_path)
      end
      expect { upload }.not_to change(Photo, :count)
      expect(response).to have_http_status(:unauthorized)
    end

    it "has no Active Storage links around the login" do
      expect(Rails.application.routes.routes.map { |route| route.path.spec.to_s }.grep(/active_storage/)).to be_empty
    end
  end

  describe "signed in" do
    before { sign_in user }

    it "saves an uploaded photo" do
      upload

      expect(response).to have_http_status(:created)
      expect(Photo.sole).to have_attributes(user:, taken_on: Date.new(2026, 7, 15))
    end

    it "explains a refused file" do
      upload("document.jpg")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("musí byť fotka")
    end

    it "refuses a small file with huge dimensions" do
      stub_const("Photo::MAX_PIXELS", 100)

      expect { upload }.not_to change(ActiveStorage::Blob, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("najviac 120 megapixelov")
    end

    it "stops a flood of uploads" do
      # Counting 300 real requests takes a minute
      allow(PhotosController.cache_store).to receive(:increment).and_return(300, 301)

      upload
      expect(response).to have_http_status(:created)
      upload

      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body["error"]).to include("Priveľa fotiek")
    end

    it "refuses something else than a file" do
      post photos_path, params: { photo: { image: "text" } }

      expect(response).to have_http_status(:bad_request)
    end

    it "sorts photos into albums" do
      summer = create(:photo, taken_on: Date.new(2026, 7, 15))
      winter = create(:photo, taken_on: Date.new(2026, 1, 3))

      get photos_path
      expect(response.parsed_body.css("nav[aria-label=Albumy] a").map { |link| link.text.strip }).to eq([ "Všetky", "Leto 2026", "Zima 2025/26" ])
      expect(response.parsed_body.css("li a").pluck(:href)).to eq([ photo_path(summer), photo_path(winter) ])
      expect(response.body).to include("2 fotky · naposledy")

      get photos_path(album: "2025-12")
      expect(response.parsed_body.css("li a").pluck(:href)).to eq([ photo_path(winter, album: "2025-12") ])
    end

    it "says when there are no photos" do
      get photos_path

      expect(response.body).to include("Zatiaľ tu nie sú žiadne fotky.")
    end

    it "shows a photo with its neighbours" do
      new, middle, old = [ 1, 2, 3 ].map { |days| create(:photo, taken_on: Date.current - days) }

      get photo_path(middle)

      page = response.parsed_body
      expect(page.at_css("[aria-label='Predchádzajúca fotka']")[:href]).to eq(photo_path(new))
      expect(page.at_css("[aria-label='Nasledujúca fotka']")[:href]).to eq(photo_path(old))
      expect(response.body).not_to include("Vymazať")
    end

    it "sends previews inline and the original as a download" do
      photo = create(:photo)

      get image_photo_path(photo, size: "thumb")
      expect(response.media_type).to eq("image/webp")
      expect(response.headers["Content-Disposition"]).to start_with("inline")
      expect(response.headers["Cache-Control"]).to include("private")

      get image_photo_path(photo)
      expect(response.media_type).to eq("image/jpeg")
      expect(response.headers["Content-Disposition"]).to start_with("attachment")
      expect(response.body).to eq(file_fixture("photo.jpg").binread)
    end

    it "puts the three last added photos beside the calendar" do
      get root_path
      expect(response.parsed_body.at_css("aside a[href='#{photos_path}']").text).to include("Pridať prvé fotky")

      photos = [ 4, 3, 2, 1 ].map { |days| create(:photo, created_at: days.days.ago) }
      get root_path

      # The last one lies on top
      stack = response.parsed_body.at_css("aside a[href='#{photos_path}']")
      expect(stack.css("img").pluck(:src)).to eq(photos.last(3).map { |photo| image_photo_path(photo, size: "thumb") })
    end

    it "deletes only own photos" do
      mine = create(:photo, user:)
      other = create(:photo)
      delete photo_path(other)
      delete photo_path(mine)

      expect(response).to redirect_to(photos_path)
      expect(Photo.all).to eq([ other ])
    end
  end
end
