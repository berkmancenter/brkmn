# frozen_string_literal: true

source 'https://rubygems.org'

gem 'activerecord-session_store'
gem 'bootsnap', require: false
gem 'cancancan'
gem 'commonmarker'
gem 'cssbundling-rails'
gem 'csv'
gem 'devise'
gem 'devise_cas_authenticatable', require: false
gem 'devise_saml_authenticatable', require: false
gem 'dotenv', '>= 3.0'
gem 'good_migrations'
gem 'importmap-rails'
gem 'jbuilder'
gem 'pg', '~> 1.1'
gem 'puma', '>= 5.0'
gem 'rack-canonical-host'
gem 'rack-cors'
gem 'rails', '~> 8.1.4', '>= 8.1.4.1'
gem 'rqrcode'
gem 'sprockets-rails'
gem 'stimulus-rails'
gem 'turbo-rails'
gem 'tzinfo-data', platforms: %i[windows jruby]
gem 'will_paginate'

group :development, :test do
  gem 'brakeman', require: false
  gem 'debug', platforms: %i[mri windows], require: 'debug/prelude'
  gem 'factory_bot_rails'
  gem 'sassc'
  gem 'rspec-rails'
end

group :development do
  gem 'annotaterb'
  gem 'bundler-audit', require: false
  gem 'erb_lint', require: false
  gem 'rack-mini-profiler'
  gem 'rubocop', require: false
  gem 'rubocop-capybara', require: false
  gem 'rubocop-factory_bot', require: false
  gem 'rubocop-performance', require: false
  gem 'rubocop-rails', '>= 2.22.0', require: false
  gem 'web-console'
end

group :test do
  gem 'capybara', require: false
  gem 'capybara-lockstep', require: false
  gem 'capybara-selenium'
  gem 'database_cleaner'
  gem 'faker'
  gem 'selenium-webdriver', require: false
  gem 'shoulda-matchers'
  gem 'vcr'
  gem 'webmock'
end

group :production do
  gem 'sidekiq', '~> 7.0'
end
