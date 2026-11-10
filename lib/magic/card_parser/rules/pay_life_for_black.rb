# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "For each {B} in a cost, you may pay 2 life rather than pay that mana." (K'rrik, Son of Yawgmoth): a static
      # ability answering `may_pay_life_for_black?(source, player)`, which `Actions::Cast#pay_life_for_black` and
      # `Actions::ActivateAbility#pay_life_for_black` accept.
      class PayLifeForBlack < Data.define
        include Rule

        LINE = /\AFor each \{B\} in a cost, you may pay 2 life rather than pay that mana\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "PayLifeForBlack"

        def class_source(name)
          <<~RUBY
            class #{name} < StaticAbility
              def may_pay_life_for_black?(_source, player) = player == controller
            end
          RUBY
        end
      end
    end
  end
end
