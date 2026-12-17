# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Each opponent chooses an artifact, a creature, an enchantment, and a planeswalker from among the nonland
      # permanents they control, then sacrifices the rest." (Ajani, Nacatl Pariah's -4). Each opponent gets a chain of
      # `KeepChoice`s, one per type in order, each offering their nonland permanents of that type. A type they control
      # none of is skipped. Whatever they did not keep is sacrificed once the chain ends. The whole sentence is parsed
      # first, so EffectList never splits it at ", then".
      class EachOpponentKeepsOnePerType < Data.define
        include Effect

        LINE = /\AEach opponent chooses an artifact, a creature, an enchantment, and a planeswalker from among the nonland permanents they control, then sacrifices the rest\.?\z/i

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class KeepChoice < Magic::Choice::Targeted
              TYPES = [["artifact", :artifact?], ["creature", :creature?], ["enchantment", :enchantment?], ["planeswalker", :planeswalker?]].freeze

              def initialize(actor:, player:, remaining: TYPES, kept: [])
                @player = player
                @remaining = remaining
                @kept = kept
                super(actor: actor)
              end

              def chooser = @player

              def targets? = false

              def prompt = "Choose \#{@remaining.first.first} to keep"

              def choices = battlefield.controlled_by(@player).reject(&:land?).select(&@remaining.first.last)

              def choice_amount = 1

              def resolve!(target:) = advance(@kept + [target])

              def decline! = advance(@kept)

              def advance(kept)
                rest = @remaining.drop(1)
                while rest.any?
                  nxt = self.class.new(actor: actor, player: @player, remaining: rest, kept: kept)
                  return game.add_choice(nxt) if nxt.choices.any?

                  rest = rest.drop(1)
                end
                Magic::Permanent.move_together((battlefield.controlled_by(@player).reject(&:land?) - kept), &:sacrifice!)
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            game.opponents(controller).each do |opponent|
              choice = KeepChoice.new(actor: #{THIS}, player: opponent)
              choice.choices.any? ? game.add_choice(choice) : choice.advance([])
            end
          RUBY
        end
      end
    end
  end
end
