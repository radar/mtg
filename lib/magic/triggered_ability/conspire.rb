module Magic
  class TriggeredAbility
    # Conspire (rule 702.78): "When you cast this spell, if its conspire cost was paid, copy it. If the copy is a
    # permanent spell, it becomes a token copy of that permanent. You may choose new targets for the copy."
    class Conspire < CastThisSpell
      def call
        if actor.permanent?
          Permanent.token_copy(game: game, owner: controller, card: actor)
        else
          Magic::CopyEffect.resolve_with_choice!(actor: actor, receiver: actor, targets: cast_targets, copies: 1)
        end
      end
    end
  end
end
