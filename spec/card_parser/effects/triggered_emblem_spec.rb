# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−9: You get an emblem with \"Whenever a player casts a spell, you create a 2/1 blue Ninja creature token.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Emblem Kaito {1}{U}{U}\nLegendary Planeswalker — Kaito\n" \
      "−9: You get an emblem with \"Whenever a player casts a spell, you create a 2/1 blue Ninja creature token.\"\n" \
      "Loyalty: 3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Emblem Kaito", owner: p1)) }

  def ninjas(player) = player.creatures.select { _1.name == "Ninja" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives you a Ninja whenever any player casts a spell, paying 9 loyalty" do
    walker.change_loyalty!(7)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    expect(walker.loyalty).to eq(1)
    game.stack.resolve!
    game.settle!
    expect(game.emblems.count).to eq(1)
    expect(ninjas(p1)).to be_empty

    p1.add_mana(red: 1)
    p1.cast(card: Card("Lightning Bolt", owner: p1)) { _1.pay_mana(red: 1).targeting(p2) }
    game.settle!
    game.stack.resolve!
    expect(ninjas(p1).size).to eq(1)
    expect(ninjas(p1).first.power).to eq(2)

    p2.add_mana(red: 1)
    p2.cast(card: Card("Lightning Bolt", owner: p2)) { _1.pay_mana(red: 1).targeting(p1) }
    game.settle!
    game.stack.resolve!
    expect(ninjas(p1).size).to eq(2)
    expect(ninjas(p2)).to be_empty
  end
end
