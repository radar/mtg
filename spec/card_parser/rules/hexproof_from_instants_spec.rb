# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"Lifelink, hexproof from instants\" (Elenda, Saint of Dusk)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Dusk Saint {2}{W}{B}\nCreature — Vampire Knight\nLifelink, hexproof from instants\n4/4\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let!(:saint) { ResolvePermanent("Parsed Dusk Saint", owner: p1) }

  it "has lifelink" do
    expect(saint).to have_keyword(Magic::Keywords::LIFELINK)
  end

  it "can't be targeted by an opponent's instant" do
    expect(saint.can_be_targeted_by?(Card("Shock", owner: p2), controller: p2)).to be(false)
  end

  it "can be targeted by an opponent's sorcery" do
    expect(saint.can_be_targeted_by?(Card("Rabid Bite", owner: p2), controller: p2)).to be(true)
  end

  it "can be targeted by its controller's instant" do
    expect(saint.can_be_targeted_by?(Card("Shock", owner: p1), controller: p1)).to be(true)
  end

  it "stops an opponent casting an instant at it" do
    p2.add_mana(red: 1)
    expect do
      p2.cast(card: Card("Shock", owner: p2)) { |a| a.pay_mana(red: 1).targeting(saint) }
    end.to raise_error(Magic::Actions::Cast::InvalidTarget)
  end
end
