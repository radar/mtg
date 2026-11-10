# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever one or more +1/+1 counters are put on ~, put a creature card exiled with ~ onto the battlefield under your control with a finality counter on it. It gains haste. Sacrifice it at the beginning of the next end step." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Emperor {1}{B}
      Creature — Skeleton Noble
      Whenever one or more +1/+1 counters are put on ~, put a creature card exiled with ~ onto the battlefield under your control with a finality counter on it. It gains haste. Sacrifice it at the beginning of the next end step.
      2/2
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEmperor)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:emperor) { ResolvePermanent("Parsed Emperor", owner: p1) }
  let!(:bears) { Card("Grizzly Bears", owner: p1).tap { p1.exile.add(_1) } }
  let!(:land) { Card("Forest", owner: p1).tap { p1.exile.add(_1) } }

  def returned = p1.creatures.find { _1.card == bears }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns a creature card exiled with it with a finality counter and haste" do
    emperor.exile_with_this!(bears)
    emperor.add_counter("+1/+1")
    game.settle!

    expect(returned).not_to be_nil
    expect(returned.counters.of_type(Magic::Counters::Finality).count).to eq(1)
    expect(returned).to have_keyword(:haste)
  end

  it "sacrifices it at the beginning of the next end step" do
    emperor.exile_with_this!(bears)
    emperor.add_counter("+1/+1")
    game.settle!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!

    expect(p1.creatures.map(&:card)).not_to include(bears)
  end

  it "does not return a noncreature card exiled with it" do
    emperor.exile_with_this!(land)
    emperor.add_counter("+1/+1")
    game.settle!

    expect(p1.permanents.map(&:card)).not_to include(land)
  end

  it "does nothing when nothing was exiled with it" do
    emperor.add_counter("+1/+1")
    game.settle!

    expect(game.choices).to be_empty
    expect(returned).to be_nil
  end
end
