# frozen_string_literal: true

RSpec.describe Clicksign::PathSegment do
  include_context 'with clicksign configured'

  let(:base_url) { JsonApiFixtures::BASE_URL }
  let(:envelope_id) { 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' }
  let(:envelope) { Clicksign::Resources::Notarial::Envelope }
  let(:signer) { Clicksign::Resources::Notarial::Signer }

  describe '.encode' do
    it 'keeps a UUID unchanged' do
      expect(described_class.encode(envelope_id)).to eq(envelope_id)
    end

    it 'encodes reserved characters' do
      expect(described_class.encode('a/b?c=1#d e+f')).to eq('a%2Fb%3Fc%3D1%23d%20e%2Bf')
    end

    [nil, '', '.', '..'].each do |value|
      it "rejects #{value.inspect}" do
        expect { described_class.encode(value) }.to raise_error(ArgumentError)
      end
    end
  end

  describe 'resource paths' do
    it 'keeps an id inside its own segment on retrieve' do
      url = "#{base_url}/envelopes/a%2Fb%3Fc%3D1"
      data = envelope_data(id: 'a/b?c=1', name: 'Contract')
      stub = stub_request(:get, url).to_return(body: single_resource(data).to_json)

      envelope.retrieve('a/b?c=1')

      expect(stub).to have_been_requested
    end

    it 'encodes both ids of a nested route' do
      url = "#{base_url}/envelopes/e%2F1/signers/s%232/notifications"
      stub = stub_request(:post, url).to_return(status: 204)

      signer.notify('s#2', envelope_id: 'e/1')

      expect(stub).to have_been_requested
    end

    it 'encodes the envelope id of bulk requirements' do
      url = "#{base_url}/envelopes/e%2F1/bulk_requirements"
      response = { 'atomic:results' => [] }.to_json
      stub = stub_request(:post, url).to_return(body: response)

      Clicksign::Resources::Notarial::BulkRequirement.create(envelope_id: 'e/1') { nil }

      expect(stub).to have_been_requested
    end

    it 'does not send a request for a dot segment id' do
      expect { signer.notify('..', envelope_id: envelope_id) }
        .to raise_error(ArgumentError)
      expect(a_request(:any, /.*/)).not_to have_been_made
    end
  end
end
