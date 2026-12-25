module BoardHelper
  # "2. 10.", older ones with the year
  def note_date(note)
    date = note.created_at.to_date
    l(date, format: date.year == Date.current.year ? :stay_day_month : :stay)
  end

  def first_name(user)
    user == current_user ? "Ty" : user.name.split.first
  end
end
