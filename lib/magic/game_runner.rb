# frozen_string_literal: true

module Magic
  # Roadmap C2c: drives a whole game using each player's `Agent` (`Player#agent`) instead
  # of a caller doing it action-by-action. Built on C2b (`Game#legal_actions`) and A's
  # priority loop, so it needs `Game.new(enforce_priority: true)`.
  #
  # The loop is fully general: drain pending choices, auto-advance no-priority steps
  # (untap, cleanup), otherwise ask whoever holds priority to choose an action (or pass)
  # from `legal_actions`.
  #
  # Preparing a chosen action before performing it is generic too: `#prepare!` asks the
  # agent (`Agent#answer`) each `Magic::Question` the action still has
  # (`Action#next_question`), then calls `Action#complete_preparation!`. What an action
  # asks is the action's business. Today that is --
  #   - `ActivateManaAbility`: the colour, when the ability offers more than one,
  #   - `ActivateAbility`/`ActivateManaAbility`: the mana cost; self-tap/self-sacrifice/
  #     self-exile and finalizing are paid in `complete_preparation!` (neither action's own
  #     `#perform` pays its costs; `Player#activate_ability` does that for a direct caller),
  #   - `Cast`: modes (a card that declares `choose_modes`), each chosen mode's target(s),
  #     a single target, then the mana cost,
  #   - `Cycle`: the mana cost.
  # Mana is a `ManaPayment` question that `Agent#answer` answers `:auto` by default (paid
  # from whatever is already floating; the agent activated mana abilities first if it
  # needed to, as a real player would).
  # Anything else unpaid (multi-target spells, X, a cost needing a chosen permanent or card
  # such as `Costs::Tap`/`Costs::Sacrifice`/`Costs::Discard`) is not asked yet, and fails
  # the way it would for a caller that forgot it. `docs/engine_gaps_plan.md` covers those.
  #
  # A `Choice` (`Stack#choices`) is answered by asking its controller's agent to
  # `#resolve_choice`; only `ScriptedAgent` has anything to say there today (see
  # `Magic::Agent`), so a game that produces a real choice needs one.
  class GameRunner
    class NotFinished < StandardError; end

    def initialize(game:, max_actions: 10_000)
      @game = game
      @max_actions = max_actions
    end

    def call
      max_actions.times do
        return game if game.over?

        step!
      end

      raise NotFinished, "Game#run! did not finish within #{max_actions} actions"
    end

    private

    attr_reader :game, :max_actions

    def step!
      if game.stack.pending_choices?
        resolve_pending_choice!
      elsif game.current_turn.step == "cleanup"
        game.next_turn
      elsif game.priority_player.nil?
        game.current_turn.advance_step!
      else
        take_priority_action!
      end
    end

    def resolve_pending_choice!
      choice = game.stack.choices.first
      answer = agent_for(choice.controller).resolve_choice(game, choice)
      game.resolve_choice!(**answer)
    end

    def take_priority_action!
      player = game.priority_player
      action = agent_for(player).choose_action(game, game.legal_actions(player))

      if action.nil?
        game.pass_priority!
      else
        prepare!(action, agent_for(player))
        game.take_action(action)
      end
    end

    def agent_for(player)
      player.agent || raise("#{player.inspect} has no agent -- set Player#agent before Game#run!")
    end

    # How many times an agent is asked the same question before its rejected answer is raised.
    ANSWER_ATTEMPTS = 3

    # Fill in what Game#legal_actions left blank: ask the agent each question the action
    # has (`Action#next_question`, see Magic::Question), then let the action pay what has
    # nothing to decide (`Action#complete_preparation!`). An answer the action rejects
    # (Magic::InvalidAnswer: a menace attacker blocked by one creature, say) leaves the
    # question unanswered, so it is asked again, up to ANSWER_ATTEMPTS times before the
    # error is raised.
    def prepare!(action, agent)
      while (question = action.next_question)
        attempts = 0
        begin
          action.answer!(question, agent.answer(game, question))
        rescue InvalidAnswer
          attempts += 1
          retry if attempts < ANSWER_ATTEMPTS
          raise
        end
      end
      action.complete_preparation!
    end
  end
end
