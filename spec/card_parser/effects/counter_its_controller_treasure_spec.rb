# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Counter target noncreature spell. Its controller creates two Treasure tokens." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Offer {U}\nInstant\nCounter target noncreature spell. Its controller creates two Treasure tokens.\n"
  end
  let!(:card_class) { load_card(text) }

  def offer_at(spell)
    card = Card("Parsed Offer", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 1)
    p1.cast(card:) { |a| a.pay_mana(blue: 1).targeting(spell) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counters a noncreature spell and gives its controller two Treasures" do
    p2.add_mana(red: 1)
    p2.cast(card: Card("Shock", owner: p2)) { |a| a.pay_mana(red: 1).targeting(p1) }
    offer_at(game.stack.spells.first)

    expect(p2.graveyard.cards.map(&:name)).to eq(["Shock"])
    expect(p2.permanents.map(&:name)).to eq(%w[Treasure Treasure])
    expect(p1.permanents.map(&:name)).not_to include("Treasure")
    expect(p1.life).to eq(20)
  end

  it "cannot target a creature spell" do
    go_to_main_phase_for!(p2)
    p2.add_mana(green: 2)
    p2.cast(card: Card("Grizzly Bears", owner: p2)) { |a| a.pay_mana(green: 1, generic: { green: 1 }) }

    expect(Card("Parsed Offer", owner: p1).target_choices).to be_empty
  end
end
