# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "It deals 3 damage divided as you choose among one, two, or three targets." (Mogg Mob). Only in activated
      # abilities: the targets and the division are chosen on activation, as
      # `a.targeting(p2, bears, distribution: { p2 => 1, bears => 2 })` (see Actions::DividedTargeting). The generated
      # ability gets `divided_amount`, `max_divided_targets` and `resolve!(distribution:)`.
      #
      # "~ deals 8 damage divided as you choose among any number of target creatures and/or planeswalkers." (Chandra,
      # Flameshaper): "any number" is at most one target per point of damage, since each target takes at least 1.
      class DealDividedDamage < Data.define(:amount, :max_targets, :choices)
        include Effect

        LINE = /\A(?:~|[Ii]t) deals (?<amount>\d+|\w+) damage divided as you choose among (?:(?<targets>one(?:, two,? or three| or two)?) targets?|any number of (?<kinds>targets|target creatures and\/or planeswalkers))\.?\z/
        MAX = { "one" => 1, "one or two" => 2, "one, two, or three" => 3, "one, two and three" => 3 }.freeze
        KINDS = { "targets" => "game.any_target", "target creatures and/or planeswalkers" => "(battlefield.creatures + battlefield.planeswalkers)" }.freeze

        def self.parse(text)
          return unless (m = LINE.match(text))

          amount = Number.parse(m[:amount])
          return new(amount:, max_targets: amount, choices: KINDS.fetch(m[:kinds])) if m[:kinds]

          new(amount:, max_targets: MAX.fetch(m[:targets].sub(", two or three", ", two, or three")), choices: "game.any_target")
        end

        def divided? = true

        def target_choices = choices

        def definitions = "def divided_amount = #{amount}\n\ndef max_divided_targets = #{max_targets}\n"

        # A target that left the battlefield is skipped; the rest still take their damage.
        def resolve_call
          "distribution.each do |target, damage|\n  next if target.is_a?(Permanent) && target.zone.nil?\n\n  deal_damage damage, to: target\nend"
        end
      end
    end
  end
end
