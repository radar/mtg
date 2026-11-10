module Magic
  module Cards
    class Grapeshot < Sorcery
      card_name "Grapeshot"
      cost generic: 1, red: 1
      keywords :storm

      def target_choices
        game.any_target
      end

      def resolve!(target:)
        deal_damage(1, to: target)
      end
    end
  end
end
