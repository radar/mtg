# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Living weapon" -> an enters trigger that makes a 0/0 black Phyrexian Germ and attaches ~ to it.
      class LivingWeapon < Data.define
        include Rule

        def self.parse(line)
          new if line.match?(/\ALiving weapon\.?\z/i)
        end

        def kinds = %i[equipment]

        def body_source
          <<~RUBY
            PhyrexianGermToken = Token.create("Phyrexian Germ") do
              creature_type "Phyrexian Germ"
              power 0
              toughness 0
              colors :black
            end

            class LivingWeaponTrigger < TriggeredAbility::EnterTheBattlefield
              def call
                token = Array(create_token(token: PhyrexianGermToken, controller: controller)).flatten.first
                actor.attach_to!(token) if token
              end
            end

            def etb_triggers = [LivingWeaponTrigger]
          RUBY
        end
      end
    end
  end
end
