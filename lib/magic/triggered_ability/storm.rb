module Magic
  class TriggeredAbility
    # Storm (rule 702.40): "When you cast this spell, copy it for each other spell cast before it this turn. You may
    # choose new targets for the copies." The count is fixed as the spell is cast (702.40c), so it is read when the
    # trigger is created. The copies go on the stack when the trigger resolves, above the original spell.
    class Storm < CastThisSpell
      def initialize(event:, actor:)
        super
        @copies = actor.game.current_turn.spells_cast.count - 1
      end

      def should_perform? = @copies.positive?

      def call
        Magic::CopyEffect.resolve_with_choice!(actor: actor, receiver: actor, targets: cast_targets, copies: @copies)
      end
    end
  end
end
