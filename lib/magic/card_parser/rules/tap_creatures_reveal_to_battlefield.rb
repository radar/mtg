# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "{G}, {T}, Tap two untapped creatures you control: Reveal a card from your hand or the top card of your library. If
      # you reveal a creature card this way, put it onto the battlefield. Activate only during your turn." (Eladamri,
      # Korvecdal) -> an activated ability with a `Costs::MultiTap` cost whose resolution asks which card to reveal.
      class TapCreaturesRevealToBattlefield < Data.define(:mana, :count)
        include Rule

        NUMBERS = { "one" => 1, "two" => 2, "three" => 3, "four" => 4 }.freeze
        LINE = /\A(?<mana>(?:\{[WUBRG\d]+\})+), \{T\}, Tap (?<count>#{NUMBERS.keys.join('|')}) untapped creatures you control: Reveal a card from your hand or the top card of your library\. If you reveal a creature card this way, put it onto the battlefield\. Activate only during your turn\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(mana: m[:mana], count: NUMBERS.fetch(m[:count].downcase))
        end

        def kinds = PERMANENT_KINDS
        def hook = :activated_abilities
        def class_base_name = "RevealToBattlefieldAbility"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::ActivatedAbility
              class RevealChoice < Magic::Choice
                def controller = actor.controller

                def choices = [*controller.hand.cards, controller.library.first].compact

                def prompt = "Reveal a card from your hand or the top card of your library."

                def resolve!(card:)
                  raise ArgumentError, "Invalid card to reveal" unless choices.include?(card)

                  reveal_cards [card]
                  return unless card.creature?

                  Permanent.put_onto_battlefield(game: game, card: card, from_zone: card.zone, controller: controller)
                end

                # Revealing is mandatory, so skipping the choice reveals the first card offered.
                def decline!
                  resolve!(card: choices.first)
                end
              end

              def costs
                [
                  *Costs::Parser.parse(source: source, costs: "#{mana}, {T}"),
                  Costs::MultiTap.new(#{count}) { controller.creatures.untapped.except(source) }
                ]
              end

              def requirements_met? = game.current_turn.active_player == controller

              def resolve!
                choice = RevealChoice.new(actor: source)
                game.choices.add(choice) if choice.choices.any?
              end
            end
          RUBY
        end
      end
    end
  end
end
