# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "~ enters with a +1/+1 counter on it if you attacked this turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Goblin Boarders {2}{R}\nCreature — Goblin Pirate\n" \
      "Raid — This creature enters with a +1/+1 counter on it if you attacked this turn.\n3/2\n"
  end

  before { load_card(text) }

  let(:boarders) { Card("Parsed Goblin Boarders", owner: p1) }

  def cast_boarders
    p1.hand.add(boarders)
    p1.add_mana(red: 3)
    p1.cast(card: boarders) { _1.pay_mana(generic: { red: 2 }, red: 1) }
    game.stack.resolve!
    game.settle!
    p1.creatures.find { _1.name == "Parsed Goblin Boarders" }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters with a counter after you attacked" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    skip_to_combat!
    current_turn.declare_attackers!
    current_turn.declare_attacker(bears, target: p2)
    current_turn.attackers_declared!
    go_to_combat_damage!
    current_turn.end_of_combat!
    current_turn.second_main!

    expect(cast_boarders.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
  end

  it "enters without one if you didn't attack" do
    go_to_main_phase!
    expect(cast_boarders.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(0)
  end
end
