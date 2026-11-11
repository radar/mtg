# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target opponent reveals their hand. You choose a nonland permanent card from it.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Sentence {1}{B}\nSorcery\nTarget opponent reveals their hand. You choose a nonland permanent card from it. That player discards that card.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    p2.hand.cards.dup.each(&:move_to_graveyard!)
  end

  let!(:bears) { Card("Grizzly Bears", owner: p2).tap { p2.hand.add(_1) } }
  let!(:island) { Card("Island", owner: p2).tap { p2.hand.add(_1) } }
  let!(:spell) { Card("Shock", owner: p2).tap { p2.hand.add(_1) } }

  it "only lets the caster pick a nonland permanent card" do
    card = Card("Parsed Sentence", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { black: 1 }, black: 1).targeting(p2) }
    game.stack.resolve!

    expect(game.choices.first.choices).to eq([bears])
  end
end
