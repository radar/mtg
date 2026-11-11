# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Return target creature card from your graveyard to the battlefield. Then if it isn't your main phase, blight 2." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Dawnglow {2}{W}
      Instant
      Return target creature card from your graveyard to the battlefield. Then if it isn't your main phase, blight 2.
    TEXT
  end
  let(:card) { Card("Parsed Dawnglow", owner: p1) }
  let(:elves) { Card("Llanowar Elves", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    p1.graveyard.add(elves)
    p1.add_mana(white: 3)
    ResolvePermanent("Grizzly Bears", owner: p1)
  end

  def cast_it
    p1.cast(card:) { |a| a.pay_mana(white: 1, generic: { white: 2 }).targeting(elves) }
    game.stack.resolve!
    game.settle!
  end

  it "doesn't blight during your main phase" do
    go_to_main_phase!
    cast_it

    expect(elves.zone).to be_battlefield
    expect(game.choices.select { _1.is_a?(Magic::Choice::Blight) }).to be_empty
  end

  it "blights 2 outside your main phase" do
    skip_to_combat!
    cast_it

    expect(elves.zone).to be_battlefield
    expect(game.choices.last).to be_a(Magic::Choice::Blight)
  end
end
