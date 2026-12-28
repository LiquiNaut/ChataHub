Rails.application.routes.draw do
  devise_for :users, failure_app: "AuthFailureApp", controllers: {
    sessions: "users/sessions", passwords: "users/passwords", invitations: "users/invitations"
  }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # UI components preview, not in production
  get "styleguide" => "styleguide#show" unless Rails.env.production?

  # Name, icon and colours of the installed app
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # Reading without a connection
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  resources :reservations, only: %i[index show new create] do
    member do
      patch :cancel
      patch :no_show
    end
    resource :payment, only: %i[new create show]
  end

  namespace :webhooks do
    post :stripe, to: "stripe#create"
  end

  resources :errors, only: %i[index show] do
    patch :resolve, on: :member
    patch :resolve_selected, on: :collection
  end

  resources :accounts, only: :index do
    member do
      patch :revoke_access
      patch :restore_access
    end
  end

  resources :contacts, only: :index
  resources :guide_sections, path: "guide", except: :show
  resources :call_contacts, only: %i[index create destroy]

  resource :profile, only: %i[show edit update]
  resource :install_guide, only: :show
  resource :password, only: %i[edit update]
  resource :payment_overview, only: :show
  resource :calendar, only: :show
  # Token in the query, paths are logged
  resource :calendar_feed, only: :show
  resource :calendar_token, only: %i[show create]

  resource :board, only: :show
  resources :notes, only: %i[create update destroy]
  resources :supply_items, only: %i[create update destroy]

  resources :photos, only: %i[index show create destroy] do
    get :image, on: :member
  end

  root "calendars#show"
end
