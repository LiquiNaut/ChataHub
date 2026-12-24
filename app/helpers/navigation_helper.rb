module NavigationHelper
  # Remaining paths come with #79, #92
  def main_navigation_items
    [
      { key: :calendar, label: "Kalendár", path: root_path },
      { key: :reservations, label: "Moje rezervácie", short_label: "Rezervácie", path: reservations_path },
      { key: :board, label: "Nástenka", path: "#" },
      { key: :photos, label: "Fotky", path: "#" },
      { key: :profile, label: "Profil", path: profile_path }
    ]
  end
end
