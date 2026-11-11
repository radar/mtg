# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Target player sacrifices a creature of their choice." / "Target opponent sacrifices
      # an artifact or creature." The player is the target; they choose what to sacrifice,
      # and are skipped if they have nothing to sacrifice.
      #
      # "... You gain life equal to that creature's toughness." (Tribute to Hunger) reads the toughness as the creature
      # is sacrificed (last known information).
      class TargetPlayerSacrifices < Data.define(:who, :permanent_types, :gain_toughness)
        include Effect

        def initialize(who:, permanent_types:, gain_toughness: false) = super

        TYPES = EachOpponentSacrifices::TYPES
        LINE = /\ATarget (?<who>player|opponent) sacrifices an? (?<types>(?:#{TYPES.join('|')})(?: or (?:#{TYPES.join('|')}))*)(?: of their choice)?(?<gain>\. You gain life equal to that creature's toughness)?\.?\z/i

        def self.parse(text)
          return unless LINE.match(text)

          new(who: $~[:who].downcase, permanent_types: $~[:types].downcase.split(" or ").map(&:capitalize), gain_toughness: !$~[:gain].nil?)
        end

        def target_choices = who == "player" ? "game.players" : "game.opponents(controller)"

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
                battlefield.controlled_by(@player).by_any_type(#{permanent_types.map(&:inspect).join(', ')})
              end

              def choice_amount = 1

              def resolve!(target:)
            #{resolve_body}
              end
            end
          RUBY
        end

        def resolve_body
          return "    target.sacrifice!" unless gain_toughness

          "    toughness = target.toughness\n    target.sacrifice!\n    gain_life(toughness) if toughness.positive?"
        end

        def resolve_call
          <<~RUBY.chomp
            choice = SacrificeChoice.new(actor: #{THIS}, player: target)
            game.choices.add(choice) if choice.choices.any?
          RUBY
        end
      end
    end
  end
end
