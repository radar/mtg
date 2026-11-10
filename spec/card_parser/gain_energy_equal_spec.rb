# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'you get an amount of {E} equal to ...'" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  it "counts creatures after the tokens are made" do
    load_card("Test Scurry {3}{R}\nCreature — Gremlin\nWhen ~ enters, create two 1/1 red Gremlin creature tokens. Then you get an amount of {E} equal to the number of creatures you control.\n1/1\n")
    ResolvePermanent("Test Scurry")
    game.settle!

    expect(p1.creatures.size).to eq(3)
    expect(p1.energy).to eq(3)
  end
end
