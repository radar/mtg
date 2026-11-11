# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "At the beginning of your end step, you may remove a counter from ~. When you do, return target creature card with power 2 or less from your graveyard to the battlefield." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Walker {2}{B}
      Creature — Zombie
      At the beginning of your end step, you may remove a counter from ~. When you do, return target creature card with power 2 or less from your graveyard to the battlefield.
      2/2
    TEXT
  end
  let!(:walker_class) do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end
  let!(:walker) { ResolvePermanent("Parsed Walker", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }
  let(:big) { Card("Terror Of The Peaks", owner: p1) }

  before do
    go_to_main_phase!
    p1.graveyard.add(bears)
    p1.graveyard.add(big)
  end

  def counters = walker.counters.count

  it "removes a counter and returns a creature with power 2 or less" do
    walker.add_counter("+1/+1", amount: 2)
    game.settle!
    current_turn.end!
    game.settle!
    game.resolve_choice!

    game.settle!

    expect(counters).to eq(1)

    expect(p1.creatures.map(&:card)).to include(bears)
    expect(p1.graveyard.cards).to include(big)
  end

  it "does nothing when declined" do
    walker.add_counter("+1/+1")
    game.settle!
    current_turn.end!
    game.settle!
    game.skip_choice!

    expect(counters).to eq(1)
    expect(p1.graveyard.cards).to include(bears)
  end

  it "doesn't ask without a counter" do
    current_turn.end!
    game.settle!

    expect(game.choices).to be_empty
  end
end
