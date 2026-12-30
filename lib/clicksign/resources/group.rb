# frozen_string_literal: true

module Clicksign
  module Resources
    class Group < Clicksign::Resource
      self.resource_type = 'groups'

      def self.add_users(group_id, user_ids)
        data = Array(user_ids).map { |id| { type: 'users', id: id } }
        path = "/groups/#{PathSegment.encode(group_id)}/relationships/users"
        client.post(path, body: { data: data })
        nil
      end

      def self.remove_users(group_id, user_ids)
        data = Array(user_ids).map { |id| { type: 'users', id: id } }
        path = "/groups/#{PathSegment.encode(group_id)}/relationships/users"
        client.delete(path, body: { data: data })
        nil
      end
    end
  end
end
