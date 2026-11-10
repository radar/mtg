# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'draw cards equal to its power. If you do, discard that many cards'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Spinner {2}\nCreature — Horror\nWhenever ~ attacks, you may draw cards equal to its power. If you do, discard that many cards.\n3/3\n")
  end

  it "draws cards equal to power, then asks for that many discards" do
    spinner = ResolvePermanent("Test Spinner", owner: p1)
    hand_size = p1.hand.cards.size
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: spinner, target: p2)
    current_turn.attackers_declared!
    game.settle!

    expect(game.choices.first).to be_a(Magic::Choice::May)
    game.resolve_choice!

    expect(p1.hand.cards.size).to eq(hand_size + 3)
    expect(game.choices.count { _1.is_a?(Magic::Choice::Discard) }).to eq(3)
  end
end
