module Magic
  class Choice
    # "For each player, you choose a creature that player controls. Then each player sacrifices all other creatures
    # they control that don't share a creature type with the chosen creature they control." (Winnowing.) One
    # choice per player with creatures, asked in turn; once all are made, everyone sacrifices the rest.
    class ChooseCreaturePerPlayerKeepSharingTypes < Targeted
      def initialize(actor:, players:, chosen: {})
        super(actor:)
        @players = players
        @chosen = chosen
      end

      def choices = @players.first.creatures

      def choice_amount = 1

      def resolve!(target:)
        chosen = @chosen.merge(@players.first => target)
        rest = @players.drop(1)
        if rest.any?
          game.choices.add(self.class.new(actor:, players: rest, chosen:))
        else
          sacrifice_the_rest(chosen)
        end
      end

      private

      def sacrifice_the_rest(chosen)
        chosen.each do |player, keep|
          types = Magic::Types::Creatures.values.select { keep.type?(_1) }
          player.creatures.each do |creature|
            next if creature == keep || types.any? { creature.type?(_1) }

            creature.sacrifice!
          end
        end
      end
    end
  end
end
