# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'One or two target creatures each get +2/+1 until end of turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Appeal {1}{W}\nInstant\nOne or two target creatures each get +2/+1 until end of turn.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "pumps each chosen target" do
    a = ResolvePermanent("Grizzly Bears", owner: p1)
    b = ResolvePermanent("Grizzly Bears", owner: p1)
    c = ResolvePermanent("Grizzly Bears", owner: p1)
    card = Card("Parsed Appeal", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 2)
    p1.cast(card:) { |x| x.pay_mana(generic: { white: 1 }, white: 1).targeting(a, b) }
    game.stack.resolve!

    expect([a.power, a.toughness]).to eq([4, 3])
    expect([b.power, b.toughness]).to eq([4, 3])
    expect(c.power).to eq(2)
  end
end
