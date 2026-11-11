# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a Treasure token." / "Create two Food tokens." / "Create a Clue
      # token." / "Target player creates two Treasure tokens." Uses the engine's shared
      # token classes (Magic::Tokens).
      class CreatePredefinedToken < Data.define(:amount, :token, :who, :tapped)
        include Effect

        TOKENS = ["Treasure", "Food", "Clue", "Spellgorger Weird", "Mutavault"].freeze
        SPAWN = '0/1 colorless Eldrazi Spawn creature tokens? with "Sacrifice this token: Add \{C\}\."'
        LINE = /\A(?:(?<who>Target player|Target opponent|Its controller) creates|Create) (?<amount>\d+|\w+) (?<tapped>tapped )?(?:(?<token>#{TOKENS.join('|')}) tokens?|(?<spawn>#{SPAWN}))\.?\z/

        def initialize(amount:, token:, who: nil, tapped: false) = super

        def self.parse(text)
          # "Investigate." is a keyword action for "Create a Clue token."
          text = "Create a Clue token." if text.match?(/\Ainvestigate\.?\z/i)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), token: m[:token]&.delete(" ") || "EldraziSpawn", who: m[:who]&.downcase, tapped: !m[:tapped].nil?)
        end

        def target_choices = { "target player" => "game.players", "target opponent" => "game.opponents(controller)" }[who]

        # "Its controller creates ..." (An Offer You Can't Refuse): the controller of the earlier effect's target.
        def earlier_target? = who == "its controller"

        def resolve_call
          args = ["token: Tokens::#{token}"]
          args << "amount: #{amount}" unless amount == 1
          args << (earlier_target? ? "controller: target.player" : "controller: target") if who
          args << "enters_tapped: true" if tapped
          "create_token(#{args.join(', ')})"
        end
      end
    end
  end
end
