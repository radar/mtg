# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Players can't draw cards or gain life." (Mornsong Aria): the `prevents_drawing?` and
      # `prevents_life_gain?` static-ability hooks.
      class PlayersCantDrawOrGainLife < Data.define
        include Rule

        LINE = /\APlayers can't draw cards or gain life\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "NoDrawingOrLifeGain"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def prevents_drawing?(_player) = true

              def prevents_life_gain?(_player) = true
            end
          RUBY
        end
      end
    end
  end
end
