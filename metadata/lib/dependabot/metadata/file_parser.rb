# typed: strict
# frozen_string_literal: true

require "sorbet-runtime"
require "dependabot/dependency"
require "dependabot/file_parsers"
require "dependabot/file_parsers/base"
require "dependabot/shared_helpers"

module Dependabot
  module Metadata
    class FileParser < Dependabot::FileParsers::Base
      extend T::Sig

      sig { override.returns(T::Array[Dependabot::Dependency]) }
      def parse
        dependencies = []

        dependency_files.select { |f| f.name.end_with?("METADATA") }.each do |file|
          content = file.content

          git_url_match = content.match(/url\s*\{\s*type:\s*GIT\s*value:\s*"([^"]+)"\s*\}/)
          next unless git_url_match

          url = git_url_match[1]

          version_match = content.match(/version:\s*"([^"]+)"/)
          next unless version_match

          version = version_match[1]

          dependencies << Dependency.new(
            name: file.name,
            version: version,
            package_manager: "metadata",
            requirements: [{
              requirement: nil,
              file: file.name,
              source: {
                type: "git",
                url: url,
                branch: nil,
                ref: version
              },
              groups: []
            }]
          )
        end

        dependencies
      end

      private

      sig { override.void }
      def check_required_files
        raise "No METADATA!" unless dependency_files.any? { |f| f.name.end_with?("METADATA") }
      end
    end
  end
end

Dependabot::FileParsers
  .register("metadata", Dependabot::Metadata::FileParser)
