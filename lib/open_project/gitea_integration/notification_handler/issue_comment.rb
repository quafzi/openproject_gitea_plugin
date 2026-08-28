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
    # Handles Gitea issue/PR comment notifications.
    # Gitea sends issue_comment events for comments on both issues and pull requests.
    class IssueComment
      include OpenProject::GiteaIntegration::NotificationHandler::Helper

      def process(payload_params)
        @payload = wrap_payload(payload_params)

        return unless payload.action == "created"

        user = User.find_by(id: payload.open_project_user_id)
        text = payload.comment.body
        work_packages = find_mentioned_work_packages(text, user)

        return if work_packages.empty?

        notes = generate_notes(payload)
        comment_on_referenced_work_packages(work_packages, user, notes)
      end

      private

      attr_reader :payload

      def generate_notes(payload)
        I18n.t("gitea_integration.issue_comment_referenced_comment",
               comment_url: payload.comment.html_url,
               comment_body: payload.comment.body,
               issue_number: payload.issue.number,
               issue_title: payload.issue.title,
               repository: payload.repository.full_name,
               repository_url: payload.repository.html_url,
               gitea_user: payload.sender.login,
               gitea_user_url: payload.sender.avatar_url)
      end
    end
  end
end
