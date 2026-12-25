# Pin npm packages by running ./bin/importmap

pin "application"
pin "confirm_dialog"
pin "leave_frame"
pin "reload_frame"
pin "service_worker"
pin "stay_format"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
