module Magic
  module Cards
    ArcaneBombardment = Enchantment("Arcane Bombardment") do
      cost "{4}{R}{R}"
    end

    class ArcaneBombardment < Enchantment
      class SpellCastTrigger < TriggeredAbility::SpellCast
        include TriggeredAbility::TriggersOnceEachTurn

        def should_perform?
          you? && (spell.instant? || spell.sorcery?)
        end

        def call
          candidates = controller.graveyard.select { |card| card.instant? || card.sorcery? }
          return if candidates.empty?

          chosen = candidates.sample
          chosen.exile!
          actor.exiled_cards << chosen

          actor.exiled_cards.each { |card| game.choices.add(Magic::Choice::MayCastCopy.new(actor: actor, card: card)) }
        end
      end

      def event_handlers
        { Events::SpellCast => SpellCastTrigger }
      end
    end
  end
end
