# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe Magic::CardParser::ConditionalEffect, "with a trailing 'if you control a <color> permanent other than ~'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Divided Walker {1}{R}\nLegendary Planeswalker — Test\n" \
      "−2: ~ deals 2 damage divided as you choose among one or two targets. Draw a card if you control a blue permanent other than ~.\n" \
      "Loyalty: 4\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Divided Walker", owner: p1)) }

  def activate!
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0]) { _1.targeting(p2, distribution: { p2 => 2 }) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals the damage and does not draw without another blue permanent" do
    expect { activate! }.not_to(change { p1.hand.count })
    expect(p2.life).to eq(18)
  end

  it "also draws a card with another blue permanent" do
    ResolvePermanent("Erudite Wizard", owner: p1)
    expect { activate! }.to change { p1.hand.count }.by(1)
    expect(p2.life).to eq(18)
  end

  it "does not count the walker itself as the blue permanent" do
    walker
    expect { activate! }.not_to(change { p1.hand.count })
  end
end
