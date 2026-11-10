# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever a land you control enters, you may pay {1}{G} if ~ is attached to a creature you control. If you do,
      # create a token that's a copy of that creature. If you didn't create a token this way, create a 1/1 green Insect
      # creature token." (Springheart Nantuko) -> a landfall trigger. When the permanent is bestowed on a creature its
      # controller controls and the cost can be paid, it queues a `Choice::PayMana`: paying copies the creature, declining
      # makes the Insect. In every other case the Insect is made at once.
      class LandfallPayCopyAttachedOrInsect < Data.define(:mana)
        include Rule

        LINE = /\AWhenever a land you control enters, you may pay (?<mana>(?:\{[^}]+\})+) if ~ is attached to a creature you control\. If you do, create a token that's a copy of that creature\. If you didn't create a token this way, create a 1\/1 green Insect creature token\.?\z/

        def self.parse(line)
          m = LINE.match(line)
          new(mana: Costs::Parsers::Mana.parse(m[:mana])) if m
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def handled_event = "Events::Landfall"
        def class_base_name = "LandfallCopyOrInsectTrigger"

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::Landfall
              InsectToken = Token.create("Insect") do
                creature_type "Insect"
                power 1
                toughness 1
                colors :green
              end

              class CopyOrInsectChoice < Magic::Choice::PayMana
                attr_reader :host

                def initialize(host:, **args)
                  @host = host
                  super(**args)
                end

                def resolve!(**args)
                  super
                  copy_as_token(host.copiable_card)
                end

                def decline!
                  super
                  create_token(token: InsectToken, controller: controller)
                end
              end

              def should_perform? = you?

              def call
                host = actor.attached_to if actor.bestowed_now?
                host = nil unless host&.controller == controller
                choice = host && CopyOrInsectChoice.new(actor:, mana: #{mana.inspect}, host:)

                if choice&.can_pay?
                  game.choices.add(choice)
                else
                  create_token(token: InsectToken, controller: controller)
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
