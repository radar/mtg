module Magic
  module Cards
    ArcaneBombardment = Enchantment("Arcane Bombardment") do
      cost "{4}{R}{R}"
    end

    class ArcaneBombardment < Enchantment
      class SpellCastTrigger < TriggeredAbility::SpellCast
        def should_perform?
          you? && (spell.instant? || spell.sorcery?) && !actor.triggered_once_this_turn?(SpellCastTrigger)
        end

        def call
          actor.trigger_once_this_turn!(SpellCastTrigger)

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
