# frozen_string_literal: true

module Magic
  # Roadmap C2a: the seam for "ask the player what to do". A `Player` can be
  # given an `Agent` (see `Player#agent`); nothing in the engine calls these
  # methods yet (that's C2b/C2c), so this is the contract subclasses implement
  # and specs can exercise directly in the meantime.
  #
  # Every method here is a decision a player makes and takes the raw options
  # available (already filtered to be legal), plus the game for context. The
  # base class documents the contract by raising; subclasses override what
  # they support.
  class Agent
    # Choose which action to take from the actions currently available.
    # `legal_actions` is whatever `Game#legal_actions(player)` (C2b) would
    # enumerate: castable spells, playable lands, activatable abilities,
    # attack/block declarations, or `nil`/pass.
    def choose_action(game, legal_actions)
      raise NotImplementedError, "#{self.class} must implement #choose_action"
    end

    # Choose `count` targets from `targets` (already filtered to legal ones).
    def choose_targets(game, targets, count: 1)
      raise NotImplementedError, "#{self.class} must implement #choose_targets"
    end

    # Choose how to assign blockers to attackers. `attackers` is the list of
    # attacking permanents this agent's creatures may block. Returns a
    # mapping of `blocker => attacker`.
    def choose_blockers(game, attackers)
      raise NotImplementedError, "#{self.class} must implement #choose_blockers"
    end

    # Choose how to pay a mana cost (a symbol hash) from the mana currently
    # available (`{ color => amount }`). Returns any `Questions::ManaPayment`
    # answer: `:auto`, a payment hash in `pay_mana`'s shape, or either with a
    # `tap:` list of mana sources to activate first. `#answer` asks this for
    # every ManaPayment question once a subclass defines it.
    def choose_mana_payment(game, cost, available)
      raise NotImplementedError, "#{self.class} must implement #choose_mana_payment"
    end

    # Answer a pending `Choice` (see `lib/magic/choice.rb` and its
    # subclasses). Returns whatever `Stack#resolve_choice!` expects for that
    # choice's kind.
    def resolve_choice(game, choice)
      raise NotImplementedError, "#{self.class} must implement #resolve_choice"
    end

    # Answer one `Magic::Question` an action is asking (`Action#next_question`); `GameRunner#prepare!` calls
    # this for every decision an action needs. The kinds that existed as their own methods before questions
    # did go to them, so an agent that only implements `choose_targets` still works:
    #   - PickOne: `choose_targets(..., count: 1).first`
    #   - PickMany: `choose_targets(..., count: question.min)`
    #   - ManaPayment: `choose_mana_payment(game, question.cost, question.available)`, for an agent that
    #     implements it (the answer shapes are in `Questions::ManaPayment`); otherwise `:auto`, the engine
    #     picking the mana as GameRunner always has.
    # The other kinds (Number, Distribute, YesNo, Order) have no older method, so an agent answers them here.
    def answer(game, question)
      case question
      when Questions::PickOne then choose_targets(game, question.options, count: 1).first
      when Questions::PickMany then Array(choose_targets(game, question.options, count: question.min))
      when Questions::ManaPayment then mana_payment_answer(game, question)
      else raise NotImplementedError, "#{self.class} must implement #answer for #{question.class}"
      end
    end

    private

    def mana_payment_answer(game, question)
      return :auto if method(:choose_mana_payment).owner == Agent

      choose_mana_payment(game, question.cost, question.available)
    end
  end
end
