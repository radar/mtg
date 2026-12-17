module Magic
  module Effects
    class MovePermanentZone < TargetedEffect
      attr_reader :from, :to, :permanent

      def initialize(from:, to:, **args)
        super(**args)
        @permanent = target
        @from = from
        @to = to
      end

      def inspect
        "#<Effects::MovePermanentZone permanent:#{target.name} from:#{from&.name} to:#{to.name}>"
      end

      def resolve!
        return if game.defer_departure?(self)

        announce_departure!
        commit_move!
        announce_entry!
      end

      def announce_departure!
        if to.battlefield?
          game.notify!(
            Events::WillEnterTheBattlefield.new(
              target,
              from: from,
              to: to,
            )
          )
        end

        game.notify!(*leaving_zone_notifications(from: from, to: to))
        target.move_other_components!(to) if from&.battlefield? && !to.battlefield?
      end

      def commit_move!
        if from&.battlefield?
          game.unsubscribe(target)
          # An Aura or Equipment that leaves stops affecting its host. `attached_to` is
          # kept, so its leaves-the-battlefield triggers still know what it was on.
          if target.respond_to?(:attached_to)
            target.attached_to&.attachments&.delete(target)
            # Control granted by the Aura ("You control enchanted permanent.") ends with it.
            host = target.attached_to
            host.attachment_removed!(target) if host.respond_to?(:attachment_removed!) && host.zone&.battlefield? && !game.leaving_together?(host)
          end
        end

        from&.remove(target)

        target.zone = to
        if to.battlefield?
          to.add(target)
          game.subscribe(target)
          target.apply_continuous_effects!
        end
      end

      def announce_entry!
        game.notify!(*entering_zone_notifications(from: from, to: to))

        target.return_cards_exiled_until_leaves! if from&.battlefield? && !to.battlefield? && target.respond_to?(:return_cards_exiled_until_leaves!)
      end

      def leaving_zone_notifications(from:, to:)
        Events::PermanentLeavingZoneTransition.new(
          target,
          from: from,
          to: to
        )
      end

      def entering_zone_notifications(from:, to:)
        Events::PermanentEnteredZoneTransition.new(
          target,
          from: from,
          to: to
        )
      end
    end
  end
end
