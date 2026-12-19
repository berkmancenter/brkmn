# frozen_string_literal: true

require "rails_helper"

# rubocop:disable Metrics/BlockLength
RSpec.describe UrlCollaboratorMailer, type: :mailer do
  describe "grant notification" do
    let(:owner) { create(:user) }
    let(:collaborator) { create(:user) }
    let(:url) { create(:url, user: owner) }
    let(:mail) { described_class.with(url: url, user: collaborator).grant_notification }

    it "emails the collaborator with an edit link but no short URL" do
      expect(mail.to).to eq([collaborator.email])
      expect(mail.from).to eq([Rails.application.config.default_sender])
      expect(mail.subject).to eq("Edit access granted for #{url.shortened}")
      expect(mail.html_part.body.decoded).to include(url.shortened, url.to, edit_url_url(url))
      expect(mail.text_part.body.decoded).to include(url.shortened, url.to, edit_url_url(url))
      expect(mail.body.decoded).not_to include(shortened_url(url.shortened))
    end
  end

  describe "removal notification" do
    let(:owner) { create(:user) }
    let(:collaborator) { create(:user) }
    let(:url) { create(:url, user: owner) }
    let(:mail) { described_class.with(url: url, user: collaborator).removal_notification }

    it "emails the former collaborator without linking to the short URL" do
      expect(mail.to).to eq([collaborator.email])
      expect(mail.from).to eq([Rails.application.config.default_sender])
      expect(mail.subject).to eq("Edit access removed for #{url.shortened}")
      expect(mail.html_part.body.decoded).to include(url.shortened, url.to)
      expect(mail.text_part.body.decoded).to include(url.shortened, url.to)
      expect(mail.body.decoded).not_to include(shortened_url(url.shortened))
    end
  end

  describe "ownership transfer notification" do
    let(:previous_owner) { create(:user) }
    let(:new_owner) { create(:user) }
    let(:url) { create(:url, user: new_owner) }

    def transfer_mail(previous)
      described_class.with(
        url: url,
        user: new_owner,
        previous_owner: previous,
        transferred_by: previous_owner
      ).ownership_transfer_notification
    end

    it "tells the new owner which link they own now and who owned it before" do
      mail = transfer_mail(previous_owner)

      expect(mail.to).to eq([new_owner.email])
      expect(mail.from).to eq([Rails.application.config.default_sender])
      expect(mail.subject).to eq("You are now the owner of #{url.shortened}")
      [mail.html_part, mail.text_part].each do |part|
        expect(part.body.decoded).to include(url.shortened, url.to, previous_owner.email, urls_url)
      end
    end

    it "leaves out the previous owner for a link that had none" do
      mail = transfer_mail(nil)

      expect(mail.text_part.body.decoded).to include(url.shortened)
      expect(mail.body.decoded).not_to include("Previous owner")
    end
  end
end
# rubocop:enable Metrics/BlockLength
