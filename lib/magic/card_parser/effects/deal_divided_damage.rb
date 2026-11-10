# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "It deals 3 damage divided as you choose among one, two, or three targets." (Mogg Mob). Only in activated
      # abilities: the targets and the division are chosen on activation, as
      # `a.targeting(p2, bears, distribution: { p2 => 1, bears => 2 })` (see Actions::DividedTargeting). The generated
      # ability gets `divided_amount`, `max_divided_targets` and `resolve!(distribution:)`.
      class DealDividedDamage < Data.define(:amount, :max_targets)
        include Effect

        LINE = /\A(?:~|[Ii]t) deals (?<amount>\d+|\w+) damage divided as you choose among (?<targets>one(?:, two,? or three| or two)?) targets?\.?\z/
        MAX = { "one" => 1, "one or two" => 2, "one, two, or three" => 3, "one, two and three" => 3 }.freeze

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), max_targets: MAX.fetch(m[:targets].sub(", two or three", ", two, or three")))
        end

        def divided? = true

        def target_choices = "game.any_target"

        def definitions = "def divided_amount = #{amount}\n\ndef max_divided_targets = #{max_targets}\n"

        # A target that left the battlefield is skipped; the rest still take their damage.
        def resolve_call
          "distribution.each do |target, damage|\n  next if target.is_a?(Permanent) && target.zone.nil?\n\n  deal_damage damage, to: target\nend"
        end
      end
    end
  end
end
