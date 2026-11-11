# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Remove all counters from target creature.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Cleanse {B}\nInstant\nRemove all counters from target creature.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  it "removes counters of every kind" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    bears.add_counter(Magic::Counters::PlusOnePlusOne, amount: 2)
    bears.add_counter(Magic::Counters::Stun)
    game.settle!
    expect(bears.counters.count).to eq(3)

    card = Card("Parsed Cleanse", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 1)
    p1.cast(card:) { |a| a.pay_mana(black: 1).targeting(bears) }
    game.stack.resolve!
    game.settle!

    expect(bears.counters.count).to eq(0)
  end
end
