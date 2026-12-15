# frozen_string_literal: true

module Magic
  # Raised by `Action#answer!` when an answer doesn't fit its question (wrong shape, not one of the options)
  # or the action rejects it as it applies it (an illegal target, a mode that can't be chosen, a mana
  # payment that doesn't cover the cost). `#question` is the question it answered; `#reason` says why.
  # The action is unchanged by the rejected answer as far as the answer itself goes, so the same question
  # can be asked again.
  class InvalidAnswer < IllegalAction
    attr_reader :question

    def initialize(action, question, reason)
      @question = question
      super(action, "answer to #{question.id.inspect}: #{reason}")
    end
  end
end
