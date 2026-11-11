# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "You may put a creature card with total power and toughness 5 or less from your hand onto the battlefield. That
      # creature gains haste. At the beginning of the next end step, sacrifice that creature." (Meek Attack). The
      # creature gets haste and a one-turn beginning-of-end-step trigger that sacrifices it.
      class MayPutCreatureFromHandHasteSacrifice < Data.define(:limit)
        include Effect

        LINE = /\A(?i:you may put a) creature card with total power and toughness (?<limit>\d+) or less from your hand onto the battlefield\. That creature gains haste\. At the beginning of the next end step, sacrifice that creature\.?\z/

        def self.parse(text)
          new(limit: $~[:limit].to_i) if LINE.match(text)
        end

        def definitions
          <<~RUBY
            class SacrificeCreatureTrigger < TriggeredAbility::BeginningOfEndStep
              def call = actor.sacrifice!
            end

            class PutHasteChoice < Magic::Choice
              LIMIT = #{limit}

              def choices
                controller.hand.select { |card| card.creature? && card.base_power.to_i + card.base_toughness.to_i <= LIMIT }
              end

              def upto = 1

              def may? = true

              def prompt = "You may put a creature card with total power and toughness \#{LIMIT} or less from your hand onto the battlefield."

              def decline!
              end

              def resolve!(targets: [])
                targets = Array(targets).uniq
                invalid = targets - choices
                raise ArgumentError, "\#{invalid.map(&:name).join(', ')} can't be put onto the battlefield" if invalid.any?
                raise ArgumentError, "can put at most 1 card onto the battlefield" if targets.size > 1

                targets.each do |card|
                  permanent = Permanent.put_onto_battlefield(game: game, card: card, from_zone: card.zone, controller: controller)
                  next unless permanent.is_a?(Permanent)

                  permanent.grant_haste!
                  permanent.register_turn_trigger(Events::BeginningOfEndStep, SacrificeCreatureTrigger)
                end
              end
            end
          RUBY
        end

        def resolve_call
          "(choice = PutHasteChoice.new(actor: #{THIS}); game.add_choice(choice) if choice.choices.any?)"
        end
      end
    end
  end
end
