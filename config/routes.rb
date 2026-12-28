require 'sidekiq/web'
require 'sidekiq-status/web'

Sidekiq::Web.use ActionDispatch::Cookies
Sidekiq::Web.use ActionDispatch::Session::CookieStore, key: '_ost_sidekiq_session', path: '/sidekiq', secure: Rails.env.production?
Sidekiq::Web.use Rack::Auth::Basic do |username, password|
  ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(username), ::Digest::SHA256.hexdigest(ENV["SIDEKIQ_USERNAME"])) &
    ActiveSupport::SecurityUtils.secure_compare(::Digest::SHA256.hexdigest(password), ::Digest::SHA256.hexdigest(ENV["SIDEKIQ_PASSWORD"]))
end if Rails.env.production?

Rails.application.routes.draw do
  mount Rswag::Ui::Engine => '/docs'
  mount Rswag::Api::Engine => '/docs'
  
  mount Sidekiq::Web => "/sidekiq"
  mount PgHero::Engine, at: "pghero"

  namespace :api, :defaults => {:format => :json} do
    namespace :v1 do
      resources :issues, only: [:index] do
        collection do
          get :openclimateaction
          get :climatetriage_counts
        end
      end
      resources :jobs, only: [:create, :show]
      resources :projects, constraints: { id: /.*/ }, only: [:index, :show] do
        collection do
          get :esd
          get :lookup
          get :packages
          get :images
          get :search
          get :dependencies
        end
        member do
          get :ping
        end
      end
    end
  end

  resources :projects, constraints: { id: /.*/ }, only: [:index, :show] do
    collection do
      post :lookup
      get :lookup
      get :review
      get :dependencies
      get :packages
      get :images
      get :zenodo
      get :search
    end
    resources :votes, only: [:create]
    resources :releases, only: [:index, :show]
  end

  resources :releases, only: [:index]

  resources :issues, only: [:index]
  
  resources :contributors, only: [:index, :show] 

  resources :categories, only: [:index, :show] do
    member do
      get '/:sub_category', action: :show, as: :sub_category
    end
  end

  resources :exports, only: [:index], path: 'open-data'

  get '/404', to: 'errors#not_found'
  get '/422', to: 'errors#unprocessable'
  get '/500', to: 'errors#internal'

  root "projects#index"
end
