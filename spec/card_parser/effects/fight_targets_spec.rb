# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target creature you control fights target creature an opponent controls.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Brawl {1}{R}\nSorcery\nTarget creature you control fights target creature an opponent controls.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "has the two creatures fight" do
    card = Card("Parsed Brawl", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { red: 1 }, red: 1).targeting(mine, theirs) }
    game.stack.resolve!
    game.settle!

    expect(theirs.zone).to be_nil
    expect(mine.damage).to eq(2)
  end
end
