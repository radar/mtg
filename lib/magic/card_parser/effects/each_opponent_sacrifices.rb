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
      class EachOpponentSacrifices < Data.define(:permanent_types, :each_player, :nontoken, :greatest)
        include Effect

        def initialize(permanent_types:, each_player: false, nontoken: false, greatest: false) = super

        TYPES = %w[creature planeswalker artifact enchantment land].freeze
        TYPE_LIST = /(?:#{TYPES.join('|')})(?: or (?:#{TYPES.join('|')}))*/
        LINE = /\AEach (?<who>opponent|player) sacrifices an? (?<nontoken>nontoken )?(?<types>#{TYPE_LIST})(?: of their choice)?(?<greatest> with the greatest mana value among [a-z, ]+ they control)?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(permanent_types: $~[:types].downcase.split(" or ").map(&:capitalize), each_player: $~[:who].downcase == "player",
              nontoken: !$~[:nontoken].nil?, greatest: !$~[:greatest].nil?)
        end

        def definitions
          <<~RUBY
            class SacrificeChoice < Magic::Choice::Targeted
              def initialize(actor:, player:)
                @player = player
                super(actor: actor)
              end

              def choices
                #{choices_source}
              end

              def choice_amount = 1

              def resolve!(target:)
                target.sacrifice!
              end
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
              game.choices.add(choice) if choice.choices.any?
            end
          RUBY
        end
      end
    end
  end
end
