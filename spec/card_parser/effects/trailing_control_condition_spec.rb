# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Create a 3/3 green Raccoon creature token if you control a creature with power 4 or greater." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Scavenging {1}{G}{G}\nEnchantment\nAt the beginning of your end step, choose one —\n" \
      "• Put a +1/+1 counter on target creature you control.\n" \
      "• Create a 3/3 green Raccoon creature token if you control a creature with power 4 or greater.\n"
  end

  before do
    load_card(text)
    ResolvePermanent("Parsed Scavenging", owner: p1)
  end

  def end_step!
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: p1))
    game.settle!
  end

  def raccoons = p1.creatures.select { _1.name == "Raccoon" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates the Raccoon when you control a creature with power 4 or greater" do
    ResolvePermanent("Colossal Dreadmaw", owner: p1)
    end_step!
    game.resolve_choice!(mode: 1)
    expect(raccoons.size).to eq(1)
    expect(raccoons.first.power).to eq(3)
  end

  it "creates nothing without such a creature" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    end_step!
    game.resolve_choice!(mode: 1)
    expect(raccoons).to be_empty
  end

  it "puts a +1/+1 counter on your creature with the first mode" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    end_step!
    game.resolve_choice!(mode: 0)
    expect(bears.power).to eq(3)
  end
end
