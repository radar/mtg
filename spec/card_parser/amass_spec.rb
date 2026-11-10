# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated amass" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  def armies = p1.creatures.select { _1.type?("Army") }

  it "creates a Zombie Army with counters when entering" do
    load_card("Test Conscription {2}{B}\nCreature — Zombie\nWhen ~ enters, amass Zombies 3.\n1/1\n")
    ResolvePermanent("Test Conscription")
    game.settle!

    expect(armies.size).to eq(1)
    army = armies.first
    expect(army.type?("Zombie")).to eq(true)
    expect([army.power, army.toughness]).to eq([3, 3])
  end

  it "adds counters to an existing Army instead of making another" do
    load_card("Test Conscription {2}{B}\nCreature — Zombie\nWhen ~ enters, amass Zombies 3.\n1/1\n")
    ResolvePermanent("Test Conscription")
    ResolvePermanent("Test Conscription")
    game.settle!

    expect(armies.size).to eq(1)
    expect(armies.first.power).to eq(6)
  end
end
