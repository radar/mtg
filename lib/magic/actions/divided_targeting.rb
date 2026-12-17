module Magic
  module Actions
    # Shared by actions whose ability divides an amount among its targets ("2 damage divided as you choose among one or
    # two targets", "3 damage divided as you choose among one, two, or three targets"). The ability defines
    # `divided_amount` and `max_divided_targets`; the division is chosen on activation as `distribution: { target => amount }`.
    # `Actions::Cast` uses it too, for a spell that divides ("Distribute three +1/+1 counters among one, two, or three
    # target creatures"): there the card itself is the `divided_source`.
    module DividedTargeting
      # A single target takes the whole amount by default. Returns the distribution to store, or nil when the ability
      # doesn't divide an amount.
      def divided_distribution(targets, distribution)
        return unless divided_source.respond_to?(:divided_amount)

        distribution ||= { targets.first => divided_source.divided_amount } if targets.size == 1
        validate_distribution!(targets, distribution)
        distribution
      end

      def validate_distribution!(targets, distribution)
        valid = distribution &&
          distribution.keys.sort_by(&:object_id) == targets.sort_by(&:object_id) &&
          targets.size.between?(1, divided_source.max_divided_targets) &&
          distribution.values.all?(&:positive?) &&
          distribution.values.sum == divided_source.divided_amount
        return if valid

        raise "#{divided_source.class} must divide #{divided_source.divided_amount} among 1 to #{divided_source.max_divided_targets} different targets, at least 1 each: #{distribution.inspect}"
      end

      def copy_distribution
        @distribution && targets.map { @distribution.fetch(_1) }
      end

      private

      def divided_source = ability
    end
  end
end
