module Magic
  class TriggeredAbility
    # "When that mana is spent to cast a red instant or sorcery spell, copy that spell and you may choose new targets for
    # the copy." (Pyromancer's Goggles, via `ManaRestriction::CopyColoredInstantOrSorcery`). The mana's source remembers
    # each spell its mana paid for (`state[:copy_when_mana_spent]`) and, for the rest of the turn, has this trigger, which
    # copies a remembered spell once it is cast. Mana from two activations makes two copies.
    class CopyWhenManaSpent < SpellCast
      KEY = :copy_when_mana_spent

      def self.remember(source, spell)
        source.state[KEY] = Array(source.state[KEY]) + [spell]
        source.register_turn_trigger(Events::SpellCast, self) unless Array(source.state[:"#{KEY}_registered_turn"]).include?(source.game.current_turn.number)
        source.state[:"#{KEY}_registered_turn"] = [source.game.current_turn.number]
      end

      def should_perform?
        pending = Array(actor.state[KEY])
        return false unless pending.include?(spell)

        actor.state[KEY] = pending - [spell]
        @copies = pending.count(spell)
        true
      end

      def call
        Magic::CopyEffect.resolve_with_choice!(actor: spell, receiver: spell, targets: event.targets, copies: @copies || 1)
      end
    end
  end
end
