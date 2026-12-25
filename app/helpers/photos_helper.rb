module PhotosHelper
  # Top photo first, spreads on hover
  STACK = [
    "rotate-2 group-hover/stack:rotate-0 group-hover/stack:-translate-y-1",
    "-translate-x-5 -rotate-6 group-hover/stack:-translate-x-9 group-hover/stack:-rotate-12",
    "translate-x-5 rotate-8 group-hover/stack:translate-x-9 group-hover/stack:rotate-14"
  ].freeze

  # Slovak plural with the last one added
  def photos_summary(photos)
    last = photos.max_by(&:created_at)
    "#{t("photos.count", count: photos.size)} · naposledy #{first_name(last.user)}, #{note_date(last)}"
  end

  def photo_label(photo)
    "Fotka z #{l(photo.taken_on, format: :stay)}, #{photo.user.name}"
  end
end
