# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Create a Treasure token." / "Create two Food tokens." / "Create a Clue
      # token." / "Target player creates two Treasure tokens." Uses the engine's shared
      # token classes (Magic::Tokens).
      class CreatePredefinedToken < Data.define(:amount, :token, :who, :tapped)
        include Effect

        TOKENS = ["Treasure", "Food", "Clue", "Spellgorger Weird", "Mutavault", "Powerstone", "Blood", "Mutagen", "Lander", "Junk", "Map", "Gold", "Shard"].freeze
        SPAWN = '0/1 colorless Eldrazi Spawn creature tokens? with "Sacrifice this token: Add \{C\}\."'
        # "For each land you control, create a Treasure token." (Brass's Bounty) / "Create a Food token for each creature
        # you control." / "Create a number of Food tokens equal to the number of opponents you have." / "Each player
        # creates a Treasure token.": who and how many are `TokenCreation`'s, the count taken on resolution.
        LINE = /\A(?:#{TokenCreation::LEAD}|#{TokenCreation::WHO}) (?<amount>a number of|\d+|\w+) (?<tapped>tapped )?(?:(?<token>#{TOKENS.join('|')}) tokens?|(?<spawn>#{SPAWN}))#{TokenCreation::TAIL}\.?\z/

        def initialize(amount:, token:, who: nil, tapped: false) = super

        def self.parse(text)
          # "Investigate." is a keyword action for "Create a Clue token."
          text = "Create a Clue token." if text.match?(/\Ainvestigate\.?\z/i)
          return unless (m = LINE.match(text))

          amount = TokenCreation.amount(m[:amount], tail: m[:tail], each: m[:each]) or return
          new(amount:, token: m[:token]&.delete(" ") || "EldraziSpawn", who: TokenCreation.who(m), tapped: !m[:tapped].nil?)
        end

        def target_choices = TokenCreation.target_choices(who)

        # "Its controller creates ..." (An Offer You Can't Refuse, Get Lost): from the earlier effect's target.
        def earlier_target? = TokenCreation.earlier_target?(who)

        def resolve_call
          args = ["token: Tokens::#{token}"]
          args << "amount: #{amount}" unless amount == 1
          args << "enters_tapped: true" if tapped
          TokenCreation.call(args, who)
        end
      end
    end
  end
end
