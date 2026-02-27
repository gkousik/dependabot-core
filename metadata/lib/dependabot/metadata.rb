# typed: strong
# frozen_string_literal: true

require "dependabot/metadata/file_fetcher"
require "dependabot/metadata/file_parser"
require "dependabot/metadata/update_checker"
require "dependabot/metadata/file_updater"
require "dependabot/metadata/requirement"
require "dependabot/metadata/version"

require "dependabot/pull_request_creator/labeler"
Dependabot::PullRequestCreator::Labeler
  .register_label_details("metadata", name: "metadata", colour: "000000")

require "dependabot/dependency"
Dependabot::Dependency
  .register_production_check("metadata", ->(_) { true })
