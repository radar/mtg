module Magic
  module Effects
    class MoveCardZone < TargetedEffect
      attr_reader :from, :to, :placement

      def initialize(from:, to:, placement: 0, **args)
        super(**args)
        @target = target
        @from = from
        @to = if to.hand? || to.library? || to.graveyard?
          owner = target.owner
          to.hand? ? owner.hand : (to.library? ? owner.library : owner.graveyard)
        else
          to
        end
        @placement = placement
      end

      def inspect
        "#<Effects::MoveCardZone target:#{target.name} from:#{from&.name} to:#{to.name}>"
      end

      def resolve!
        return if game.defer_departure?(self)

        announce_departure!
        commit_move!
        announce_entry!
      end

      def announce_departure!
        game.payment_transaction&.irreversible! if to.library? || (from&.library? && !to.stack?)
        if from
          game.notify!(
            Events::CardLeavingZoneTransition.new(
              target,
              from: from,
              to: to
            )
          )
        end
      end

      def commit_move!
        from&.remove(target)
        target.zone = to
        unless to.battlefield?
          to.add(target, placement)
        end
      end

      def announce_entry!
        game.notify!(
          Events::CardEnteredZone.new(
            target,
            from: from,
            to: to
          )
        )
      end
    end
  end
end
