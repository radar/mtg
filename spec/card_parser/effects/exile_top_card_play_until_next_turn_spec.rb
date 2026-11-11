# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Exile the top card of your library. Until the end of your next turn, you may play that card.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Changeling {1}{R}\nCreature — Shapeshifter\nChangeling\n" \
      "When ~ dies, exile the top card of your library. Until the end of your next turn, you may play that card.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "exiles the top card and grants play permission" do
    creature = ResolvePermanent("Parsed Changeling", owner: p1)
    top = p1.library.first
    creature.destroy!
    game.settle!

    expect(game.exile.cards).to include(top)
    expect(p1.library.cards).not_to include(top)
  end
end
