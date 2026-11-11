# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'When ~ enters, you may pay {2}. If you don't, blight 2.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Spewer {2}{B}\nCreature — Goblin\nWhen ~ enters, you may pay {2}. If you don't, blight 2.\n3/3\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def minus_counters(permanent) = permanent.counters.of_type(Magic::Counters::Minus1Minus1).count

  it "pays {2} and does not blight when accepted" do
    p1.add_mana(colorless: 2)
    spewer = ResolvePermanent("Parsed Spewer", owner: p1)
    expect(game.choices.last).to be_a(Magic::Choice::PayMana)

    game.resolve_choice!
    game.settle!

    expect(minus_counters(spewer)).to eq(0)
    expect(game.choices).to be_empty
  end

  it "blights when the payment is declined" do
    p1.add_mana(colorless: 2)
    spewer = ResolvePermanent("Parsed Spewer", owner: p1)
    game.skip_choice!

    expect(game.choices.last).to be_a(Magic::Choice::Blight)
    game.resolve_choice!(target: spewer)
    expect(minus_counters(spewer)).to eq(2)
  end

  it "blights straight away when the {2} can't be paid" do
    spewer = ResolvePermanent("Parsed Spewer", owner: p1)

    expect(game.choices.last).to be_a(Magic::Choice::Blight)
    game.resolve_choice!(target: spewer)
    expect(minus_counters(spewer)).to eq(2)
  end
end
