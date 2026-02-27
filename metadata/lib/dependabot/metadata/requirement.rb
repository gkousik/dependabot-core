# typed: strong
# frozen_string_literal: true

require "dependabot/requirement"
require "dependabot/utils"

module Dependabot
  module Metadata
    class Requirement < Dependabot::Requirement
    end
  end
end

Dependabot::Utils
  .register_requirement_class("metadata", Dependabot::Metadata::Requirement)
