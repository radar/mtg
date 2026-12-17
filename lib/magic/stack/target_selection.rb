module Magic
  class Stack
    # 115.7. Validate every changed slot against the original spell or ability.
    module TargetSelection
      def choices_for(index)
        target_groups.each do |object, slots|
          if index < slots.length
            return object.choices_for(index) if object.is_a?(Choice::TargetRoles)
            return object.choices if object.is_a?(Choice::Targeted)
            return [] unless object.respond_to?(:target_choices)
            pools = object.method(:target_choices).arity == 1 ? object.target_choices(controller) : object.target_choices
            pool = object.respond_to?(:multi_target?) && object.multi_target? ? pools[index] : pools
            return [] unless pool
            return pool.select { Targetable.targetable_by?(_1, source: target_source, controller: controller, spell: spell?) }
          end
          index -= slots.length
        end
        []
      end

      def validate_targets!(selected)
        raise ArgumentError, "Keep the original target count" unless selected.size == targets.size
        selected.each_with_index do |target, index|
          next if target.equal?(targets[index])
          raise ArgumentError, "Illegal replacement target" unless target && choices_for(index).include?(target)
        end
        offset = 0
        target_groups.each do |object, slots|
          proposed = selected.slice(offset, slots.size)
          offset += slots.size
          next if proposed == slots

          distinct = object.is_a?(Choice::Targeted) && !object.is_a?(Choice::TargetRoles)
          distinct ||= object.respond_to?(:distinct_targets?) && object.distinct_targets?
          distinct ||= object.respond_to?(:divided_amount) || object.respond_to?(:max_targets)
          distinct ||= object.respond_to?(:targets_equal_x?) && object.targets_equal_x?
          if distinct && proposed.compact.uniq.size != proposed.compact.size
            raise ArgumentError, "Choose different targets"
          end
          if object.respond_to?(:targets_legal?) && !object.targets_legal?(proposed)
            raise ArgumentError, "Illegal target combination"
          end
        end
      end
    end
  end
end
