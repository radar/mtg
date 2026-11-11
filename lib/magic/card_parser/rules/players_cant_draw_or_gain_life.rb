# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Players can't draw cards or gain life." (Mornsong Aria) / "Players can't gain life." (Giant Cindermaw): the
      # `prevents_drawing?` and `prevents_life_gain?` static-ability hooks.
      class PlayersCantDrawOrGainLife < Data.define(:drawing)
        include Rule

        LINE = /\APlayers can't (?<draw>draw cards or )?gain life\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(drawing: !m[:draw].nil?)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = drawing ? "NoDrawingOrLifeGain" : "NoLifeGain"

        def class_source(name)
          draw = drawing ? "  def prevents_drawing?(_player) = true\n\n" : ""
          "class #{name} < StaticAbility\n#{draw}  def prevents_life_gain?(_player) = true\nend\n"
        end
      end
    end
  end
end
