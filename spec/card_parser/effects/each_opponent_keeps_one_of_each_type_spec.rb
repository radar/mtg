# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "−9: Each opponent chooses a permanent they control of each permanent type and sacrifices the rest." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Dreadhorde {4}{B}{B}\nLegendary Planeswalker — Liliana\n" \
      "Whenever a creature you control dies, draw a card.\n" \
      "+1: Create a 2/2 black Zombie creature token.\n" \
      "−4: Each player sacrifices two creatures of their choice.\n" \
      "−9: Each opponent chooses a permanent they control of each permanent type and sacrifices the rest.\n" \
      "Loyalty: 6\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Dreadhorde", owner: p1)) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:dreadmaw) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }
  let!(:forest) { ResolvePermanent("Forest", owner: p2) }
  let!(:island) { ResolvePermanent("Island", owner: p2) }
  let!(:ring) { ResolvePermanent("Sol Ring", owner: p2) }
  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def ultimate!
    walker.change_loyalty!(3)
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[2])
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the opponent keep one of each type and sacrifices the rest, paying 9 loyalty" do
    ultimate!
    expect(walker.loyalty).to eq(0)
    choice = game.choices.first
    expect(choice.chooser).to eq(p2)
    expect(choice.choices.keys).to contain_exactly("Artifact", "Creature", "Land")

    game.resolve_choice!(keep: { "Artifact" => ring, "Creature" => dreadmaw, "Land" => island })
    game.settle!

    expect(p2.permanents).to contain_exactly(ring, dreadmaw, island)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears", "Forest")
    expect(mine.zone).to be_battlefield
  end

  it "rejects a keep that misses a type" do
    ultimate!
    expect { game.choices.first.resolve!(keep: { "Creature" => bears, "Land" => forest }) }.to raise_error(ArgumentError)
  end

  it "keeps the first of each type when skipped" do
    ultimate!
    game.skip_choice!
    game.settle!
    expect(p2.permanents.size).to eq(3)
  end
end
