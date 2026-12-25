module PhotosHelper
  # Slovak plural with the last one added
  def photos_summary(photos)
    last = photos.max_by(&:created_at)
    "#{t("photos.count", count: photos.size)} · naposledy #{first_name(last.user)}, #{note_date(last)}"
  end

  def photo_label(photo)
    "Fotka z #{l(photo.taken_on, format: :stay)}, #{photo.user.name}"
  end
end
