module OpenProject::GiteaIntegration
  module Patches
    module WorkPackagePatch
      extend ActiveSupport::Concern

      included do
        has_and_belongs_to_many :gitea_pull_requests
      end
    end
  end
end

WorkPackage.include OpenProject::GiteaIntegration::Patches::WorkPackagePatch
