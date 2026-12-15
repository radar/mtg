# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::GameRunner, "rolling back a rejected action" do
  include_context "two player game"

  let(:game) { Magic::Game.new(enforce_priority: true) }
  let(:shock) { Card("Shock", owner: p1) }
  let!(:farmer) { ResolvePermanent("Wary Farmer", owner: p2) }
  let(:cast) { Magic::Actions::Cast.new(game: game, player: p1, card: shock) }

  before do
    go_to_main_phase!
    p1.hand.add(shock)
    p1.add_mana(red: 1)
    p2.agent = Magic::Agents::FirstLegalAgent.new
  end

  def restored_p1(runner) = runner.game.players.find { |player| player.name == p1.name }

  it "carries on from a copy taken before the action when the final legality check rejects it after payment" do
    allow(cast).to receive(:illegal_reason).and_return("it was rejected after payment")
    agent = Magic::Agents::ScriptedAgent.new(answers: [cast, [farmer]])
    p1.agent = agent
    runner = described_class.new(game: game)

    expect(agent).to receive(:action_rejected)
      .with(kind_of(Magic::Game), cast, an_instance_of(Magic::IllegalAction))

    runner.step!

    expect(runner.game).not_to equal(game)
    player = restored_p1(runner)
    expect(player.mana_pool[:red]).to eq(1)
    expect(player.hand.map(&:name)).to include("Shock")
    expect(runner.game.stack).to be_empty
    expect(player.agent).to equal(agent)
  end

  it "rolls back an answer the action rejects" do
    agent = Magic::Agents::ScriptedAgent.new(answers: [cast, [shock]])
    p1.agent = agent
    runner = described_class.new(game: game)

    expect(agent).to receive(:action_rejected).with(anything, cast, an_instance_of(Magic::InvalidAnswer))

    runner.step!

    expect(restored_p1(runner).hand.map(&:name)).to include("Shock")
  end

  it "rejects an illegal proposal before asking any question" do
    shock.move_to_graveyard!
    # No answers beyond the action itself: a question would raise ScriptedAgent::OutOfAnswers.
    agent = Magic::Agents::ScriptedAgent.new(answers: [cast])
    p1.agent = agent
    runner = described_class.new(game: game)

    expect(agent).to receive(:action_rejected).with(anything, cast, an_instance_of(Magic::IllegalAction))

    runner.step!
  end

  describe "Game#run! after a rollback" do
    # Plays like FirstLegalAgent, except that its first decision is an illegal one: a land "played" from the top
    # of its library, which the runner rejects and rolls back.
    let(:agent_class) do
      Class.new(Magic::Agents::FirstLegalAgent) do
        attr_reader :rejections

        def choose_action(game, legal_actions)
          return super if @tried_illegal

          @tried_illegal = true
          player = game.priority_player
          Magic::Actions::PlayLand.new(game: game, player: player, card: player.library.first)
        end

        def action_rejected(_game, _action, _error)
          @rejections = rejections.to_i + 1
        end
      end
    end

    it "returns the game that was actually played, a different object from the one it was called on" do
      agent = agent_class.new
      p1.agent = agent
      p2.agent = agent

      finished_game = game.run!(max_actions: 2_000)

      expect(agent.rejections).to eq(1)
      expect(finished_game).not_to equal(game)
      expect(finished_game).to be_over
      expect(finished_game.players.one?(&:lost?)).to be(true)
    end

    it "leaves references taken before run! stale: frozen at the rollback, not part of the game played" do
      p1.agent = agent_class.new
      p2.agent = p1.agent

      finished_game = game.run!(max_actions: 2_000)

      expect(game).not_to be_over
      expect([p1, p2].none?(&:lost?)).to be(true)
      expect(finished_game.players).not_to include(satisfy { |player| player.equal?(p1) || player.equal?(p2) })
    end
  end

  it "re-raises once an agent's actions are rejected more than max_rejections times in a row" do
    p1.agent = Magic::Agents::ScriptedAgent.new(answers: [cast, [shock]])
    runner = described_class.new(game: game, max_rejections: 0)

    expect { runner.step! }.to raise_error(Magic::InvalidAnswer)
  end
end
