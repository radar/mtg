# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, up to X target creatures you control get +X/+X until end of turn, where X is the number of colors among permanents you control." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Prismabasher {4}{G}
      Creature — Elemental
      When ~ enters, up to X target creatures you control get +X/+X until end of turn, where X is the number of colors among permanents you control.
      5/5
    TEXT
  end
  let!(:card_class) do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  before { go_to_main_phase! }

  it "pumps the chosen creatures by the number of colors" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    elves = ResolvePermanent("Llanowar Elves", owner: p1)
    lions = ResolvePermanent("Savannah Lions", owner: p1) # green and white: X is 2, so two targets
    card = Card("Parsed Prismabasher", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 5)
    p1.cast(card:) { |a| a.pay_mana(green: 1, generic: { green: 4 }) }
    game.stack.resolve!
    game.settle!
    game.resolve_choice!(targets: [bears, elves])
    game.settle!

    expect(bears.power).to eq(4)
    expect(elves.power).to eq(3)
    expect(lions.power).to eq(2)
  end
end
