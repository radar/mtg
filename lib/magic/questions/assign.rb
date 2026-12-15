# frozen_string_literal: true

module Magic
  module Questions
    # Assign some of `options` to `choices`, as `{ option => choice }`: which creatures attack which player or
    # planeswalker, which creatures block which attackers. An option left out of the answer isn't assigned at
    # all. Where an option may take more than one choice (`max_each` above 1: a creature that can block two
    # attackers), its value may be an Array of choices.
    #
    # Only the shape is checked here. Whether the assignment is legal for the game (menace, "can't attack
    # alone", flying) is the action's to decide when it applies the answer.
    class Assign < Question
      attr_reader :choices, :max_each

      def initialize(choices:, max_each: 1, **)
        super(**)
        @choices = choices.to_a.dup
        @max_each = max_each
      end

      # The answer as a flat list of `[option, choice]` pairs.
      def self.pairs(answer)
        answer.flat_map { |option, assigned| Array(assigned).map { |choice| [option, choice] } }
      end

      def invalid_reason(answer)
        return "expected a Hash of option => choice, got #{answer.inspect}" unless answer.is_a?(Hash)

        stray = answer.keys.reject { |option| option?(option) }
        return "#{stray.inspect} #{stray.size == 1 ? 'is' : 'are'} not among the options" if stray.any?

        answer.each do |option, assigned|
          assigned = Array(assigned)
          unknown = assigned.reject { |choice| choices.include?(choice) }
          return "#{unknown.inspect} #{unknown.size == 1 ? 'is' : 'are'} not among the choices" if unknown.any?
          return "#{option.inspect} can be assigned to at most #{max_each}" if assigned.size > max_each
          return "#{option.inspect} is assigned to the same choice twice" if assigned.uniq.size != assigned.size
        end

        nil
      end
    end
  end
end
