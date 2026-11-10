# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'Whenever you cast a spell from anywhere other than your hand'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Amulet {1}\nArtifact\nWhenever you cast a spell from anywhere other than your hand, ~ deals 1 damage to each opponent.\n")
    load_card("Test Replay {R}\nSorcery\nDraw a card.\nFlashback {R}\n")
    ResolvePermanent("Test Amulet")
  end

  let(:replay) { Card("Test Replay", owner: p1) }

  it "does not trigger for a spell cast from hand" do
    p1.hand.add(replay)
    p1.add_mana(red: 1)
    p1.cast(card: replay) { _1.auto_pay_mana }
    game.settle!

    expect(p2.life).to eq(20)
  end

  it "triggers for a spell cast from the graveyard" do
    p1.graveyard.add(replay)
    p1.add_mana(red: 1)
    p1.cast_as(:flashback, card: replay) { _1.auto_pay_mana }
    game.settle!
    game.stack.resolve!
    game.settle!

    expect(p2.life).to eq(19)
  end
end
