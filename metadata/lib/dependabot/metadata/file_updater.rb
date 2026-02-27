# typed: strong
# frozen_string_literal: true

require "sorbet-runtime"
require "dependabot/file_updaters"
require "dependabot/file_updaters/base"
require "dependabot/shared_helpers"
require "dependabot/file_updaters/vendor_updater"

module Dependabot
  module Metadata
    class FileUpdater < Dependabot::FileUpdaters::Base
      extend T::Sig

      sig do
        override
          .params(
            dependencies: T::Array[Dependabot::Dependency],
            dependency_files: T::Array[Dependabot::DependencyFile],
            credentials: T::Array[Dependabot::Credential],
            repo_contents_path: T.nilable(String),
            options: T::Hash[Symbol, T.untyped]
          )
          .void
      end
      def initialize(dependencies:, dependency_files:, credentials:, repo_contents_path: nil, options: {})
        super

        # Optional repo_contents_path
      end

      sig { override.returns(T::Array[Dependabot::DependencyFile]) }
      def updated_dependency_files
        updated_files = []

        if dependency_changed?(metadata_file)
          updated_files << updated_file(
            file: metadata_file,
            content: updated_metadata_content
          )
        end

        # Fetch the vendored files inside the same directory as METADATA if possible
        if repo_contents_path && directory
          update_vendored_files!

          vendor_updater.updated_files(base_directory: T.must(directory))
                        .each do |file|
            # VendorUpdater marks files as vendored_file: true
            updated_files << file
          end
        end

        raise "No files changed!" if updated_files.none?

        updated_files
      end

      private

      sig { params(file: Dependabot::DependencyFile).returns(T::Boolean) }
      def dependency_changed?(file)
        dependencies.any? { |dep| dep.previous_version != dep.version }
      end

      sig { override.void }
      def check_required_files
        raise "No METADATA!" unless metadata_file
      end

      sig { returns(Dependabot::DependencyFile) }
      def metadata_file
        @metadata_file ||= T.let(T.must(get_original_file(dependencies.first.name)), T.nilable(Dependabot::DependencyFile))
      end

      sig { returns(String) }
      def updated_metadata_content
        content = metadata_file.content
        dep = dependencies.first

        old_version = dep.previous_version
        new_version = dep.version

        content.gsub(/version:\s*"#{old_version}"/, %(version: "#{new_version}"))
      end

      sig { returns(T.nilable(String)) }
      def directory
        # This is the base directory of the ecosystem updates, e.g "/", etc.
        dependency_files.first&.directory
      end

      sig { returns(String) }
      def target_dir
        # This is the directory containing the specific METADATA file we are updating
        dir = File.dirname(metadata_file.name)
        dir = "" if dir == "."
        dir.sub(%r{^/}, "")
      end

      sig { returns(Dependabot::FileUpdaters::VendorUpdater) }
      def vendor_updater
        # Vendor updater's target_directory will be appended to base_directory inside its code
        Dependabot::FileUpdaters::VendorUpdater.new(
          repo_contents_path: repo_contents_path,
          vendor_dir: target_dir
        )
      end

      sig { void }
      def update_vendored_files!
        dep = dependencies.first
        source_url = dep.source_details&.fetch(:url, nil)
        new_version = dep.version

        return unless source_url && new_version

        target_path = Pathname.new(repo_contents_path).join(directory.to_s.sub(%r{^/}, ""), target_dir).to_s

        Dependabot::SharedHelpers.in_a_temporary_directory do |tmp_dir|
          command = "git clone #{Dependabot::SharedHelpers.escape_command(source_url)} dep_repo"
          Dependabot::SharedHelpers.run_shell_command(command)

          Dir.chdir("dep_repo") do
            Dependabot::SharedHelpers.run_shell_command("git checkout #{new_version}")
            FileUtils.rm_rf(".git")
          end

          Dir.glob(File.join(target_path, "*"), File::FNM_DOTMATCH).each do |file|
            basename = File.basename(file)
            next if %w(. .. METADATA).include?(basename)
            FileUtils.rm_rf(file)
          end

          source_files = Dir.glob("dep_repo/*", File::FNM_DOTMATCH) - ["dep_repo/.", "dep_repo/.."]
          FileUtils.cp_r(source_files, target_path)
        end
      end
    end
  end
end

Dependabot::FileUpdaters
  .register("metadata", Dependabot::Metadata::FileUpdater)
