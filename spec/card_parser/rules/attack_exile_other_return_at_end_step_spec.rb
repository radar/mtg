# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever ~ attacks, exile up to one other target nonland permanent. At the beginning of the next end step, return that card to the battlefield under its owner's control. If it entered under your control, put a +1/+1 counter on ~." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Shepherd {1}{W}
      Legendary Creature — Dog
      Whenever ~ attacks, exile up to one other target nonland permanent. At the beginning of the next end step, return that card to the battlefield under its owner's control. If it entered under your control, put a +1/+1 counter on ~.
      2/2
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedShepherd)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:shepherd) { ResolvePermanent("Parsed Shepherd", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def plus_counters(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  def attack!
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(shepherd, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  def battlefield_named(name) = game.battlefield.permanents.to_a.detect { |permanent| permanent.name == name }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the chosen permanent and returns it at the next end step under its owner's control" do
    attack!
    game.resolve_choice!(target: bears)
    expect(bears.zone).to be_nil

    end_step!

    expect(battlefield_named("Grizzly Bears").controller).to eq(p2)
    expect(plus_counters(shepherd)).to eq(0)
  end

  it "puts a +1/+1 counter on the source when the card returns under your control" do
    mine = ResolvePermanent("Llanowar Elves", owner: p1)
    attack!
    game.resolve_choice!(target: mine)
    end_step!

    expect(battlefield_named("Llanowar Elves").controller).to eq(p1)
    expect(plus_counters(shepherd)).to eq(1)
  end

  it "may choose no target" do
    attack!
    game.skip_choice!
    end_step!

    expect(bears.zone).to eq(game.battlefield)
  end

  it "cannot target a land or itself" do
    forest = ResolvePermanent("Forest", owner: p2)
    attack!

    expect(game.choices.last.choices).to include(bears)
    expect(game.choices.last.choices).not_to include(forest, shepherd)
  end
end
