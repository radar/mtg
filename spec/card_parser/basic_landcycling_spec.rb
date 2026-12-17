# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'Basic landcycling {1}{U}'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Soarer {4}{U}\nCreature — Bird\nFlying\nBasic landcycling {1}{U}\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  it "cycles for {1}{U} to fetch a basic land" do
    card = Card("Parsed Soarer", owner: p1).tap { p1.hand.add(_1) }
    island = Card("Island", owner: p1)
    p1.library.add(island)
    p1.add_mana(blue: 2)
    p1.cycle(card:) { _1.pay_mana(generic: { blue: 1 }, blue: 1) }
    game.stack.resolve!
    game.choices.last.resolve!(targets: [island])

    expect(card.zone).to be_graveyard
    expect(island.zone).to be_hand
  end
end
