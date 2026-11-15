# frozen_string_literal: true

module Magic
  class CardParser
    # What `Effects::CreateToken` and `Effects::CreatePredefinedToken` share: who creates the tokens and how many.
    #
    # Who ("<who> creates ..." / "You create ..." / "Create ..."):
    #   "Target player" / "Target opponent" -> a target, `controller: target`
    #   "Its controller" / "Its owner"      -> the earlier effect's target's controller / owner (a spell on the stack and
    #                                          a permanent both answer `controller`; a card in a graveyard, `owner`)
    #   "Each player" / "Each opponent"     -> one `create_token` per player
    #
    # How many: the amount word ("two", "X", "a number of"), then a count from `Count`, either after the token
    # ("... token for each <count>", "a number of ... tokens equal to <count>") or before it ("For each <count>,
    # create ..."). "for each" multiplies the amount ("two ... for each" is twice the count).
    module TokenCreation
      WHO = /(?:(?<who>Target player|Target opponent|Its controller|Its owner|Each player|Each opponent) creates|(?:You create|[Cc]reate))/
      # "For each opponent, create ..." / "For each opponent, you create ...".
      LEAD = /(?:For each (?<each>[^,]+), (?:you )?create)/
      # Goes last in an effect's LINE, before the final period.
      TAIL = /(?<tail> for each [^.]+| equal to [^.]+)?/

      TARGETED = { "target player" => "game.players", "target opponent" => "game.opponents(controller)" }.freeze
      EARLIER = { "its controller" => "target.controller", "its owner" => "target.owner" }.freeze
      EACH = { "each player" => "game.players", "each opponent" => "game.opponents(controller)" }.freeze

      # The amount as an Integer or Ruby, or nil when the count isn't one `Count` knows. `word` is the amount word
      # (nil for "a"/"an" left out of the pattern), `tail` the "for each ..."/"equal to ..." after the token, `each` the
      # leading "For each <count>," clause.
      def self.amount(word, tail: nil, each: nil)
        tail = tail.to_s.strip
        return if each && !tail.empty?
        return if word == "a number of" && !tail.start_with?("equal to")

        if each
          n = Number.parse(word || "a")
          return unless n.is_a?(Integer) && (count = Count.parse(each, this: Effect::THIS))

          return n == 1 ? count : "#{n} * #{count}"
        end
        # A spell's own X (Decree of Justice): see EffectList#spell_source.
        return "value_for_x" if tail.empty? && word == "X" && !Number.x_bound?
        return Number.parse(word || "a") if tail.empty?

        count = Count.parse(tail.sub(/\A(?:for each|equal to) /, ""), this: Effect::THIS) or return
        if tail.start_with?("for each")
          n = Number.parse(word || "a")
          return unless n.is_a?(Integer)

          n == 1 ? count : "#{n} * #{count}"
        elsif word == "a number of"
          count
        end
      end

      def self.who(match) = match[:who]&.downcase

      def self.target_choices(who) = TARGETED[who]

      def self.earlier_target?(who) = EARLIER.key?(who)

      # The `create_token(...)` call (or one per player) for `args`, the token's own arguments.
      def self.call(args, who)
        if (players = EACH[who])
          return "#{players}.each { |player| create_token(#{[*args, 'controller: player'].join(', ')}) }"
        end

        controller = EARLIER[who] || ("target" if TARGETED.key?(who))
        "create_token(#{[*args, ("controller: #{controller}" if controller)].compact.join(', ')})"
      end
    end
  end
end
