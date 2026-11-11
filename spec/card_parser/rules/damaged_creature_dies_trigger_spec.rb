# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a creature dealt damage by ~ this turn dies, put a +1/+1 counter on ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Predator Ooze {G}{G}{G}\nCreature — Ooze\nIndestructible\n" \
      "Whenever this creature attacks, put a +1/+1 counter on it.\n" \
      "Whenever a creature dealt damage by this creature this turn dies, put a +1/+1 counter on this creature.\n1/1\n"
  end

  before { load_card(text) }

  let!(:ooze) { ResolvePermanent("Parsed Predator Ooze", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def counters = ooze.counters.of_type(Magic::Counters::Plus1Plus1).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "grows when a creature it damaged dies" do
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: ooze, target: p2)
    current_turn.attackers_declared!
    game.settle!
    expect(counters).to eq(1)

    current_turn.declare_blocker(bears, attacker: ooze)
    go_to_combat_damage!
    game.settle!

    expect(bears.card.zone).to be_graveyard
    expect(counters).to eq(2)
  end

  it "doesn't grow when a creature it didn't damage dies" do
    bears.destroy!
    game.settle!
    expect(bears.card.zone).to be_graveyard
    expect(counters).to eq(0)
  end
end
