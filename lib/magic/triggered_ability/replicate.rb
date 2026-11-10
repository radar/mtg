module Magic
  class TriggeredAbility
    # Replicate (rule 702.56): "When you cast this spell, if a replicate cost was paid for it, copy it for each time its
    # replicate cost was paid. You may choose new targets for the copies." `Actions::Cast` queues it with the count.
    class Replicate < CastThisSpell
      def initialize(event:, actor:, copies:)
        super(event: event, actor: actor)
        @copies = copies
      end

      def call
        Magic::CopyEffect.resolve_with_choice!(actor: actor, receiver: actor, targets: cast_targets, copies: @copies)
      end
    end
  end
end
