# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'return ~ from your graveyard to the battlefield tapped'" do
  include CardParserHelpers
  include_context "two player game"
  let(:on_the_draw) { true }

  before { go_to_main_phase! }

  before do
    load_card("Test Snacker {1}{B}\nCreature — Zombie\nWhen you draw your third card in a turn, return ~ from your graveyard to the battlefield tapped.\n1/1\n")
  end

  it "returns tapped on the third draw of the turn" do
    card = Card("Test Snacker", owner: p1)
    p1.graveyard.add(card)
    2.times { p1.draw! }
    game.settle!

    permanent = p1.creatures.find { _1.name == "Test Snacker" }
    expect(permanent).not_to be_nil
    expect(permanent.tapped?).to eq(true)
  end

  it "stays in the graveyard before the third draw" do
    card = Card("Test Snacker", owner: p1)
    p1.graveyard.add(card)
    p1.draw!
    game.settle!

    expect(p1.creatures.map(&:name)).not_to include("Test Snacker")
  end
end
