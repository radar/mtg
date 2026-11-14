module Magic
  module Tokens
    # "{T}, Sacrifice this artifact: Exile the top card of your library. You may play that card this turn. Activate
    # only as a sorcery."
    Junk = Token.create("Junk") do
      type T::Artifact, "Junk"
      power 0
      toughness 0

      def activated_abilities = [self.class::Rummage]
    end

    Junk.const_set(:Rummage, Class.new(ActivatedAbility) do
      costs "{T}, Sacrifice {this}"
      activate_only_as_sorcery

      def resolve!
        return unless (top = controller.library.first)

        exile_target top
        game.play_permissions.grant_until_end_of_turn(card: top, player: controller)
      end
    end)
  end
end
