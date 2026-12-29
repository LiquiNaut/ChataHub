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
      photo = Photo.new(user: @user, image: @file, taken_on: Date.current)
      return photo unless photo.valid?
      return refuse(photo, :too_many_pixels) if header.width * header.height > Photo::MAX_PIXELS

      photo.taken_on = taken_on || Date.current
      saved = save_once(photo)
      return saved unless saved == photo

      %i[thumb large].each { |size| photo.image.variant(size).processed }
      photo
    rescue Vips::Error
      photo.destroy! if photo.persisted?
      refuse(photo, :unreadable)
    end

    private

    # The same photo comes again after a lost answer
    def save_once(photo)
      @user.with_lock do
        same = Photo.joins(:image_blob).find_by(user: @user, active_storage_blobs: { checksum: photo.image.blob.checksum })
        same || photo.tap(&:save!)
      end
    end

    def refuse(photo, reason)
      photo.errors.add(:image, reason)
      photo
    end

    # Pixels are not read yet
    def header
      @header ||= Vips::Image.new_from_file(@file.path)
    end

    # Cameras with a wrong clock are ignored
    def taken_on
      return unless header.get_fields.include?(EXIF_DATE)

      date = Date.strptime(header.get(EXIF_DATE)[0, 10], "%Y:%m:%d")
      date if date.between?(Date.new(1990), Date.current)
    rescue Date::Error
      nil
    end
  end
end
