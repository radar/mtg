# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may put an Angel, Demon, or Dragon creature card from your hand onto the battlefield tapped and attacking
      # that opponent." Only in an "attacks an opponent" trigger: the player attacked is `event.attack.target`.
      class MayPutCreatureFromHandAttacking < Data.define(:types)
        include Effect

        LINE = /\A(?i:you may put an?) (?<types>[A-Z]\w+(?:, [A-Z]\w+)*,? or [A-Z]\w+|[A-Z]\w+) creature card from your hand onto the battlefield tapped and attacking that opponent\.?\z/

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(types: m[:types].split(/,\s*(?:or\s+)?|\s+or\s+/))
        end

        def definitions
          <<~RUBY
            class PutAttackingChoice < Magic::Choice
              TYPES = #{types.inspect}.freeze

              def initialize(actor:, defender:)
                super(actor: actor)
                @defender = defender
              end

              def choices
                controller.hand.select { |card| card.creature? && TYPES.any? { |type| card.type?(type) } }
              end

              def upto = 1

              def may? = true

              def prompt = "You may put a #{types.join(', ')} creature card from your hand onto the battlefield tapped and attacking."

              def decline!
              end

              def resolve!(targets: [])
                targets = Array(targets).uniq
                invalid = targets - choices
                raise ArgumentError, "\#{invalid.map(&:name).join(', ')} can't be put onto the battlefield" if invalid.any?
                raise ArgumentError, "can put at most 1 card onto the battlefield" if targets.size > 1

                targets.each do |card|
                  permanent = Permanent.put_onto_battlefield(game: game, card: card, from_zone: card.zone, controller: controller,
                                                             enters_tapped: true)
                  game.current_turn.declare_attacker(permanent, target: @defender) if permanent.is_a?(Permanent)
                end
              end
            end
          RUBY
        end

        def resolve_call
          "(choice = PutAttackingChoice.new(actor: #{THIS}, defender: event.attack.target); game.add_choice(choice) if choice.choices.any?)"
        end
      end
    end
  end
end
