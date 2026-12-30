# frozen_string_literal: true

require 'pp'

RSpec.describe Clicksign::RedactedInspect do
  include_context 'with clicksign configured'

  {
    'Configuration' => -> { Clicksign.configuration },
    'Client' => -> { Clicksign.client },
    'Client with a bulk client' => -> { Clicksign.client.tap(&:bulk_operations_client) },
    'BulkOperationsClient' => -> { Clicksign.bulk_operations_client },
    'Services' => -> { Clicksign::Services.new(api_key: 'test-token') },
  }.each do |name, build|
    it "hides the api_key of #{name} in inspect and pp" do
      object = instance_exec(&build)

      expect(object.inspect).not_to include('test-token')
      expect(object.pretty_inspect).not_to include('test-token')
    end
  end

  it 'keeps the other attributes visible' do
    expect(Clicksign.client.inspect)
      .to include('@api_key=[FILTERED]', '@base_url=', '@max_retries=3')
  end

  it 'shows a missing api_key as nil' do
    Clicksign.configuration.api_key = nil

    expect(Clicksign.configuration.inspect).to include('@api_key=nil')
  end
end
