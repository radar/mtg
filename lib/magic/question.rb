# frozen_string_literal: true

module Magic
  # A decision an action still needs before it can be taken: "pick one of these targets", "pay this mana
  # cost", "choose two modes". An action lists them with `Action#open_questions`, one at a time through
  # `Action#next_question`, and applies an answer with `Action#answer!`. `GameRunner#prepare!` is just that
  # loop, asking the player's `Agent#answer` for each one.
  #
  # The kinds are a closed set (`lib/magic/questions/`) so any agent can answer any decision: `PickOne`,
  # `PickMany`, `Number`, `Distribute`, `ManaPayment`, `YesNo`, `Order`. A question is plain data: an `id`
  # unique within its action (a symbol or an array such as `[:mode_target, 0]`), a `prompt`, its `options`
  # (engine objects: permanents, cards, mode classes, colours) and its constraints. No lambdas, so a game
  # holding one can still be copied with `Marshal` (see `Table`).
  class Question
    attr_reader :id, :prompt, :options

    def initialize(id:, prompt: nil, options: [])
      @id = id
      @prompt = prompt
      @options = options.to_a.dup
    end

    # Why `answer` doesn't fit this question, or nil if it does. Only the shape is checked here; whether
    # the answer is legal for the game (a target that has hexproof, say) is the action's to decide when it
    # applies it.
    def invalid_reason(_answer) = nil

    def valid?(answer) = invalid_reason(answer).nil?

    # :pick_one, :pick_many, :number, ...: the class name, for agents that dispatch on a symbol.
    def kind
      self.class.name.split("::").last.gsub(/([a-z])([A-Z])/, '\1_\2').downcase.to_sym
    end

    private

    def option?(answer) = options.include?(answer)
  end
end
