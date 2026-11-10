# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated third-card-draw trigger" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  def armies = p1.creatures.select { _1.type?("Army") }

  before do
    load_card("Test Hoarder {2}{B}\nCreature — Zombie\nWhenever you draw your third card each turn, amass Zombies 1.\n1/1\n")
    ResolvePermanent("Test Hoarder")
    game.settle!
  end

  it "does not trigger on the first or second extra draw" do
    p1.draw!
    game.settle!
    expect(armies).to be_empty
  end

  it "triggers on the third card drawn this turn" do
    2.times { p1.draw! }
    game.settle!
    expect(armies.size).to eq(1)
  end

  it "does not trigger again on the fourth card" do
    3.times { p1.draw! }
    game.settle!
    expect(armies.first.power).to eq(1)
    p1.draw!
    game.settle!
    expect(armies.first.power).to eq(1)
  end
end
