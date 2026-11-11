# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Target opponent sacrifices a creature of their choice. You gain life equal to that creature's toughness." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Tribute {2}{B}\nInstant\n" \
      "Target opponent sacrifices a creature of their choice. You gain life equal to that creature's toughness.\n"
  end
  let!(:card_class) { load_card(text) }

  def cast_it
    card = Card("Parsed Tribute", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 3)
    p1.cast(card:) { _1.pay_mana(black: 1, generic: { black: 2 }).targeting(p2) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has the opponent choose a creature to sacrifice, and you gain life equal to its toughness" do
    ResolvePermanent("Grizzly Bears", owner: p2) # 2/2
    nighthawk = ResolvePermanent("Vampire Nighthawk", owner: p2) # 2/3
    cast_it

    choice = game.choices.last
    expect(choice.chooser).to eq(p2)
    game.resolve_choice!(target: nighthawk)
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to eq(["Vampire Nighthawk"])
    expect(p1.life).to eq(23)
  end

  it "does nothing when the opponent has no creatures" do
    cast_it

    expect(game.choices).to be_empty
    expect(p1.life).to eq(20)
  end
end
