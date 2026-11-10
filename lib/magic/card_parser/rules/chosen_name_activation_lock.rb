# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Activated abilities of sources with the chosen name can't be activated unless they're mana abilities."
      # (Disruptor Flute) A static ability answering `prevents_activation?(ability)`, which
      # `Actions::ActivateAbility` consults; inert until `ChooseCardName` stores a name.
      class ChosenNameActivationLock < Data.define
        include Rule

        LINE = /\AActivated abilities of sources with the chosen name can't be activated unless they're mana abilities\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "ChosenNameActivationLock"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def prevents_activation?(ability)
                name = source.chosen_card_name
                name && ability.source.name == name
              end

              def source = @source
            end
          RUBY
        end
      end
    end
  end
end
