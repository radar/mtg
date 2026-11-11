# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent sacrifices a creature of their choice." / "Each opponent
      # sacrifices a creature or planeswalker." Each opponent is asked in turn, and
      # skipped if they have nothing to sacrifice.
      #
      # "Each player sacrifices a nontoken creature of their choice." is the same with every player
      # (the controller included) and only nontoken permanents as candidates.
      #
      # "... a creature or planeswalker with the greatest mana value among creatures and planeswalkers they control"
      # (Flare of Malice) narrows each player's candidates to the permanents tied for the highest mana value.
      #
      # "Each player sacrifices thirteen creatures of their choice." (Blasphemous Edict): a player with that many or
      # fewer sacrifices them all at once; one with more picks exactly that many (`resolve!(targets: [...])`).
      class EachOpponentSacrifices < Data.define(:permanent_types, :each_player, :nontoken, :greatest, :amount)
        include Effect

        def initialize(permanent_types:, each_player: false, nontoken: false, greatest: false, amount: 1) = super

        TYPES = %w[creature planeswalker artifact enchantment land].freeze
        TYPE_LIST = /(?:#{TYPES.join('|')})(?: or (?:#{TYPES.join('|')}))*/
        LINE = /\AEach (?<who>opponent|player) sacrifices (?:an?|(?<amount>\d+|#{Number::WORDS.join('|')})) (?<nontoken>nontoken )?(?<types>#{TYPE_LIST})s?(?: of their choice)?(?<greatest> with the greatest mana value among [a-z, ]+ they control)?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          amount = $~[:amount] ? Number.parse($~[:amount]) : 1
          # "a creature" is singular, "two creatures" plural; "or" lists stay singular.
          return if amount > 1 && $~[:types].include?(" or ")

          new(permanent_types: $~[:types].downcase.split(" or ").map(&:capitalize), each_player: $~[:who].downcase == "player",
              nontoken: !$~[:nontoken].nil?, greatest: !$~[:greatest].nil?, amount:)
        end

        def definitions
          <<~RUBY
            class SacrificeChoice < Magic::Choice::Targeted
              def initialize(actor:, player:)
                @player = player
                super(actor: actor)
              end

              def chooser = @player
              def targets? = false

              def choices
                #{choices_source}
              end

            #{resolve_source.gsub(/^(?=.)/, '  ')}
            end
          RUBY
        end

        def resolve_source
          return "def choice_amount = 1\n\ndef resolve!(target:)\n  target.sacrifice!\nend" if amount == 1

          <<~RUBY.chomp
            def choice_amount = #{amount}

            def resolve!(targets:)
              raise ArgumentError, "choose #{amount} permanents" unless targets.uniq.size == #{amount} && targets.all? { choices.include?(_1) }

              targets.each(&:sacrifice!)
            end
          RUBY
        end

        def choices_source
          candidates = "battlefield.controlled_by(@player).by_any_type(#{permanent_types.map(&:inspect).join(', ')})#{'.nontoken' if nontoken}"
          return candidates unless greatest

          "candidates = #{candidates}.to_a\n" \
            "                top = candidates.map(&:mana_value).max\n" \
            "                candidates.select { |permanent| permanent.mana_value == top }"
        end

        def resolve_call
          <<~RUBY.chomp
            #{each_player ? 'game.players' : 'game.opponents(controller)'}.each do |opponent|
              choice = SacrificeChoice.new(actor: #{THIS}, player: opponent)
              #{add_choice_source}
            end
          RUBY
        end

        def add_choice_source
          return "game.choices.add(choice) if choice.choices.any?" if amount == 1

          "choice.choices.count > #{amount} ? game.choices.add(choice) : choice.choices.each(&:sacrifice!)"
        end
      end
    end
  end
end
