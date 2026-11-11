# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # `Other creatures you control have "Ward—Pay 2 life."` (Hexing Squelcher). A granted triggered ability has no
      # home on the other creatures yet, so the source permanent watches for an opponent targeting one of them
      # (spell or ability) and adds one `Choice::Ward` per warded creature targeted.
      class OtherCreaturesHaveWard < Data.define(:ward_args)
        include Rule

        LINE = /\AOther creatures you control have "Ward(?:—Pay (?<life>\d+) life|\s*\{(?<generic>\d+)\})\.?"\.?\z/i

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(ward_args: m[:life] ? "life: #{m[:life]}" : "generic: #{m[:generic]}")
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "OtherCreaturesWardTrigger"
        def handled_events = %w[Events::SpellCast Events::AbilityActivated]

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def warded_targets
                event.targets.select do |target|
                  target != actor && target.respond_to?(:creature?) && target.creature? && target.controller == controller
                end
              end

              def should_perform?
                opponents.include?(event.player) && warded_targets.any?
              end

              def call
                spell = event.spell if event.respond_to?(:spell)
                ability = event.ability if event.respond_to?(:ability)
                warded_targets.each do
                  game.choices.add(Choice::Ward.new(actor: actor, payer: event.player, #{ward_args}, spell: spell, ability: ability))
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
