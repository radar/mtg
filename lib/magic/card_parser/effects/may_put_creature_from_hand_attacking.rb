# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may put an Angel, Demon, or Dragon creature card from your hand onto the battlefield tapped and attacking
      # that opponent." Only in an "attacks an opponent" trigger: the player attacked is `event.attack.target`.
      #
      # "You may put a creature card with mana value X or less from your hand onto the battlefield tapped and attacking,
      # where X is the number of attacking creatures you control." (Kinscaer Sentry): any creature type, capped by mana
      # value (`max_value` is a Ruby expression, read when the choice is made), attacking whatever ~ attacked.
      class MayPutCreatureFromHandAttacking < Data.define(:types, :max_value)
        include Effect

        LINE = /\A(?i:you may put an?) (?<types>[A-Z]\w+(?:, [A-Z]\w+)*,? or [A-Z]\w+|[A-Z]\w+) creature card from your hand onto the battlefield tapped and attacking that opponent\.?\z/
        WITH_VALUE = /\A(?i:you may put a) creature card with mana value (?<value>X|\d+) or less from your hand onto the battlefield tapped and attacking\.?\z/

        def self.parse(text)
          if (m = LINE.match(text))
            new(types: m[:types].split(/,\s*(?:or\s+)?|\s+or\s+/), max_value: nil)
          elsif (m = WITH_VALUE.match(text))
            return if m[:value] == "X" && !Number.x_bound?

            new(types: nil, max_value: Number.parse(m[:value]))
          end
        end

        def prompt_text = types ? "#{types.join(', ')} creature card" : 'creature card with mana value #{mana_value_limit} or less'

        def definitions
          <<~RUBY
            class PutAttackingChoice < Magic::Choice
              TYPES = #{types.inspect}.freeze

              def initialize(actor:, defender:)
                super(actor: actor)
                @defender = defender
              end

              def mana_value_limit = #{max_value ? "(#{max_value})" : 'nil'}

              def choices
                limit = mana_value_limit
                controller.hand.select do |card|
                  card.creature? && (TYPES.nil? || TYPES.any? { |type| card.type?(type) }) && (limit.nil? || card.mana_value <= limit)
                end
              end

              def upto = 1

              def may? = true

              def prompt = "You may put a #{prompt_text} from your hand onto the battlefield tapped and attacking."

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
          defender = types ? "event.attack.target" : "event.attacks.find { _1.attacker == #{THIS} }.target"
          "(choice = PutAttackingChoice.new(actor: #{THIS}, defender: #{defender}); game.add_choice(choice) if choice.choices.any?)"
        end
      end
    end
  end
end
