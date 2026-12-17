# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Draw X cards. If X is 10 or more, instead shuffle your graveyard into your library, draw X cards, ..." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Finale {X}{U}{U}\nSorcery\n" \
      "Draw X cards. If X is 10 or more, instead shuffle your graveyard into your library, draw X cards, untap up to five lands, " \
      "and you have no maximum hand size for the rest of the game.\nExile ~.\n"
  end
  let!(:card_class) { load_card(text) }
  let(:card) { Card("Parsed Finale", owner: p1) }
  let!(:islands) { Array.new(2) { ResolvePermanent("Island", owner: p1).tap(&:tap!) } }

  before do
    go_to_main_phase!
    2.times { p1.graveyard.add(Card("Shock", owner: p1)) }
  end

  def cast_with_x(x)
    p1.hand.add(card)
    p1.add_mana(blue: x + 2)
    p1.cast(card:, value_for_x: x) { |a| a.pay_mana(x: { blue: x }, blue: 2) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws X cards when X is less than 10" do
    hand = p1.hand.cards.count
    cast_with_x(2)

    expect(p1.hand.cards.count).to eq(hand + 2)
    expect(p1.graveyard.cards.map(&:name)).to eq(%w[Shock Shock])
    expect(game.emblems.any? { _1.owner == p1 }).to be(false)
    expect(game.choices).to be_empty
    expect(game.exile.cards).to include(card)
  end

  it "shuffles the graveyard in, draws X, untaps up to five lands and removes the maximum hand size when X is 10 or more" do
    10.times { p1.library.add(Card("Island", owner: p1)) }
    hand = p1.hand.cards.count
    library = p1.library.cards.count
    cast_with_x(10)

    expect(p1.graveyard.cards).to be_empty
    expect(p1.hand.cards.count).to eq(hand + 10)
    expect(p1.library.cards.count).to eq(library + 2 - 10)
    expect(card.zone).to be_stack

    expect { game.resolve_choice!(targets: Array.new(6) { islands.first }) }.to raise_error(ArgumentError)
    game.resolve_choice!(targets: islands)
    expect(game.exile.cards).to include(card)
    expect(islands).to all(be_untapped)

    20.times { p1.hand.add(Card("Forest", owner: p1)) }
    p1.discard_down_to_maximum_hand_size!
    expect(game.choices).to be_empty
    expect(p1.hand.cards.count).to be > 7
  end
end
