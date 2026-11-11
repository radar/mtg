# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever ~ or another Elf or Faerie you control enters, exile the top two cards of target opponent's library.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Ascendant {2}{G}\nCreature — Elf\nWhenever ~ or another Elf or Faerie you control enters, exile the top two cards of target opponent's library.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "exiles the top two cards of the opponent's library when it enters" do
    top_two = p2.library.first(2)
    library_size = p2.library.count

    ResolvePermanent("Parsed Ascendant", owner: p1)
    game.resolve_choice!(target: p2) if game.choices.any?
    game.settle!

    expect(p2.library.count).to eq(library_size - 2)
    expect(game.exile.cards).to include(*top_two)
  end

  it "triggers for another Elf too" do
    ResolvePermanent("Parsed Ascendant", owner: p1)
    game.resolve_choice!(target: p2) if game.choices.any?
    game.settle!
    library_size = p2.library.count

    ResolvePermanent("Llanowar Elves", owner: p1)
    game.resolve_choice!(target: p2) if game.choices.any?
    game.settle!

    expect(p2.library.count).to eq(library_size - 2)
  end

  it "ignores creatures that are neither Elves nor Faeries" do
    ResolvePermanent("Parsed Ascendant", owner: p1)
    game.resolve_choice!(target: p2) if game.choices.any?
    game.settle!
    library_size = p2.library.count

    ResolvePermanent("Grizzly Bears", owner: p1)
    game.settle!

    expect(p2.library.count).to eq(library_size)
  end
end
