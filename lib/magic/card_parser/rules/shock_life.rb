# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As this land enters, you may pay 3 life. If you don't, it enters tapped." (a spell // land back face)
      class ShockLife < Data.define(:life)
        include Rule

        LINE = /\AAs (?:this land|~) enters, you may pay (?<life>\d+) life\. If you don't, it enters tapped\.?\z/

        def self.parse(line)
          new(life: $~[:life].to_i) if LINE.match(line)
        end

        def kinds = %i[land]
        def body_source = "def shock_life = #{life}\n"
      end
    end
  end
end
