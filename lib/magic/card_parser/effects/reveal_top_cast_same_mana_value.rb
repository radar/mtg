# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may reveal the top card of your library. If you do, you may cast that card without paying its mana cost if
      # the two spells have the same mana value." (Powerbalance). Only in a spell-cast trigger: the other spell is
      # `spell`, and on the stack each {X} in its cost counts as the chosen X (CR 202.3e). Two chained choices: reveal,
      # then cast.
      class RevealTopCastSameManaValue < Data.define
        include Effect

        LINE = /\A(?i:you may reveal the top card of your library\. if you do, you may cast that card without paying its mana cost if the two spells have the same mana value)\.?\z/

        def self.parse(text)
          new if LINE.match?(text)
        end

        def definitions
          <<~RUBY
            class SameValueTargetChoice < Magic::Choice::Targeted
              def initialize(actor:, action:)
                super(actor: actor)
                @action = action
              end

              def prompt = "Choose a target for \#{@action.card.name}."

              def choices = @action.target_choices.to_a

              def choice_amount = 1

              def decline!
                resolve!(target: choices.first)
              end

              def resolve!(target:)
                @action.targeting(target)
                game.take_action(@action)
              end
            end

            class SameValueMayCast < Magic::Choice::May
              def initialize(actor:, card:)
                @card = card
                super(actor: actor)
              end

              def prompt = "Cast \#{@card.name} without paying its mana cost?"

              def resolve!
                return unless @card.zone == controller.library

                action = controller.prepare_cast(card: @card, by_effect: true)
                action.mana_cost = {}
                single_target = @card.respond_to?(:target_choices) && !(@card.respond_to?(:multi_target?) && @card.multi_target?)
                if single_target && action.target_choices.any?
                  game.add_choice(SameValueTargetChoice.new(actor: actor, action: action))
                else
                  game.take_action(action)
                end
              end
            end

            class SameValueMayReveal < Magic::Choice::May
              def initialize(actor:, mana_value:)
                @mana_value = mana_value
                super(actor: actor)
              end

              def prompt = "Reveal the top card of your library?"

              def resolve!
                top = controller.library.first
                return unless top

                reveal_cards [top]
                return if top.land? || top.mana_value != @mana_value

                game.choices.add(SameValueMayCast.new(actor: actor, card: top))
              end
            end
          RUBY
        end

        def resolve_call
          <<~RUBY.chomp
            (printed = spell.cost.cost
             value = printed.except(:x).values.sum + (printed[:x] || 0) * (event.x_value || 0)
             game.choices.add(SameValueMayReveal.new(actor: #{THIS}, mana_value: value)))
          RUBY
        end
      end
    end
  end
end
