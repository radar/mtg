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
      class EachOpponentSacrifices < Data.define(:permanent_types, :each_player, :nontoken)
        include Effect

        def initialize(permanent_types:, each_player: false, nontoken: false) = super

        TYPES = %w[creature planeswalker artifact enchantment land].freeze
        LINE = /\AEach (?<who>opponent|player) sacrifices an? (?<nontoken>nontoken )?(?<types>(?:#{TYPES.join('|')})(?: or (?:#{TYPES.join('|')}))*)(?: of their choice)?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(permanent_types: $~[:types].downcase.split(" or ").map(&:capitalize), each_player: $~[:who].downcase == "player",
              nontoken: !$~[:nontoken].nil?)
        end

        def definitions
          <<~RUBY
            class SacrificeChoice < Magic::Choice::Targeted
              def initialize(actor:, player:)
                @player = player
                super(actor: actor)
              end

              def choices
                battlefield.controlled_by(@player).by_any_type(#{permanent_types.map(&:inspect).join(', ')})#{'.nontoken' if nontoken}
              end

              def choice_amount = 1

              def resolve!(target:)
                target.sacrifice!
              end
            end
          RUBY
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
