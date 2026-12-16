# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "That player loses 3 life, searches their library for a card, puts it into their hand, then shuffles." do
  include CardParserHelpers
  include_context "two player game"
  let(:on_the_draw) { true }

  let(:text) do
    <<~TEXT
      Parsed Draw Song {1}{B}{B}
      Enchantment
      At the beginning of each player's draw step, that player loses 3 life, searches their library for a card, puts it into their hand, then shuffles.
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    ResolvePermanent("Parsed Draw Song", owner: p1)
  end

  it "makes the active player lose life and tutor in their own library" do
    go_to_main_phase!
    game.settle!
    expect(p1.life).to eq(17)
    choice = game.choices.last
    expect(choice.chooser).to eq(p1)

    target = p1.library.to_a.last
    game.resolve_choice!(targets: [target])
    game.settle!

    expect(p1.hand.cards).to include(target)
    expect(p1.library.to_a).not_to include(target)
  end

  it "applies to the opponent's draw step too" do
    go_to_main_phase_for!(p2)
    game.settle!
    expect(p2.life).to eq(17)
    expect(game.choices.last.chooser).to eq(p2)

    target = p2.library.to_a.last
    game.resolve_choice!(targets: [target])
    game.settle!

    expect(p2.hand.cards).to include(target)
  end
end
