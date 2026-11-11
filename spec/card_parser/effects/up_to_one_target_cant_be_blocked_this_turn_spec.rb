# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "+1: Up to one target creature you control can't be blocked this turn. Draw a card, then discard a card." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Infiltrator {1}{U}{U}\nLegendary Planeswalker — Kaito\n" \
      "+1: Up to one target creature you control can't be blocked this turn. Draw a card, then discard a card.\n" \
      "−2: Create a 2/1 blue Ninja creature token.\nLoyalty: 3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Infiltrator", owner: p1)) }
  let(:blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes your creature unblockable this turn and loots, adding 1 loyalty" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0]) { _1.targeting(bears) }
    expect(walker.loyalty).to eq(4)
    game.stack.resolve!

    expect(bears.can_be_blocked?(blocker)).to be(false)
    expect(game.choices.first).to be_a(Magic::Choice::Discard)
  end

  it "still draws and discards without a target" do
    hand = p1.hand.count
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    game.stack.resolve!
    expect(p1.hand.count).to eq(hand + 1)
    game.resolve_choice!(card: p1.hand.cards.first)
    expect(p1.hand.count).to eq(hand)
  end

  it "only targets creatures you control" do
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    expect(walker.loyalty_abilities[0].target_choices).to eq([mine])
  end
end
