module Magic
  module Actions
    module ResolutionTargets
      # 707.10c. Unchanged slots keep the original object's identity,
      # including a card that has since changed zones.
      def copy_target_slots(original, selected)
        versions = original.target_versions
        @target_versions = selected.each_with_index.map do |target, index|
          if target.equal?(original.targets[index])
            versions[index]
          elsif target.is_a?(Card)
            target.zone_version
          end
        end
        @targets = selected.dup
      end

      protected

      def target_versions = @target_versions || []

      private

      # Cards reuse the same Ruby object across zones. A card returning to its
      # original zone is a new object for targeting purposes (400.7).
      def remember_targets(targets)
        @targets = targets
        @target_versions = targets.map { |target| target.zone_version if target.is_a?(Card) }
      end

      # Rule 608.2b. Keep distinct roles in their original slots. For a list
      # of equivalent targets, only pass the remaining objects to the effect.
      def legal_targets_at_resolution(receiver)
        return [] if targets.empty?

        indexed = receiver.respond_to?(:multi_target?) && receiver.multi_target?
        checked = targets.each_with_index.map do |target, index|
          next unless target
          next if target.is_a?(Card) && target.zone_version != @target_versions[index]

          target if yield(target, indexed ? index : nil)
        end
        return checked.compact unless indexed

        # Some restrictions relate the targets to each other (different controllers).
        # A missing target alone must not invalidate the survivors.
        if receiver.respond_to?(:check_target_roles)
          receiver.check_target_roles(checked)
        elsif checked.all? && receiver.respond_to?(:targets_legal?) && !receiver.targets_legal?(checked)
          []
        else
          checked
        end
      end
    end
  end
end
