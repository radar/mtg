# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'As an additional cost to cast ~, blight X.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Immolation {3}{R}\nSorcery\n" \
      "As an additional cost to cast ~, blight X. X can't be greater than the greatest toughness among creatures you control.\n" \
      "Draw a card.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) } # 2/2

  it "puts X -1/-1 counters on a creature you control as the spell is cast" do
    card = Card("Parsed Immolation", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 4)
    p1.cast(card:) { _1.pay_mana(generic: { red: 3 }, red: 1).pay_blight_x(mine, 1) }

    expect(mine.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(1)
    game.stack.resolve!
    expect(card.zone).to be_graveyard
  end

  it "rejects an X above the greatest toughness among your creatures" do
    card = Card("Parsed Immolation", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(red: 4)

    expect { p1.cast(card:) { _1.pay_mana(generic: { red: 3 }, red: 1).pay_blight_x(mine, 3) } }
      .to raise_error(/between 0 and 2/)
  end
end
