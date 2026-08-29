#-- copyright
# OpenProject is an open source project management software.
# Copyright (C) the OpenProject GmbH
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License version 3.
#
# OpenProject is a fork of ChiliProject, which is a fork of Redmine. The copyright follows:
# Copyright (C) 2006-2013 Jean-Philippe Lang
# Copyright (C) 2010-2013 the ChiliProject Team
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
#
# See COPYRIGHT and LICENSE files for more details.
#++

module OpenProject::GiteaIntegration
  module NotificationHandler
    module Helper
      def extract_work_package_ids(text)
        host_name    = Regexp.escape(Setting.host_name)
        numeric_id   = /\d+/
        semantic_id  = WorkPackage::SemanticIdentifier::SEMANTIC_ID_PATTERN
        any_id       = WorkPackage::SemanticIdentifier::ID_ROUTE_CONSTRAINT

        # Full OpenProject URL — matches both numeric and semantic IDs
        url_part = /http(?:s?):\/\/#{host_name}\/(?:\S+?\/)*(?:work_packages|wp)\/(#{any_id})/

        # OP# prefix — required for bare numeric IDs to avoid collision with
        # Gitea issue numbers (e.g. "Fix #10" refers to a Gitea issue, not an OP WP)
        op_prefix_numeric   = /OP#(#{numeric_id})/

        # Semantic identifiers (e.g. KS-10, PROJ-42) are unambiguous enough to
        # match without any prefix, both with and without OP#
        op_prefix_semantic  = /(?:OP#)?(#{semantic_id})/

        String(text)
          .scan(/#{url_part}|#{op_prefix_numeric}|#{op_prefix_semantic}/)
          .filter_map { |groups| groups.compact.first }
          .uniq
      end

      def find_visible_work_packages(ids, user)
        WorkPackage
          .includes(:project)
          .where_display_id_in(ids)
          .select { |wp| user.allowed_in_work_package?(:add_work_package_comments, wp) }
      end

      def find_mentioned_work_packages(text, user)
        find_visible_work_packages(extract_work_package_ids(text), user)
      end

      def comment_on_referenced_work_packages(work_packages, user, notes)
        return if notes.nil?

        work_packages.each do |work_package|
          ::WorkPackages::UpdateService
            .new(user:, model: work_package)
            .call(journal_notes: notes, send_notifications: false)
        end
      end

      ##
      # A wrapper around a ruby Hash to access webhook payloads.
      # All methods called on it are converted to `.fetch` hash-access, raising an error if the key does not exist.
      # If the method ends with a question mark, no error is raised if the key does not exist.
      # If the fetched value is again a hash, the value is wrapped into a new Payload object.
      class Payload
        def initialize(payload)
          @payload = payload
        end

        def to_h
          @payload.dup
        end

        def method_missing(name, *args, &block)
          super unless args.empty? && block.nil?

          value = if name.end_with?("?")
                    @payload.fetch(name.to_s[..-2], nil)
                  else
                    @payload.fetch(name.to_s)
                  end

          return Payload.new(value) if value.is_a?(Hash)

          value
        end

        def respond_to_missing?(_method_name, _include_private = false)
          true
        end
      end

      def wrap_payload(payload)
        Payload.new(payload)
      end
    end
  end
end
