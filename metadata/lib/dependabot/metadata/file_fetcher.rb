# typed: strong
# frozen_string_literal: true

require "sorbet-runtime"
require "dependabot/file_fetchers"
require "dependabot/file_fetchers/base"

module Dependabot
  module Metadata
    class FileFetcher < Dependabot::FileFetchers::Base
      extend T::Sig

      sig { override.params(filenames: T::Array[String]).returns(T::Boolean) }
      def self.required_files_in?(filenames)
        filenames.any? { |f| f.end_with?("METADATA") }
      end

      sig { override.returns(String) }
      def self.required_files_message
        "Repo must contain a METADATA file"
      end

      sig { override.returns(T::Array[Dependabot::DependencyFile]) }
      def fetch_files
        fetched_files = []

        # Clone the repository locally so we can find all METADATA files recursively
        repo_dir = clone_repo_contents

        # Find all METADATA files in the cloned repository under the configured directory
        search_dir = Pathname.new(File.join(repo_dir, directory)).cleanpath.to_s

        Dir.glob(File.join(search_dir, "**", "METADATA")).each do |path|
          filename = Pathname.new(path).relative_path_from(Pathname.new(search_dir)).to_s

          file = fetch_file_from_host(filename)
          fetched_files << file if file
        end

        fetched_files
      end
    end
  end
end

Dependabot::FileFetchers
  .register("metadata", Dependabot::Metadata::FileFetcher)
