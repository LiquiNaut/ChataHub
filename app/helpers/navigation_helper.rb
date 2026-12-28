module NavigationHelper
  # Saved for reading without a connection
  def offline_pages
    next_month = Date.current.next_month.strftime("%Y-%m")
    [ calendar_path, calendar_path(month: next_month), reservations_path, board_path, board_path(tab: "supplies"), profile_path, contacts_path, guide_sections_path ]
  end

  def main_navigation_items
    [
      { key: :calendar, label: "Kalendár", path: root_path },
      { key: :reservations, label: "Moje rezervácie", short_label: "Rezervácie", path: reservations_path },
      { key: :board, label: "Nástenka", path: board_path },
      { key: :photos, label: "Fotky", path: photos_path },
      { key: :profile, label: "Profil", path: profile_path }
    ]
  end
end
