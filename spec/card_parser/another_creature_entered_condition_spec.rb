# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'As long as another creature entered the battlefield under your control this turn, ~ gets +2/+0.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Outrider {2}{R}\nCreature — Goblin\nAs long as another creature entered the battlefield under your control this turn, ~ gets +2/+0.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:outrider) { ResolvePermanent("Parsed Outrider", owner: p1) }

  def forget_entries!
    game.current_turn.events.reject! { _1.is_a?(Magic::Events::EnteredTheBattlefield) }
    game.tick!
  end

  it "is 2/2 when no other creature entered this turn" do
    forget_entries!
    expect(outrider.power).to eq(2)
  end

  it "gets +2/+0 once another creature entered under your control" do
    forget_entries!
    ResolvePermanent("Grizzly Bears", owner: p1)
    game.tick!
    expect(outrider.power).to eq(4)
  end

  it "ignores a creature entering under an opponent's control" do
    forget_entries!
    ResolvePermanent("Grizzly Bears", owner: p2)
    game.tick!
    expect(outrider.power).to eq(2)
  end
end
