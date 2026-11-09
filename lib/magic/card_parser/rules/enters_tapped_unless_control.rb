# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ enters tapped unless you control a Forest." (a basic land type)
      class EntersTappedUnlessControl < Data.define(:land_type)
        include Rule

        LINE = /\A~ enters(?: the battlefield)? tapped unless you control an? (?<type>Plains|Island|Swamp|Mountain|Forest)\.?\z/

        def self.parse(line)
          new(land_type: $~[:type]) if LINE.match(line)
        end

        def body_source = "def enters_tapped? = controller.permanents.by_any_type(#{land_type.inspect}).none?\n"
      end
    end
  end
end
