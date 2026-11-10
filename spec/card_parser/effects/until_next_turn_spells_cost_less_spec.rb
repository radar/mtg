# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::UntilNextTurnSpellsCostLess do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Discount Walker {1}{U}\nLegendary Planeswalker — Test\n" \
      "+1: Until your next turn, instant and sorcery spells you cast cost {1} less to cast.\n" \
      "Loyalty: 3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Discount Walker", owner: p1)) }
  let(:target) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:blade) { Card("Doom Blade", owner: p1) }

  def activate!
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    game.stack.resolve!
    game.settle!
  end

  def cast_blade_for_one_black
    p1.hand.add(blade)
    game.tick!
    p1.add_mana(black: 1)
    p1.cast(card: blade) { |a| a.pay_mana(black: 1); a.targeting(target) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does not reduce costs before the ability resolves" do
    walker
    expect { cast_blade_for_one_black }.to raise_error(StandardError)
  end

  it "reduces an instant's cost by {1} once the ability resolves" do
    activate!
    expect { cast_blade_for_one_black }.not_to raise_error
  end
end
