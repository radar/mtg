module Magic
  class Action
    include ResolvesWithArgs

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

    # The part of #illegal_reason that doesn't depend on anything chosen or paid while the action is
    # put together (timing, zone, controller, per-turn limits): it is checked before the first cost is
    # paid (`#check_proposal!`), so an action that was never legal doesn't spend mana or tap a land on
    # the way to being rejected. Anything that could change as costs are paid or choices made (flash
    # granted by a paid kicker, an escape cost's exiled cards) stays in #illegal_reason only, which is
    # still checked after payment. Nil by default: an action that defines nothing here is checked only
    # after payment, as before.
    def proposal_illegal_reason
      nil
    end

    # Raises `Magic::IllegalAction` when the action can't be proposed at all: #proposal_illegal_reason,
    # or the player not holding priority (`Game#priority_reason`). `Player`'s action helpers call it
    # before yielding the cost block, and `GameRunner#prepare!` before its first question.
    def check_proposal!
      reason = proposal_illegal_reason || game.priority_reason(self)
      raise IllegalAction.new(self, reason) if reason

      self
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
