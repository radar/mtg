# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "~ costs {3} less to cast if it targets a tapped creature." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Rebuke {4}{W}\nInstant\nThis spell costs {3} less to cast if it targets a tapped creature.\nDestroy target creature.\n"
  end
  let!(:card_class) { load_card(text) }
  let(:card) { Card("Parsed Rebuke", owner: p1) }
  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p2) }

  before { p1.hand.add(card) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "costs {3} less when it targets a tapped creature" do
    bear.tap!
    p1.add_mana(white: 2)
    p1.cast(card:) { |a| a.targeting(bear).pay_mana(generic: { white: 1 }, white: 1) }
    game.stack.resolve!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
  end

  it "is not cheaper against an untapped creature" do
    p1.add_mana(white: 2)
    expect { p1.cast(card:) { |a| a.targeting(bear).pay_mana(generic: { white: 1 }, white: 1) } }.to raise_error(StandardError)
  end

  it "destroys an untapped creature at full price" do
    p1.add_mana(white: 5)
    p1.cast(card:) { |a| a.targeting(bear).pay_mana(generic: { white: 4 }, white: 1) }
    game.stack.resolve!
    game.settle!

    expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
  end
end
