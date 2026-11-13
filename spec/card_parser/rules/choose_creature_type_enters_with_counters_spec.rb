# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"As ~ enters, choose a creature type. ~ enters with a fellowship counter on it for each creature you control of the chosen type.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Kinship Banner {5}\nArtifact\n" \
      "As ~ enters, choose a creature type. ~ enters with a fellowship counter on it for each creature you control of the chosen type.\n" \
      "Creatures you control of the chosen type get +1/+1 for each fellowship counter on ~.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "gets a fellowship counter for each of its controller's creatures of the chosen type, which pump them" do
    first = ResolvePermanent("Serra Angel", owner: p1)
    ResolvePermanent("Serra Angel", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Serra Angel", owner: p2)

    banner = ResolvePermanent("Parsed Kinship Banner", owner: p1)
    game.settle!
    game.resolve_choice!(creature_type: "Angel")
    game.tick!

    expect(banner.chosen_creature_type).to eq("Angel")
    expect(banner.counters.of_type(Magic::Counters["fellowship"]).count).to eq(2)
    expect(first.power).to eq(6)
    expect(bears.power).to eq(2)
  end

  it "gets no counters when none match" do
    banner = ResolvePermanent("Parsed Kinship Banner", owner: p1)
    game.settle!
    game.resolve_choice!(creature_type: "Goblin")

    expect(banner.counters.count).to eq(0)
  end
end
