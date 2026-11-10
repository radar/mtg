# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target creature can't block this turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Nudge {R}\nSorcery\nTarget creature can't block this turn.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "stops the target from blocking this turn" do
    blocker = ResolvePermanent("Grizzly Bears", owner: p2)
    other = ResolvePermanent("Grizzly Bears", owner: p2)
    card = Card("Parsed Nudge", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 1)
    p1.cast(card:) { |a| a.pay_mana(red: 1); a.targeting(blocker) }
    game.stack.resolve!

    expect(blocker.prevented_from_blocking?).to be(true)
    expect(other.prevented_from_blocking?).to be(false)
  end
end
