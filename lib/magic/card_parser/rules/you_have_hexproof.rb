# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You have hexproof." (Crystal Barricade): a static ability answering `grants_player_hexproof?`, which
      # `Player#hexproof?` reads, so the opponent's spells and abilities can't target the controller.
      class YouHaveHexproof < Data.define
        include Rule

        LINE = /\AYou have hexproof\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PlayerHexproof"

        def class_source(name)
          "class #{name} < StaticAbility\n  def grants_player_hexproof?(player) = player == controller\nend\n"
        end
      end
    end
  end
end
