module Magic
  class Choice
    # "Remove any number of counters from target creature you control." The controller picks how many counters of
    # each type to remove. Answer with `counters: { Counters::Plus1Plus1 => 2 }` (or `skip_choice!` for none).
    class RemoveAnyCounters < Choice
      attr_reader :target

      def initialize(actor:, target:)
        @target = target
        super(actor: actor)
      end

      def chooser = controller

      # The counter types on the target with how many of each it has.
      def choices = target.counters.group_by(&:class).transform_values(&:count)

      def prompt = "Remove any number of counters from #{target.name}"

      def resolve!(counters:)
        available = choices
        counters.each do |type, amount|
          next unless amount.positive?
          raise ArgumentError, "#{target.name} has too few #{type.name.split("::").last} counters" if amount > available.fetch(type, 0)

          remove_counters type, from: target, amount: amount
        end
      end
    end
  end
end
