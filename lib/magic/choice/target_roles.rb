module Magic
  class Choice
    # 115.3. Distinct occurrences of "target" may designate the same object.
    class TargetRoles < Targeted
      def multi_target? = true
      def single_target? = false
      def choice_amount = pools.size

      def choices_for(index)
        pools.fetch(index).select { Targetable.targetable_by?(_1, source: actor, controller: chooser) }
      end

      def choices
        lists = pools.each_index.map { choices_for(_1) }
        lists.any?(&:empty?) ? [] : lists.flatten.uniq
      end

      def targets_legal?(targets)
        targets.size == choice_amount && targets.each_with_index.all? { |target, index| choices_for(index).include?(target) }
      end

      # Slot restrictions have already been rechecked individually.
      def check_target_roles(checked) = checked
    end
  end
end
