module CalendarHelper
  def calendar_day_label(day)
    "#{l(day.date, format: :stay)}, #{calendar_day_state(day)}#{", zobraziť detail" if day.reservation}"
  end

  def calendar_day_classes(day)
    occupant = day.reservation || day.departure
    tone = occupant && calendar_mine?(occupant) ? "mine" : "occupied"
    # Past days stay neutral
    active = !day.past?

    class_names(
      "flex h-12 min-w-0 flex-col items-center justify-center rounded-xl text-[15px] font-semibold md:h-16 md:items-start md:justify-between md:px-2.5 md:py-1.5",
      "aria-pressed:border-transparent aria-pressed:bg-none aria-pressed:bg-accent aria-pressed:font-bold aria-pressed:text-on-accent",
      "data-end:border-2 data-end:border-accent data-end:font-bold disabled:cursor-default",
      "text-muted": day.past?,
      "bg-subtle": day.past? && day.reservation,
      "bg-mine text-mine-ink": active && day.reservation && tone == "mine",
      "bg-occupied text-occupied-ink": active && day.reservation && tone == "occupied",
      "border border-line bg-surface": active && day.free?,
      "bg-linear-135 to-50% to-transparent": active && day.free? && day.departure,
      "from-50% from-mine": active && day.free? && day.departure && tone == "mine",
      "from-50% from-occupied": active && day.free? && day.departure && tone == "occupied",
      "underline decoration-2 underline-offset-4": day.today?
    )
  end

  def calendar_mine?(reservation)
    reservation.user_id == current_user.id
  end

  def person_name(user)
    user == current_user ? "Ty" : user.name
  end

  def initials(name)
    name.split.first(2).map { |part| part[0] }.join.upcase
  end

  private

  def calendar_day_state(day)
    if day.reservation
      calendar_mine?(day.reservation) ? "tvoja rezervácia" : "obsadené – #{day.reservation.user.name}"
    elsif day.departure
      "voľné od príchodu"
    else
      "voľné"
    end
  end
end
