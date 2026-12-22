# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Url, type: :model do
  describe 'validations' do
    it 'requires :to to be present' do
      url = Url.new(shortened: 'foobar', to: nil)
      expect(url).not_to be_valid
    end

    it 'validates URLs' do
      url = Url.new(to: 'https://ex ample.com')
      expect(url).not_to be_valid
    end

    it 'does not allow localhost, including a URL with user information' do
      expect(Url.new(to: 'http://localhost')).not_to be_valid
      expect(Url.new(to: 'https://person@localhost/path')).not_to be_valid
    end

    it 'does not allow brk.mn, including a URL with user information' do
      expect(Url.new(to: "http://#{REDIRECT_DOMAIN}")).not_to be_valid
      expect(Url.new(to: "https://person@#{REDIRECT_DOMAIN}/path")).not_to be_valid
    end

    it 'does not reject unrelated hosts that only share a protected prefix' do
      expect(Url.new(to: 'https://localhost.com')).to be_valid
      expect(Url.new(to: "https://#{REDIRECT_DOMAIN}.example/path")).to be_valid
    end

    it 'ensures that the protocol appears in the URL exactly once' do
      # Well-formed case: keep the protocol you're given.
      url = Url.create(shortened: 'foobar', to: 'http://google.com')
      expect(url.to).to eq('http://google.com')

      url = Url.create(shortened: 'foobar', to: 'https://google.com')
      expect(url.to).to eq('https://google.com')

      # No protocol given: add one.
      url = Url.create(shortened: 'foobar', to: 'google.com')
      expect(url.to).to eq('https://google.com')

      # Protocol given twice.
      url = Url.create(shortened: 'foobar', to: 'http://http://google.com')
      expect(url.to).to eq('http://google.com')

      url = Url.create(shortened: 'foobar', to: 'http://https://google.com')
      expect(url.to).to eq('https://google.com')

      url = Url.create(shortened: 'foobar', to: 'https://http://google.com')
      expect(url.to).to eq('http://google.com')

      url = Url.create(shortened: 'foobar', to: 'https://https://google.com')
      expect(url.to).to eq('https://google.com')
    end

    it 'keeps URLs in the query string' do
      url = Url.new(to: 'https://example.com/login?next=https://foo.com/x')
      expect(url.to).to eq('https://example.com/login?next=https://foo.com/x')

      url = Url.new(to: 'http://example.com/?u=https://b.com')
      expect(url.to).to eq('http://example.com/?u=https://b.com')
    end

    it 'handles an upper case protocol and surrounding spaces' do
      expect(Url.new(to: 'HTTPS://Example.com').to).to eq('https://Example.com')
      expect(Url.new(to: '  https://example.com/  ').to).to eq('https://example.com/')
    end

    it 'requires a host' do
      expect(Url.new(to: 'https://')).not_to be_valid
    end

    it 'only allows http and https' do
      expect(Url.new(to: 'ftp://example.com/file')).not_to be_valid
      expect(Url.new(to: 'javascript:alert(1)')).not_to be_valid
    end

    it 'does not crash on a value that is not a string' do
      expect(Url.new(to: ['https://example.com'])).not_to be_valid
    end
  end

  describe '.shortened on creation' do
    it 'autocreates if shortened is left blank' do
      url = Url.create(shortened: nil, to: 'http://google.com')
      expect(url.shortened).to be_present
    end

    it 'generates shortcodes' do
      user = create(:user)
      url = Url.new(to: 'http://www.google.com', user: user)
      expect(url.save).to be true
      expect(url.shortened).to be_present
    end

    it 'disallows reuse of existing shortcodes' do
      shortcode = '42'
      create(:url, shortened: shortcode, to: 'http://google.com')

      url = Url.new(shortened: shortcode, to: 'https://google.com')
      expect(url).not_to be_valid
    end

    it 'disallows shortcodes that conflict with valid site URLs' do
      url = Url.new(shortened: 'urls', to: 'https://google.com')
      expect(url).not_to be_valid
    end

    it "disallows characters that can't be used in a URL" do
      ['🤷‍', 'no spaces'].each do |shortcode|
        url = Url.new(shortened: shortcode, to: 'https://google.com')
        expect(url).not_to be_valid
      end
    end

    it 'disallows codes longer than the database column' do
      url = Url.new(shortened: 'x' * (Url::SHORTCODE_MAX_LENGTH + 1), to: 'https://google.com')

      expect(url).not_to be_valid
      expect(url.errors[:shortened]).to include("is too long (maximum is #{Url::SHORTCODE_MAX_LENGTH} characters)")
    end

    it 'disallows codes taken by the health check, PWA, API, settings and help routes' do
      %w[up manifest service-worker api settings help].each do |shortcode|
        expect(Url.new(shortened: shortcode, to: 'https://google.com')).not_to be_valid
      end
    end

    it 'disallows codes that are served as public files or mounted apps' do
      %w[robots.txt 404 sidekiq Sidekiq . ..].each do |shortcode|
        expect(Url.new(shortened: shortcode, to: 'https://google.com')).not_to be_valid
      end
    end

    it 'has a unique index so a race cannot create the same code twice' do
      create(:url, shortened: 'race')
      duplicate = build(:url, shortened: 'race')

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe '.shortened on update' do
    it 'handles blank codes' do
      url = create(:url, shortened: '42', to: 'http://google.com')
      url.shortened = ''
      url.save
      url.reload
      expect(url.shortened).to be_present
    end

    it 'does not allow duplicates' do
      user = create(:user)
      url1 = create(:url, shortened: 'hoho1', to: 'http://www.google.com', user: user)
      url2 = create(:url, shortened: 'hoho2', to: 'http://www.google.com', user: user)

      url1.shortened = 'hoho2'
      expect(url1).not_to be_valid
    end

    it 'disallows shortcodes that conflict with valid site URLs on update' do
      url = Url.create(shortened: '42', to: 'http://google.com')
      url.shortened = 'urls'
      expect(url).not_to be_valid
    end

    it 'lets an older link with a now reserved code change its destination' do
      url = create(:url, to: 'https://google.com')
      url.update_column(:shortened, 'up')

      url.to = 'https://example.com/new'
      expect(url).to be_valid
    end

    it "disallows characters that can't be used in a URL" do
      url = create(:url, to: 'https://google.com')

      ['🤷‍', 'no spaces'].each do |shortcode|
        url.shortened = shortcode
        expect(url).not_to be_valid
      end
    end
  end

  describe 'scopes' do
    it "returns owned and shared urls with .mine" do
      Url.destroy_all
      user_normal = create(:user)
      owned_url = create(:url, to: "https://indigodragonfly.ca/", user: user_normal)
      shared_url = create(:url, to: "https://shared.example.com/", user: create(:user))
      UrlCollaborator.create!(url: shared_url, user: user_normal, granted_by: shared_url.user)
      create(:url, to: 'https://fiberopticyarns.com/')
      create(:url, to: 'https://shop.thebluebrick.ca/', user: create(:user))

      expect(Url.mine(user_normal)).to match_array([owned_url, shared_url])
    end

    it "excludes owned and shared urls from .not_mine" do
      Url.destroy_all
      user_normal = create(:user)
      create(:url, to: 'https://indigodragonfly.ca/', user: user_normal)
      shared_url = create(:url, to: "https://shared.example.com/", user: create(:user))
      UrlCollaborator.create!(url: shared_url, user: user_normal, granted_by: shared_url.user)
      unowned_urls = [
        create(:url, to: 'https://fiberopticyarns.com/'),
        create(:url, to: 'https://shop.thebluebrick.ca/', user: create(:user))
      ]

      expect(Url.not_mine(user_normal)).to match_array(unowned_urls)
    end
  end

  describe 'search' do
    before do
      create(:url, shortened: 'forty-two', to: 'http://google.com')
    end

    it 'searches .shortened' do
      expect(Url.search('forty-two')).to be_present
      expect(Url.search('forty')).to be_present
      expect(Url.search('FORTY')).to be_present
    end

    it 'searches .to' do
      expect(Url.search('http://google.com')).to be_present
      expect(Url.search('google')).to be_present
      expect(Url.search('GOOG')).to be_present
    end

    it 'treats % and _ as plain characters' do
      expect(Url.search('%')).to be_empty
      expect(Url.search('forty_two')).to be_empty
    end

    it 'handles a nil argument' do
      expect(Url.search(nil)).to eq(Url.all)
    end
  end

  describe 'shared editing' do
    let(:owner) { create(:user) }
    let(:editor) { create(:user) }
    let(:url) { create(:url, user: owner) }

    it 'recognizes the owner and collaborators as editors' do
      UrlCollaborator.create!(url: url, user: editor, granted_by: owner)

      expect(url.editable_by?(owner)).to be(true)
      expect(url.editable_by?(editor)).to be(true)
      expect(url.editable_by?(create(:user))).to be(false)
    end

    it 'records the user and time when the destination changes' do
      initial_edit_time = 1.hour.ago
      url.update_columns(last_edited_at: initial_edit_time)

      expect(url.update_with_editor({to: 'https://example.org/changed'}, editor: editor)).to be(true)
      expect(url.last_edited_by).to eq(editor)
      expect(url.last_edited_at).to be > initial_edit_time
    end

    it 'does not change edit attribution when the destination is unchanged' do
      initial_editor = url.last_edited_by
      initial_edit_time = url.last_edited_at

      url.update_with_editor({to: url.to}, editor: editor)

      expect(url.last_edited_by).to eq(initial_editor)
      expect(url.last_edited_at).to eq(initial_edit_time)
    end

    it 'does not attribute an invalid edit' do
      initial_editor = url.last_edited_by
      initial_edit_time = url.last_edited_at

      expect(url.update_with_editor({to: 'https://ex ample.org'}, editor: editor)).to be(false)
      expect(url.last_edited_by).to eq(initial_editor)
      expect(url.last_edited_at).to eq(initial_edit_time)
    end
  end
end
