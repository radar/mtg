# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters and at the beginning of your upkeep, look at the top card of your library. If it's a card of the chosen type, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put it into your graveyard." do
  include_context "two player game"

  let(:text) do
    "Parsed Stone Looker {4}\nArtifact\n" \
      "As ~ enters, choose a creature type.\n" \
      "When ~ enters and at the beginning of your upkeep, look at the top card of your library. If it's a card of the chosen type, you may reveal it and put it into your hand. If you don't put the card into your hand, you may put it into your graveyard.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedStoneLooker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let(:bears) { Card("Grizzly Bears", owner: p1) }

  def enter_stone
    p1.library.add(bears)
    ResolvePermanent("Parsed Stone Looker", owner: p1)
  end

  def choose_bear!
    game.resolve_choice!(creature_type: "Bear")
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "takes a top card of the chosen type into the hand when it enters" do
    enter_stone
    game.settle!
    choose_bear!
    game.resolve_choice!(destination: :hand)

    expect(p1.hand.cards).to include(bears)
  end

  it "can put the top card into the graveyard instead" do
    enter_stone
    game.settle!
    choose_bear!
    game.resolve_choice!(destination: :graveyard)

    expect(p1.graveyard.cards).to include(bears)
  end

  it "refuses to put a card of another type into the hand" do
    enter_stone
    game.settle!
    game.resolve_choice!(creature_type: "Elf")
    game.settle!

    expect { game.resolve_choice!(destination: :hand) }.to raise_error(ArgumentError, /not of the chosen type/)
  end

  it "looks again at the beginning of the controller's upkeep" do
    stone = enter_stone
    game.settle!
    choose_bear!
    game.skip_choice! while game.choices.any?
    expect(stone.chosen_creature_type).to eq("Bear")

    game.next_turn
    game.next_turn
    p1.library.add(bears)
    current_turn.untap!
    current_turn.upkeep!
    game.settle!

    expect(game.choices.last).to be_a(Magic::Cards::ParsedStoneLooker::LookTopCardChoice)
  end
end
