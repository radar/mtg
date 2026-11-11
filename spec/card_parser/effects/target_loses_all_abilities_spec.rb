# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ enters, up to one other target creature loses all abilities. Put a flying counter, a first strike counter, and a lifelink counter on that creature." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Abigale {2}{W}
      Creature — Kithkin Soldier
      When ~ enters, up to one other target creature loses all abilities. Put a flying counter, a first strike counter, and a lifelink counter on that creature.
      2/2
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:victim) { ResolvePermanent("Serra Angel", owner: p2) }

  it "removes the target's abilities and gives it the three counters" do
    ResolvePermanent("Parsed Abigale", owner: p1)
    game.settle!
    game.resolve_choice!(target: victim)
    game.stack.resolve! until game.stack.empty?

    expect(victim.counters.of_type(Magic::Counters::Flying).count).to eq(1)
    expect(victim.counters.of_type(Magic::Counters::FirstStrike).count).to eq(1)
    expect(victim.counters.of_type(Magic::Counters::Lifelink).count).to eq(1)
    expect(victim).not_to have_keyword(:vigilance)
  end

  it "does nothing when the target is skipped" do
    ResolvePermanent("Parsed Abigale", owner: p1)
    game.settle!
    game.skip_choice!
    game.stack.resolve! until game.stack.empty?

    expect(victim.counters.of_type(Magic::Counters::Flying).count).to eq(0)
    expect(victim).to have_keyword(:vigilance)
  end
end
