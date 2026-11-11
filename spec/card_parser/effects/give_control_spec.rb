# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Target opponent gains control of target permanent you control." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) { "Parsed Offering {2}{R}\nSorcery\nTarget opponent gains control of target permanent you control.\n" }
  let!(:card_class) { load_card(text) }
  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Vampire Nighthawk", owner: p2) }

  before { go_to_main_phase! }

  def cast_targeting(*targets)
    card = Card("Parsed Offering", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 3)
    p1.cast(card:) { |a| a.pay_mana(red: 1, generic: { red: 2 }).targeting(*targets) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives the opponent control of your permanent" do
    cast_targeting(p2, mine)
    game.stack.resolve!
    game.settle!

    expect(mine.controller).to eq(p2)
    expect(p2.creatures).to include(mine)
  end

  it "can't target a permanent you don't control" do
    expect { cast_targeting(p2, theirs) }.to raise_error(Magic::Actions::Cast::InvalidTarget)
  end
end
