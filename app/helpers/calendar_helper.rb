module CalendarHelper
  CALENDAR_TONES = {
    mine: { fill: "bg-mine text-mine-ink", ink: "text-mine-ink",
            half: "bg-linear-135 from-mine from-50% to-transparent to-50%" },
    occupied: { fill: "bg-occupied text-occupied-ink", ink: "text-occupied-ink",
                half: "bg-linear-135 from-occupied from-50% to-transparent to-50%" },
    blocked: { fill: "bg-hatched text-muted", ink: "text-muted",
               half: "bg-linear-135 from-disabled from-50% to-transparent to-50%" }
  }.freeze

  def calendar_day_label(day, weather = nil)
    [ l(day.date, format: :stay), calendar_day_state(day), (weather_label(weather) if weather),
      ("zobraziť detail" if day.reservation) ].compact.join(", ")
  end

  def calendar_day_classes(day)
    # Past days stay neutral
    active = !day.past?
    fill, half = CALENDAR_TONES.fetch(calendar_tone(day.reservation || day.departure)).values_at(:fill, :half) if day.reservation || day.departure

    class_names(
      "relative flex h-12 min-w-0 flex-col items-center justify-center rounded-xl text-[15px] font-semibold md:h-16 md:items-start md:justify-between md:px-2.5 md:py-1.5",
      "aria-pressed:border-transparent aria-pressed:bg-none aria-pressed:bg-accent aria-pressed:font-bold aria-pressed:text-on-accent",
      "data-end:border-2 data-end:border-accent data-end:font-bold disabled:cursor-default",
      fill => active && day.reservation,
      half => active && day.free? && day.departure,
      "text-muted" => day.past?,
      "bg-subtle" => day.past? && day.reservation,
      "border border-line bg-surface" => active && day.free?,
      "underline decoration-2 underline-offset-4" => day.today?
    )
  end

  def calendar_tone(reservation)
    return :blocked if reservation.block?

    calendar_mine?(reservation) ? :mine : :occupied
  end

  def calendar_fill(reservation)
    CALENDAR_TONES.fetch(calendar_tone(reservation))[:fill]
  end

  def calendar_name(reservation)
    reservation.block? ? "Nedostupné" : person_name(reservation.user)
  end

  def calendar_initials(reservation)
    reservation.block? ? "✕" : initials(reservation.user.name)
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
    if day.reservation&.block?
      [ "nedostupné", day.reservation.note ].compact.join(" – ")
    elsif day.reservation
      calendar_mine?(day.reservation) ? "tvoja rezervácia" : "obsadené – #{day.reservation.user.name}"
    elsif day.departure
      "voľné od príchodu"
    else
      "voľné"
    end
  end
end
