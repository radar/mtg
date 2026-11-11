# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "~ deals 3 damage to any target." / "~ deals 1 damage to each opponent."
      class DealDamage < Data.define(:amount, :targets)
        include Effect

        LINE = /\A(?:~|[Ii]t) deals (?<amount>\d+|\w+) damage to (?<targets>[\w ]+?)\.?\z/
        TARGETS = {
          "any target" => "game.any_target",
          "target player or planeswalker" => "game.players + battlefield.planeswalkers",
          "target creature" => "battlefield.creatures",
          "target player" => "game.players",
          "target creature or planeswalker" => "battlefield.creatures + battlefield.planeswalkers"
        }.freeze
        # "each creature target player controls": the player is the target.
        PLAYER_CREATURES = "each creature target player controls"
        # Not targeted: who is dealt damage -> Ruby for the recipients.
        UNTARGETED = {
          "each opponent" => "game.opponents(controller)",
          "you" => "[controller]",
          "that player" => "[that_player]",
          "each player" => "game.players",
          "each creature" => "battlefield.creatures",
          "each creature without flying" => "battlefield.creatures.reject(&:flying?)",
          "each creature with flying" => "battlefield.creatures.select(&:flying?)",
          "each creature and each player" => "(battlefield.creatures + game.players)",
          "each opponent and each creature they control" =>
            "game.opponents(controller).flat_map { |o| [o] + o.creatures.to_a }",
          "each creature and planeswalker your opponents control" =>
            "game.opponents(controller).flat_map { |o| o.creatures.to_a + o.planeswalkers.to_a }"
        }.freeze

        # "~ deals damage equal to twice the number of creatures you control to target creature."
        EQUAL_TO = /\A(?:~|[Ii]t) deals damage equal to (?<what>.+?) to (?<targets>[\w ]+?)\.?\z/
        # "it deals damage to target creature an opponent controls equal to the number of Goblins you control." (Volley Veteran)
        EQUAL_TO_AFTER = /\A(?:~|[Ii]t) deals damage to (?<targets>[\w ]+?) equal to (?<what>[^.]+?)\.?\z/

        def self.parse(text)
          [EQUAL_TO, EQUAL_TO_AFTER].each do |pattern|
            next unless (m = pattern.match(text)) && !m[:what].match?(/\Aits power\z/)
            next unless TARGETS.key?(m[:targets]) || creature_target(m[:targets])
            next unless (count = Count.parse(m[:what], this: Effect::THIS))

            return new(amount: "(#{count})", targets: m[:targets])
          end
          return unless (m = LINE.match(text)) && (TARGETS.key?(m[:targets]) || UNTARGETED.key?(m[:targets]) || m[:targets] == PLAYER_CREATURES || creature_target(m[:targets]))

          # A bare X is the spell's own X (its {X} cost or the X it blighted): `Cast#resolve!` passes it.
          return new(amount: "value_for_x", targets: m[:targets]) if m[:amount] == "X" && !Number.x_bound?

          new(amount: Number.parse(m[:amount]), targets: m[:targets])
        end

        def uses_x? = amount == "value_for_x"

        # "target tapped creature", "target creature with flying": a creature qualified the
        # way PermanentTarget knows.
        def self.creature_target(text)
          match = /\A#{PermanentTarget::PATTERN}\z/.match(text)
          match if match && PermanentTarget.creature?(match) && !match[:up_to]
        end

        def target_choices
          return "game.players" if targets == PLAYER_CREATURES

          TARGETS[targets] || ((match = self.class.creature_target(targets)) && PermanentTarget.choices(match))
        end

        def resolve_call
          return "target.creatures.each { deal_damage #{amount}, to: _1 }" if targets == PLAYER_CREATURES
          return "#{UNTARGETED[targets]}.each { deal_damage #{amount}, to: _1 }" if UNTARGETED.key?(targets)

          "deal_damage #{amount}, to: target"
        end
      end
    end
  end
end
