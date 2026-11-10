# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As an additional cost to cast ~, sacrifice a creature." / "..., discard a card." ->
      # `additional_costs` with Costs::Sacrifice (pay with `pay_sacrifice(permanent)` on the Cast) or
      # Costs::Discard (`pay_discard(card)`). Behold is BeholdCost's.
      class AdditionalCost < Data.define(:verb, :type)
        include Rule

        TYPES = %w[creature artifact land enchantment].freeze
        LINE = /\AAs an additional cost to cast ~, (?:(?<discard>discard a card)|sacrifice an? (?<type>(?:#{TYPES.join('|')})(?: or (?:#{TYPES.join('|')}))?))\.?\z/
        # "sacrifice a creature or sacrifice a modified creature" (Lethal Throwdown) is just "sacrifice a creature":
        # the modified one is a subset. Whether it was modified is remembered by Costs::Sacrifice.
        MODIFIED = /\AAs an additional cost to cast ~, sacrifice a creature or sacrifice a modified creature\.?\z/

        def self.parse(line)
          line = "As an additional cost to cast ~, sacrifice a creature." if MODIFIED.match?(line)
          return unless (m = LINE.match(line))

          m[:discard] ? new(verb: :discard, type: nil) : new(verb: :sacrifice, type: m[:type])
        end

        def body_source
          # A card in hand has no controller yet; whoever casts it is its owner.
          cost = if verb == :discard
                   "Costs::Discard.new(controller || owner)"
                 elsif type.include?(" or ")
                   # "an artifact or creature": any permanent of either type.
                   tests = type.split(" or ").map { "_1.type?(#{_1.capitalize.inspect})" }.join(" || ")
                   "Costs::Sacrifice.new(self, (controller || owner).permanents.select { #{tests} })"
                 else
                   "Costs::Sacrifice.new(self, (controller || owner).#{Count::YOUR_PERMANENTS.fetch(type)})"
                 end
          "# #{verb == :discard ? 'Discard a card' : "Sacrifice #{type.match?(/\A[aeiou]/) ? 'an' : 'a'} #{type}"} as an additional cost to cast this card.\ndef additional_costs\n  [#{cost}]\nend\n"
        end
      end
    end
  end
end
