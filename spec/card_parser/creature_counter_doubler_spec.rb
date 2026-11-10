# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated +1/+1 counter doubler for your creatures" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Doubler {2}{G}\nEnchantment\nIf one or more +1/+1 counters would be put on a creature you control, twice that many +1/+1 counters are put on that creature instead.\n")
    ResolvePermanent("Test Doubler")
  end

  it "doubles +1/+1 counters on your creatures only" do
    mine = ResolvePermanent("Grizzly Bears")
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    mine.add_counter(Magic::Counters::Plus1Plus1)
    theirs.add_counter(Magic::Counters::Plus1Plus1)
    game.settle!
    expect(mine.power).to eq(4)
    expect(theirs.power).to eq(3)
  end
end
