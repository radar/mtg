# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'gains haste and gets +X/+0 until end of turn, where X is ...'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    load_card("Test Linebreaker {3}{C}\nCreature — Eldrazi\nAt the beginning of combat on your turn, target creature you control gains haste and gets +X/+0 until end of turn, where X is the number of Eldrazi you control.\n3/3\n")
  end

  it "gives haste and a bonus equal to the Eldrazi you control" do
    go_to_main_phase!
    ResolvePermanent("Test Linebreaker")
    bears = ResolvePermanent("Grizzly Bears")
    skip_to_combat!
    game.settle!
    game.resolve_choice!(target: bears) if game.choices.any?
    game.stack.resolve!
    game.settle!

    expect(bears.power).to eq(3)
    expect(bears.has_keyword?(Magic::Cards::Keywords::HASTE)).to be(true)
  end
end
