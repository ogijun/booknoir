Rails.application.routes.draw do
  resource :session
  resources :books, only: %i[ index show new create edit update ] do
    get :shelf_page, on: :collection
    resource :cover, only: :show
  end
  resources :shelves, except: :show
  resources :lookups, only: :create
  resources :publications, except: :show do
    member do
      get :preview
      post :publish
      post :regenerate_url
      delete :unpublish
      post :import_shelf
    end
    resources :items, only: %i[ create update destroy ], controller: :publication_items
  end
  get "publications/:publication_id/preview/covers/:publication_item_id", to: "covers#preview", as: :preview_cover
  get "p/:slug/covers/:publication_item_id", to: "covers#public_show", as: :public_cover
  get "p/:slug", to: "public_pages#show", as: :public_publication
  root "books#index"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
