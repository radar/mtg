# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "If a triggered ability of another Elemental you control triggers, it triggers an additional time." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Twin Traveler {2}{U}{R}
      Creature — Elemental Sorcerer
      If a triggered ability of another Elemental you control triggers, it triggers an additional time.
      3/3
    TEXT
  end

  let(:elemental_text) do
    <<~TEXT
      Parsed Spark Mote {1}
      Creature — Elemental
      When ~ enters, you gain 1 life.
      1/1
    TEXT
  end

  let(:human_text) do
    <<~TEXT
      Parsed Plain Villager {1}
      Creature — Human
      When ~ enters, you gain 1 life.
      1/1
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    load_card(elemental_text)
    load_card(human_text)
    go_to_main_phase!
  end

  def enter(name, owner)
    ResolvePermanent(name, owner:)
    game.settle!
    game.stack.resolve! until game.stack.empty?
  end

  it "triggers another Elemental's ability an additional time" do
    ResolvePermanent("Parsed Twin Traveler", owner: p1)
    expect { enter("Parsed Spark Mote", p1) }.to change(p1, :life).by(2)
  end

  it "does not double a non-Elemental's ability" do
    ResolvePermanent("Parsed Twin Traveler", owner: p1)
    expect { enter("Parsed Plain Villager", p1) }.to change(p1, :life).by(1)
  end

  it "does not double an opponent's Elemental" do
    ResolvePermanent("Parsed Twin Traveler", owner: p1)
    expect { enter("Parsed Spark Mote", p2) }.not_to change(p1, :life)
  end
end
