# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Exile ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Vanish {W}
      Sorcery
      You gain 2 life.
      Exile ~.
    TEXT
  end
  let(:card) { Card("Parsed Vanish", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    go_to_main_phase!
    p1.add_mana(white: 1)
  end

  it "exiles the spell instead of putting it into the graveyard" do
    life = p1.life
    p1.cast(card:) { |a| a.pay_mana(white: 1) }
    game.stack.resolve!
    game.settle!

    expect(p1.life).to eq(life + 2)
    expect(game.exile.cards).to include(card)
    expect(p1.graveyard.cards).not_to include(card)
  end
end
