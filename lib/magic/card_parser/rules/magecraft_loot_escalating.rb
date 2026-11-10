# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever you cast or copy an instant or sorcery spell, discard a card, then draw a card. If this is the second
      # time this ability has resolved this turn, ~ deals 2 damage to each opponent and each creature they control. If
      # it's the third time, add {R}{R}{R}{R}." (Ashling, Flame Dancer). A trigger on `SpellCast` and `SpellCopied`
      # that queues a discard `Choice` (or skips it with an empty hand), then draws. `trigger_once_this_turn!` counts
      # how many times the ability has resolved this turn for the second-time damage and third-time mana.
      class MagecraftLootEscalating < Data.define(:damage, :mana)
        include Rule

        LINE = /\AWhenever you cast or copy an instant or sorcery spell, discard a card, then draw a card\. If this is the second time this ability has resolved this turn, ~ deals (?<damage>\d+) damage to each opponent and each creature they control\. If it's the third time, add (?<mana>(?:\{[^}]+\})+)\.?\z/i

        def self.parse(line)
          new(damage: $~[:damage].to_i, mana: ManaCost.parse($~[:mana])) if LINE.match(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "MagecraftLootTrigger"
        def handled_event = "Events::SpellCast"
        def handled_events = %w[Events::SpellCast Events::SpellCopied]

        def class_source(name)
          mana_args = mana.map { |color, amount| "#{color}: #{amount}" }.join(", ")
          <<~RUBY
            class #{name} < TriggeredAbility::SpellCast
              class DiscardThenDraw < Magic::Choice::Discard
                def initialize(trigger:, **args)
                  super(**args)
                  @trigger = trigger
                end

                def resolve!(**)
                  super
                  @trigger.finish!
                end
              end

              def should_perform?
                event.player == controller && (spell.instant? || spell.sorcery?)
              end

              def call
                if controller.hand.any?
                  game.choices.add(DiscardThenDraw.new(player: controller, actor: actor, trigger: self))
                else
                  finish!
                end
              end

              def finish!
                draw_card
                actor.trigger_once_this_turn!(self.class)
                times = actor.triggered_once_keys_this_turn.count(self.class)
                deal_second_time_damage if times == 2
                controller.add_mana(#{mana_args}) if times == 3
              end

              def deal_second_time_damage
                opponents.each do |opponent|
                  deal_damage(#{damage}, to: opponent)
                  opponent.creatures.each { deal_damage(#{damage}, to: _1) }
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
