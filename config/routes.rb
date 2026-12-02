# frozen_string_literal: true

Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "check_runs#new"

  resources :check_runs, only: %i[index new create show destroy] do
    member do
      get :export
    end
  end

  resources :whitelist_entries, only: %i[index create destroy] do
    collection do
      post :import
    end
  end
end
