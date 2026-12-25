module Photos
  # Previews are made right away, so a broken file is refused
  class UploadService
    EXIF_DATE = "exif-ifd2-DateTimeOriginal"

    def initialize(user:, file:)
      @user = user
      @file = file
    end

    # Unsaved photo with errors when refused
    def call
      # Also blocks unsafe file formats
      require "image_processing/vips"
      photo = @user.photos.build(image: @file, taken_on: Date.current)
      return photo unless photo.valid?

      photo.taken_on = taken_on || Date.current
      photo.save!
      %i[thumb large].each { |size| photo.image.variant(size).processed }
      photo
    rescue Vips::Error
      photo.destroy! if photo.persisted?
      photo.errors.add(:image, :unreadable)
      photo
    end

    private

    # Cameras with a wrong clock are ignored
    def taken_on
      image = Vips::Image.new_from_file(@file.path)
      return unless image.get_fields.include?(EXIF_DATE)

      date = Date.strptime(image.get(EXIF_DATE)[0, 10], "%Y:%m:%d")
      date if date.between?(Date.new(1990), Date.current)
    rescue Date::Error
      nil
    end
  end
end
