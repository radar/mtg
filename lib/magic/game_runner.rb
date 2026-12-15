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
  #
  # Rejected actions are rolled back. Before preparing an action the runner copies the game
  # with Marshal (as arena's `Table` does). If the action is rejected -- an illegal
  # proposal, an answer the action refuses (`InvalidAnswer`), a cost it can't pay, or the
  # final legality check in `Turn#take_action` -- the runner carries on from that copy, so
  # nothing half-paid is left behind, and tells the agent (`Agent#action_rejected`).
  #
  # Contract: after any rollback, the game being played is the copy, so the `Game` that
  # `#call` (and `Game#run!`) returns -- and its players, cards and permanents -- are new
  # objects. Callers must use that return value (or `#game`), never references taken
  # before the run: those stay frozen at the moment of the rollback. More than `max_rejections` rejections in a row re-raise the last error, so an
  # agent that keeps choosing the same bad action (or a `legal_actions` bug) still
  # surfaces instead of looping until `max_actions`.
  class GameRunner
    class NotFinished < StandardError; end

    REJECTED = [IllegalAction, Costs::Mana::CannotPay].freeze

    def initialize(game:, max_actions: 10_000, max_rejections: 3)
      @game = game
      @max_actions = max_actions
      @max_rejections = max_rejections
      @rejections = 0
    end

    def call
      max_actions.times do
        return game if game.over?

        step!
      end

      raise NotFinished, "Game#run! did not finish within #{max_actions} actions"
    end

    # The game being played: the one passed in, or the copy the runner carried on from after
    # rolling back a rejected action.
    attr_reader :game

    # One decision: answer a pending choice, advance a step nobody has priority in, or ask the
    # priority player for an action (or a pass) and take it.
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

    private

    attr_reader :max_actions, :max_rejections

    def resolve_pending_choice!
      choice = game.stack.choices.first
      answer = agent_for(choice.controller).resolve_choice(game, choice)
      game.resolve_choice!(**answer)
    end

    def take_priority_action!
      player = game.priority_player
      agent = agent_for(player)
      action = agent.choose_action(game, game.legal_actions(player))
      return game.pass_priority! if action.nil?

      snapshot = snapshot_game
      begin
        prepare!(action, agent)
        game.take_action(action)
      rescue *REJECTED => e
        raise unless snapshot

        roll_back!(snapshot, agent, action, e)
      else
        @rejections = 0
      end
    end

    # Marshal can't copy everything (an agent holding a Fiber or an IO, a stray lambda), so agents are
    # left out of the copy and put back afterwards, and a game that still can't be copied simply isn't
    # rolled back: its rejected actions raise, as they did before rollback existed.
    def snapshot_game
      with_agents_detached(game) { Marshal.dump(game) }
    rescue TypeError
      nil
    end

    def roll_back!(snapshot, agent, action, error)
      agents = game.players.map(&:agent)
      @game = Marshal.load(snapshot)
      game.players.zip(agents) { |restored, original_agent| restored.agent = original_agent }

      @rejections += 1
      raise error if @rejections > max_rejections

      agent.action_rejected(game, action, error)
    end

    def with_agents_detached(game)
      agents = game.players.map(&:agent)
      game.players.each { |player| player.agent = nil }
      yield
    ensure
      game.players.zip(agents) { |player, agent| player.agent = agent }
    end

    def agent_for(player)
      player.agent || raise("#{player.inspect} has no agent -- set Player#agent before Game#run!")
    end

    # Fill in what Game#legal_actions left blank: check the action could be taken at all
    # (`Action#check_proposal!`, before anything is paid), ask the agent each question the
    # action has (`Action#next_question`, see Magic::Question), then let the action pay what
    # has nothing to decide (`Action#complete_preparation!`). An answer the action rejects
    # raises Magic::InvalidAnswer.
    def prepare!(action, agent)
      action.check_proposal!
      while (question = action.next_question)
        action.answer!(question, agent.answer(game, question))
      end
      action.complete_preparation!
    end
  end
end
