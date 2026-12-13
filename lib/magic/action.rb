module Magic
  class Action
    include ResolvesWithArgs

    # A ManaPayment answer's `tap:` list named a permanent with no usable mana ability (tapped, summoning
    # sick, or its ability needs a colour the answer didn't give).
    class UnusableManaSource < StandardError; end

    attr_reader :game, :player

    def initialize(game:, player:)
      @game = game
      @player = player
    end

    # Why this action cannot be taken right now (timing, zone, limits), or nil if it can.
    # Checked by Turn#take_action just before #perform, i.e. after any costs have been
    # paid, so it must not check whether costs are payable; see #can_perform? for that.
    def illegal_reason
      nil
    end

    def legal?
      illegal_reason.nil?
    end

    # Special actions and turn-based actions (mana abilities, declaring attackers, ...)
    # don't need priority and don't restart the "everyone passed" count.
    def uses_priority?
      true
    end

    # The decisions (`Magic::Question`s) this action still needs before it can be taken, in the order they
    # must be asked (rule 601.2: modes, X and optional costs, targets, then cost payment). Built from the
    # action's current state, so a later question can depend on an earlier answer (a chosen mode's targets);
    # questions already answered are left out. Subclasses list theirs in the private `#questions`.
    def open_questions
      questions.reject { |question| answered_question_ids.include?(question.id) }
    end

    def next_question
      open_questions.first
    end

    # Apply `answer` to `question`, which must be the question #next_question is asking. Raises
    # `Magic::InvalidAnswer` (an `IllegalAction`) when the answer doesn't fit the question, or when the
    # action rejects it as it applies it (the errors in #answer_errors).
    def answer!(question, answer)
      expected = next_question
      unless expected&.id == question.id
        raise InvalidAnswer.new(self, question, "this action is asking #{expected ? expected.id.inspect : 'nothing'}")
      end

      reason = question.invalid_reason(answer)
      raise InvalidAnswer.new(self, question, reason) if reason

      begin
        apply_answer(question, answer)
      rescue StandardError => e
        raise unless answer_errors.any? { |error| e.is_a?(error) }

        raise InvalidAnswer.new(self, question, e.message)
      end
      answered_question_ids << question.id
      self
    end

    # Pays whatever is left with nothing to decide (a {T} or "sacrifice this" cost) and finishes paying, once
    # every question is answered. `GameRunner#prepare!` calls it after its question loop.
    def complete_preparation!
      self
    end

    private

    def questions = []

    def answered_question_ids
      @answered_question_ids ||= []
    end

    def apply_answer(question, _answer)
      raise NotImplementedError, "#{self.class} asked #{question.id.inspect} but can't apply an answer to it"
    end

    # Errors #apply_answer may raise for an answer the action rejects; #answer! turns them into InvalidAnswer.
    def answer_errors = []

    # The errors paying a ManaPayment answer can raise for a bad answer (see #tap_mana_sources!).
    def mana_answer_errors = [Costs::Mana::CannotPay, UnusableManaSource, Player::UnpayableMana]

    # The question for paying `cost` (a Costs::Mana), with the mana `use` may spend and the permanents that could
    # be tapped for more while paying.
    def mana_payment_question(cost, use, prompt:)
      Questions::ManaPayment.new(id: :mana, prompt: prompt, cost: cost.cost,
        available: player.spendable_mana_for(use).select { |_color, amount| amount.positive? },
        options: mana_source_actions.map { |action| action.ability.source }.uniq)
    end

    # "Choose X" for `cost` (a Costs::Mana with an {X}). The most it allows is what the player could spend on
    # `use` -- floating mana plus every untapped mana source (#mana_source_actions) -- minus the rest of the cost,
    # per {X} symbol. That's an upper bound, not a promise: a source that is also part of this cost ({X}, {T})
    # is counted, and colours aren't checked. Paying too much fails as the cost is paid.
    def x_question(cost, use, prompt:)
      rest = cost.cost.except(:x).values.sum
      max = [(potential_mana(use) - rest) / cost.x_symbols, 0].max
      Questions::Number.new(id: :x, prompt: prompt, min: 0, max: max)
    end

    def potential_mana(use)
      player.spendable_mana_for(use).values.sum + mana_source_actions.sum { |action| mana_amount(action.ability) }
    end

    # How much mana one activation of `ability` adds. An ability that works its amount out from the game state
    # can't always answer before it is activated (or before its colour is chosen); count those as one.
    def mana_amount(ability)
      ability.mana_produced.values.sum
    rescue StandardError
      1
    end

    # The mana abilities `player` could activate right now to pay a cost: untapped (non-summoning-sick, for a
    # creature) sources whose only cost is {T}, sacrificing or exiling themselves (lands, mana creatures,
    # Treasures). An ability that costs mana itself (a filter land) is left out; activate it as its own action.
    def mana_source_actions
      player.permanents.flat_map(&:activated_abilities).filter_map do |ability|
        next unless ability.is_a?(ManaAbility)

        action = Actions::ActivateManaAbility.new(game: game, player: player, ability: ability)
        next unless action.costs.all? { |cost| [Costs::SelfTap, Costs::SelfSacrifice, Costs::SelfExile].any? { cost.is_a?(_1) } }
        next unless action.legal?
        next if action.costs.find { |cost| cost.is_a?(Costs::SelfTap) }&.unpayable_reason

        action
      end
    end

    # Activates the mana abilities a ManaPayment answer's `tap:` list names (rule 601.2g: mana abilities may be
    # activated while paying), then returns the rest of the answer as the payment (`:auto` when nothing else was
    # given). Every entry is checked before any is activated, so a bad list taps nothing.
    def tap_mana_sources!(answer)
      return answer unless answer.is_a?(Hash) && answer.key?(:tap)

      sources = mana_source_actions
      activations = answer[:tap].map do |entry|
        permanent, color = entry.is_a?(Array) ? entry : [entry, nil]
        action = take_mana_source(sources, permanent, color)
        sources.delete(action)
        action
      end
      activations.each do |action|
        action.complete_preparation!
        game.take_action(action)
      end

      payment = answer.except(:tap)
      payment.empty? ? :auto : payment
    end

    def take_mana_source(sources, permanent, color)
      candidates = sources.select { |action| action.ability.source == permanent }
      raise UnusableManaSource, "#{permanent.name} has no untapped mana ability to tap" if candidates.empty?

      if color
        action = candidates.find { |candidate| candidate.ability.choices.include?(color) }
        raise UnusableManaSource, "#{permanent.name} can't add #{color}" unless action

        action.choose(color)
      else
        action = candidates.find { |candidate| candidate.ability.choices.length == 1 }
        raise UnusableManaSource, "#{permanent.name} adds a choice of mana: name it, as [permanent, colour]" unless action
      end
      action
    end

    # Whether +card+ is somewhere its owner may cast or play it from: hand (or graveyard, for
    # flashback), or the top of the library / exile / graveyard when a static ability or emblem
    # permits it.
    def in_permitted_zone?(card, flashback: false)
      zone = card.zone
      return true unless zone # a card that was never placed in a zone (bare spec fixture) is treated as being in hand
      return zone.graveyard? if flashback && zone.graveyard?
      return true if zone.hand? && !flashback

      (zone.library? && card == player.library.first && permitted_by_static_ability?(:permits_casting_from_top?, card)) ||
        (zone.exile? && (card.on_adventure || permitted_by_static_ability?(:permits_casting_from_exile?, card) ||
                         game.play_permissions.permits?(card, player))) ||
        (zone.graveyard? && (card.may_cast_from_graveyard? || permitted_by_static_ability?(:permits_casting_from_graveyard?, card) || permitted_by_emblem?(:permits_casting_from_graveyard?, card) || game.play_permissions.permits?(card, player)))
    end

    # A permission method may take the player casting the card as a second argument
    # ("you may cast it": only its controller may).
    def permitted_by_static_ability?(permission, card)
      game.battlefield.static_abilities.any? do |ability|
        next false unless ability.respond_to?(permission)

        ability.method(permission).arity == 1 ? ability.public_send(permission, card) : ability.public_send(permission, card, player)
      end
    end

    def permitted_by_emblem?(permission, card)
      game.emblems.any? do |emblem|
        emblem.owner == player && emblem.respond_to?(permission) && emblem.public_send(permission, card)
      end
    end


    # Rule 307.1 / 601.3: sorcery-speed actions need an empty stack in the active
    # player's main phase.
    def sorcery_speed_reason
      turn = game.current_turn
      return "it is not #{player.inspect}'s turn" unless turn.active_player == player
      return "it is not a main phase" unless turn.main_phase?
      return "the stack is not empty" unless game.stack.empty?
    end
  end
end
