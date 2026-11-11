# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As long as ~ is attached to a creature, the first time you would create one or more tokens each turn, you may
      # instead create that many tokens that are copies of equipped creature." (Mirrormind Crown.) Applied
      # automatically: replacement effects have no "may" yet. A once-per-turn mark on the Equipment limits it to the
      # first batch each turn.
      class FirstTokensEachTurnCopyEquipped < Data.define
        include Rule

        LINE = /\AAs long as ~ is attached to a creature, the first time you would create one or more tokens each turn, you may instead create that many tokens that are copies of equipped creature\.?\z/i

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS

        def body_source
          <<~RUBY
            class CreateEquippedCopies < Effect
              attr_reader :creature, :amount, :token_controller

              def initialize(source:, creature:, amount:, token_controller:)
                super(source:)
                @creature = creature
                @amount = amount
                @token_controller = token_controller
              end

              def resolve!
                amount.times.map do
                  Permanent.token_copy(game:, owner: token_controller, card: creature.copiable_card)
                end
              end
            end

            class EquippedCopyReplacement < ReplacementEffect
              KEY = :first_tokens_each_turn_copy_equipped

              def applies?(effect)
                !receiver.attached_to.nil? && effect.controller == receiver.controller && !receiver.triggered_once_this_turn?(KEY)
              end

              def call(effect)
                receiver.trigger_once_this_turn!(KEY)
                CreateEquippedCopies.new(source: receiver, creature: receiver.attached_to, amount: effect.amount, token_controller: effect.controller)
              end
            end

            def replacement_effects = { Effects::CreateToken => EquippedCopyReplacement }
          RUBY
        end
      end
    end
  end
end
