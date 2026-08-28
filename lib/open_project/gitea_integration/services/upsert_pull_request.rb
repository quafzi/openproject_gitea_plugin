# frozen_string_literal: true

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

module OpenProject
  module GiteaIntegration
    module Services
      class UpsertPullRequest
        include ParamsHelper

        def call(payload, work_packages: [])
          find_or_initialize(payload).tap do |pr|
            pr.update!(work_packages: pr.work_packages | work_packages, **extract_params(payload))
          end
        end

        private

        def find_or_initialize(payload)
          GiteaPullRequest.find_by_gitea_identifiers(
            id: payload.pull_request.number,
            url: payload.pull_request.html_url,
            initialize: true
          )
        end

        # rubocop:disable Metrics/AbcSize
        def extract_params(payload)
          merged = payload.pull_request.merged?
          {
            gitea_id: payload.pull_request.number,
            gitea_user: gitea_user_record(payload.pull_request.user),
            number: payload.pull_request.number,
            gitea_html_url: payload.pull_request.html_url,
            gitea_updated_at: payload.pull_request.updated_at,
            state: pr_state(payload),
            title: payload.pull_request.title,
            body: description(payload.pull_request.body),
            repository: payload.repository.full_name,
            draft: payload.pull_request.draft?,
            merged:,
            merged_by: merged ? gitea_user_record(payload.pull_request.merged_by?) : nil,
            merged_at: merged ? payload.pull_request.merged_at? : nil,
            labels: Array(payload.pull_request.labels?).map { |l| extract_label(l) }
          }
        end
        # rubocop:enable Metrics/AbcSize

        def pr_state(payload)
          return "merged" if payload.pull_request.merged?

          payload.pull_request.state
        end

        def extract_label(label)
          { "name" => label["name"], "color" => "##{label["color"]}" }
        end

        def gitea_user_record(payload)
          return if payload.blank?

          ::OpenProject::GiteaIntegration::Services::UpsertGiteaUser.new.call(payload)
        end
      end
    end
  end
end
