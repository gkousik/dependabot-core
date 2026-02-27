# typed: strong
# frozen_string_literal: true

require "sorbet-runtime"
require "dependabot/update_checkers"
require "dependabot/update_checkers/base"
require "dependabot/metadata/version"
require "dependabot/git_metadata_fetcher"
require "time"

module Dependabot
  module Metadata
    class UpdateChecker < Dependabot::UpdateCheckers::Base
      extend T::Sig

      sig { override.returns(T.nilable(T.any(String, Dependabot::Version))) }
      def latest_version
        @latest_version ||= T.let(
          fetch_latest_version,
          T.nilable(T.any(String, Dependabot::Version))
        )
      end

      sig { override.returns(T.nilable(T.any(String, Dependabot::Version))) }
      def latest_resolvable_version
        latest_version
      end

      sig { override.returns(T.nilable(T.any(String, Dependabot::Version))) }
      def latest_resolvable_version_with_no_unlock
        latest_version
      end

      sig { override.returns(T::Array[T::Hash[Symbol, T.untyped]]) }
      def updated_requirements
        dependency.requirements
      end

      private

      sig { override.returns(T::Boolean) }
      def latest_version_resolvable_with_full_unlock?
        false
      end

      sig { override.returns(T::Array[Dependabot::Dependency]) }
      def updated_dependencies_after_full_unlock
        raise NotImplementedError
      end

      sig { returns(T.nilable(String)) }
      def fetch_latest_version
        current_sha = dependency.version
        return nil unless current_sha

        source_url = dependency.source_details&.fetch(:url, nil)
        return nil unless source_url

        # Check age of the pinned commit
        age_in_seconds = Time.now.to_i - commit_date(source_url, current_sha).to_i

        # If not older than ~2 months (60 days), remain at current version
        return current_sha if age_in_seconds < 60 * 24 * 60 * 60

        # Fetch latest commit on default branch
        fetcher = GitMetadataFetcher.new(url: source_url, credentials: credentials)
        head_commit = fetcher.head_commit_for_ref("HEAD")

        head_commit || current_sha
      end

      sig { params(url: String, sha: String).returns(Time) }
      def commit_date(url, sha)
        Dependabot::SharedHelpers.in_a_temporary_directory do
          command = "git clone --bare #{Dependabot::SharedHelpers.escape_command(url)} ."
          Dependabot::SharedHelpers.run_shell_command(command)

          date_str = Dependabot::SharedHelpers.run_shell_command("git show -s --format=%cI #{sha}")
          Time.parse(date_str)
        end
      rescue StandardError => e
        Dependabot.logger.error("Failed to determine commit date for #{url} at #{sha}: #{e}")
        Time.at(0)
      end
    end
  end
end

Dependabot::UpdateCheckers
  .register("metadata", Dependabot::Metadata::UpdateChecker)
