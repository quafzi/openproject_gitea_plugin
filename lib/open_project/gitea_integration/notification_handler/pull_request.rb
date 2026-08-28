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
    ##
    # Handles Gitea pull request notifications.
    class PullRequest
      include OpenProject::GiteaIntegration::NotificationHandler::Helper

      COMMENT_ACTIONS = %w[opened closed reopened].freeze
      TRACKED_ACTIONS = %w[opened closed reopened edited synchronized].freeze

      def process(payload_params)
        @payload = wrap_payload(payload_params)

        return unless TRACKED_ACTIONS.include?(payload.action)

        user = User.find_by(id: payload.open_project_user_id)
        text = [payload.pull_request.title, payload.pull_request.body]
          .compact_blank
          .join(" - ")
        work_packages = find_mentioned_work_packages(text, user)
        notes = generate_notes(payload)

        if COMMENT_ACTIONS.include?(payload.action)
          comment_on_referenced_work_packages(work_packages, user, notes)
        end

        upsert_pull_request(work_packages)
      end

      private

      attr_reader :payload

      def generate_notes(payload)
        key = {
          "opened" => "opened",
          "closed" => (payload.pull_request.merged? ? "merged" : "closed"),
          "reopened" => "reopened"
        }[payload.action]

        return nil unless key

        I18n.t("gitea_integration.pull_request_#{key}_comment",
               pr_number: payload.pull_request.number,
               pr_title: payload.pull_request.title,
               pr_url: payload.pull_request.html_url,
               repository: payload.repository.full_name,
               repository_url: payload.repository.html_url,
               gitea_user: payload.sender.login,
               gitea_user_url: payload.sender.avatar_url)
      end

      def pull_request_record
        return @pull_request_record if defined?(@pull_request_record)

        @pull_request_record = GiteaPullRequest.find_by(gitea_html_url: payload.pull_request.html_url)
      end

      def upsert_pull_request(work_packages)
        return if work_packages.empty? && pull_request_record.nil?

        OpenProject::GiteaIntegration::Services::UpsertPullRequest.new.call(payload, work_packages:)
      end
    end
  end
end
