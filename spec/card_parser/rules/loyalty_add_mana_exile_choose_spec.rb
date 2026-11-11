# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "+2: Add {R}{R}{R}. Exile the top three cards of your library. Choose one. You may play that card this turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Mana Chandra {5}{R}{R}\nLegendary Planeswalker — Chandra\n" \
      "+2: Add {R}{R}{R}. Exile the top three cards of your library. Choose one. You may play that card this turn.\n" \
      "Loyalty: 6\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Mana Chandra", owner: p1)) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds RRR, exiles three, and lets you cast the chosen one with that mana" do
    bolt = Card("Lightning Bolt", owner: p1)
    bears = Card("Grizzly Bears", owner: p1)
    forest = Card("Forest", owner: p1)
    [forest, bears, bolt].each { p1.library.add(_1) }

    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    expect(walker.loyalty).to eq(8)
    game.stack.resolve!

    expect(p1.mana_pool[:red]).to eq(3)
    expect(game.exile.cards).to include(bolt, bears, forest)
    expect(game.choices.first.choices).to contain_exactly(bolt, bears, forest)
    game.resolve_choice!(target: bolt)

    p1.cast(card: bolt) { _1.pay_mana(red: 1).targeting(p2) }
    game.stack.resolve!
    expect(p2.life).to eq(17)
    expect(p1.mana_pool[:red]).to eq(2)
    expect(game.play_permissions.permits?(bears, p1)).to be(false)
  end

  it "parses \"Add {R}{R}{R}.\" only inside a loyalty ability" do
    expect(Magic::CardParser::EffectList.parse("Add {R}{R}{R}.")).to be_nil
  end
end
