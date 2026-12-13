# frozen_string_literal: true

module Magic
  module Costs
    # The one interface every cost in `lib/magic/costs/` answers (gap 2 of `docs/engine_gaps_plan.md`, the core of
    # roadmap G3), so an action can pay any cost without a `pay_*` method per cost class:
    #
    # - `can_pay?(player)`: whether `player` could pay it now. Exactly one argument everywhere.
    # - `question(player, id: :cost)`: the `Magic::Question` the payer must answer to pay it ("which creature do you
    #   sacrifice?"), or nil when there is nothing to choose ({T}, "pay 2 life", "discard your hand"). `id:` is the
    #   question id the action wants; a cost that asks more than one question (a choice that leads to another, such
    #   as "forage" then which three cards) builds the follow-up's id from it.
    # - `pay_answer(player, answer)`: pays it with the answer to its question (nil for a cost with no question). The
    #   existing `pay(...)` methods stay and do the work; `pay_answer` only adapts the answer to them.
    #
    # A cost whose question leads to another answers `awaiting_answer?` (true until the last one is answered), and the
    # action asks `question` again. Answers are checked for shape by the question (`Question#invalid_reason`) before
    # they reach the cost; a cost that still rejects one raises as before, and the action reports it as
    # `Costs::InvalidPayment` (an `InvalidAnswer` to the caller).
    #
    # `spec/costs/protocol_spec.rb` checks every cost class answers all three.
    module Protocol
      # Nothing to choose, and nothing to do until the cost is finalized: pay N life, pay {E}, discard your hand.
      module PaidWhenFinalized
        def question(_player, id: :cost) = nil

        def pay_answer(_player, _answer = nil) = self
      end

      # Nothing to choose, paid at once by the cost's own `pay`: {T}, "sacrifice/exile/return/discard this".
      module PaidWithoutChoice
        def question(_player, id: :cost) = nil

        def pay_answer(_player, _answer = nil)
          pay
          self
        end
      end

      # "... or pay {M}" (Costs::SacrificeOrMana, BlightOrMana, ForageOrMana, Behold with `or_mana`): the question's
      # options end with this, and answering it pays the mana (from the mana already in the pool) instead.
      PAY_MANA = :pay_mana

      def self.pay_alternative_mana(mana_cost, player, answer)
        mana = Costs::Mana.new(mana_cost)
        answer == PAY_MANA ? mana.auto_pay(player:) : mana.pay(player:, payment: answer)
        mana.finalize!(player)
      end
    end
  end
end
