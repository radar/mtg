# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever a modified creature you control attacks, double the number of each kind of counter on it. Then for each
      # nontoken permanent attached to it, create a token that's a copy of that permanent attached to that creature."
      # (Arna Kennerüd, Skycaptain). A trigger on `CreatureAttacked` that doubles every counter kind on the attacker,
      # then copies each nontoken attachment as a token attached to it.
      class ModifiedAttacksDoubleCountersCopyAttachments < Data.define
        include Rule

        LINE = /\AWhenever a modified creature you control attacks, double the number of each kind of counter on it\. Then for each nontoken permanent attached to it, create a token that's a copy of that permanent attached to that creature\.?\z/i

        def self.parse(line)
          new if LINE.match(line)
        end

        def kinds = %i[creature]
        def hook = :event_handlers
        def class_base_name = "ModifiedAttacksTrigger"
        def handled_event = "Events::CreatureAttacked"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility
              def should_perform?
                attacker = event.attacker
                attacker.controller == controller && attacker.modified?
              end

              def call
                attacker = event.attacker
                attacker.counters.map(&:class).uniq.each do |counter_type|
                  attacker.add_counter(counter_type, amount: attacker.counters.of_type(counter_type).count)
                end
                game.settle!

                attacker.attachments.reject(&:token?).each do |attachment|
                  copy_as_token(attachment.card).each { _1.attach_to!(attacker) }
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
